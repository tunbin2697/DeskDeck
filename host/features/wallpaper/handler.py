from __future__ import annotations

import asyncio
import json
from datetime import datetime
from pathlib import Path
from typing import Any

import aiohttp

from host.adapters.wallpaper_provider import LocalWallpaperProvider
from host.features.wallpaper.core import (
    compute_time_slot_key,
    encode_image_to_webp,
    parse_bing_image_urls,
    parse_wallhaven_image_urls,
    pick_url_for_slot,
)
from host.features.wallpaper.schema import (
    WallpaperSnapshot,
    WallpaperSourceConfig,
    WallpaperSourceKind,
    parse_wallpaper_source_config,
)
from host.shared.event_bus import EventBus, WallpaperChangedEvent

_BING_API_URL = "https://www.bing.com/HPImageArchive.aspx?format=js&idx=0&n=6&mkt=en-US"
_WALLHAVEN_API_URL = (
    "https://wallhaven.cc/api/v1/search"
    "?categories=010&purity=100&atleast=1280x720&ratios=16x9&sorting=toplist&topRange=1M"
)


class WallpaperService:
    """Single Source of Truth for active DeskDeck wallpaper across Studio, Mobile, and AI."""

    def __init__(
        self,
        project_root: Path,
        event_bus: EventBus | None = None,
        local_provider: LocalWallpaperProvider | None = None,
        max_width: int = 1024,
    ) -> None:
        self._state_path = project_root / "config" / "wallpaper_state.json"
        self._event_bus = event_bus
        self._local = local_provider or LocalWallpaperProvider(max_width=max_width)
        self._max_width = max_width
        self._config = self._load_persisted_config()
        self._snapshot: WallpaperSnapshot | None = None
        self._last_slot_key: str = ""
        self._cached_bing_urls: list[str] = []
        self._cached_bing_day: str = ""
        self._cached_anime_urls: list[str] = []
        self._cached_anime_day: str = ""

    def _load_persisted_config(self) -> WallpaperSourceConfig:
        if not self._state_path.exists():
            return WallpaperSourceConfig()
        try:
            raw = json.loads(self._state_path.read_text(encoding="utf-8"))
            return parse_wallpaper_source_config(raw)
        except Exception:
            return WallpaperSourceConfig()

    def _save_persisted_config(self) -> None:
        try:
            self._state_path.parent.mkdir(parents=True, exist_ok=True)
            self._state_path.write_text(
                json.dumps(self._config.to_dict(), indent=2),
                encoding="utf-8",
            )
        except OSError:
            pass

    @property
    def config(self) -> WallpaperSourceConfig:
        return self._config

    def get_cached_snapshot(self) -> WallpaperSnapshot | None:
        return self._snapshot

    async def set_source_config(
        self,
        raw_config: dict[str, Any],
        *,
        refresh_ai: bool = True,
    ) -> WallpaperSnapshot | None:
        prev_source = self._config.source
        self._config = parse_wallpaper_source_config(raw_config)
        self._save_persisted_config()
        self._last_slot_key = ""
        if self._config.source != prev_source:
            self._snapshot = None
        snap = await self.get_active_wallpaper(force=True)
        if self._event_bus is not None:
            await self._event_bus.publish(
                WallpaperChangedEvent(
                    source=self._config.source.value,
                    source_label=snap.source_label if snap else self._config.source.value,
                    etag=snap.etag if snap else "",
                    force_ai_refresh=refresh_ai,
                )
            )
        return snap

    async def get_active_wallpaper(self, *, force: bool = False) -> WallpaperSnapshot | None:
        kind = self._config.source
        if kind == WallpaperSourceKind.WINDOWS_PC:
            return await self._resolve_windows_pc()
        if kind == WallpaperSourceKind.BING_DAILY:
            return await self._resolve_bing_daily(force=force)
        return await self._resolve_anime_online(force=force)

    async def _resolve_windows_pc(self) -> WallpaperSnapshot | None:
        res = await asyncio.to_thread(self._local.get_wallpaper_webp)
        if res is None:
            return self._snapshot
        webp, etag, label = res
        snap = WallpaperSnapshot(
            webp_bytes=webp,
            etag=etag,
            source_kind=WallpaperSourceKind.WINDOWS_PC,
            source_label=label,
        )
        self._snapshot = snap
        return snap

    async def _resolve_bing_daily(self, *, force: bool) -> WallpaperSnapshot | None:
        today = datetime.now().strftime("%Y%m%d")
        slot_key = f"bing_{today}_{self._config.bing_index}"
        if not force and self._snapshot and self._last_slot_key == slot_key:
            return self._snapshot

        if force or not self._cached_bing_urls or self._cached_bing_day != today:
            data = await self._fetch_json(_BING_API_URL)
            parsed = parse_bing_image_urls(data)
            if parsed:
                self._cached_bing_urls = parsed
                self._cached_bing_day = today

        if not self._cached_bing_urls:
            return await self._resolve_windows_pc()

        target_url = self._cached_bing_urls[self._config.bing_index % len(self._cached_bing_urls)]
        snap = await self._download_as_snapshot(
            target_url,
            WallpaperSourceKind.BING_DAILY,
            "Bing Daily",
        )
        if snap is not None:
            self._snapshot = snap
            self._last_slot_key = slot_key
            return snap
        return self._snapshot or await self._resolve_windows_pc()

    async def _resolve_anime_online(self, *, force: bool) -> WallpaperSnapshot | None:
        today = datetime.now().strftime("%Y%m%d")
        slot_key = f"anime_{compute_time_slot_key(self._config.anime_interval_minutes)}"
        if not force and self._snapshot and self._last_slot_key == slot_key:
            return self._snapshot

        if force or not self._cached_anime_urls or self._cached_anime_day != today:
            data = await self._fetch_json(_WALLHAVEN_API_URL)
            parsed = parse_wallhaven_image_urls(data)
            if parsed:
                self._cached_anime_urls = parsed
                self._cached_anime_day = today

        target_url = pick_url_for_slot(self._cached_anime_urls, slot_key)
        if not target_url:
            return await self._resolve_windows_pc()

        start_idx = self._cached_anime_urls.index(target_url)
        candidates = [
            self._cached_anime_urls[(start_idx + i) % len(self._cached_anime_urls)]
            for i in range(min(3, len(self._cached_anime_urls)))
        ]
        for cand_url in candidates:
            snap = await self._download_as_snapshot(
                cand_url,
                WallpaperSourceKind.ANIME_ONLINE,
                f"Anime ({self._config.anime_interval_minutes}m)",
            )
            if snap is not None:
                self._snapshot = snap
                self._last_slot_key = slot_key
                return snap
        return self._snapshot or await self._resolve_windows_pc()

    async def _fetch_json(self, url: str) -> Any:
        timeout = aiohttp.ClientTimeout(total=10)
        headers = {"Accept": "application/json", "User-Agent": "Mozilla/5.0 DeskDeck/2.0"}
        try:
            async with aiohttp.ClientSession(timeout=timeout, headers=headers) as session:
                async with session.get(url) as resp:
                    if resp.status != 200:
                        return None
                    return await resp.json()
        except Exception:
            return None

    async def _download_as_snapshot(
        self,
        url: str,
        kind: WallpaperSourceKind,
        label: str,
    ) -> WallpaperSnapshot | None:
        timeout = aiohttp.ClientTimeout(total=15)
        headers = {"User-Agent": "Mozilla/5.0 DeskDeck/2.0"}
        try:
            async with aiohttp.ClientSession(timeout=timeout, headers=headers) as session:
                async with session.get(url) as resp:
                    if resp.status != 200:
                        return None
                    raw = await resp.read()
                    if len(raw) > 25 * 1024 * 1024:
                        return None
            webp, etag = await asyncio.to_thread(encode_image_to_webp, raw, self._max_width)
            return WallpaperSnapshot(
                webp_bytes=webp,
                etag=etag,
                source_kind=kind,
                source_label=label,
                origin_url=url,
            )
        except Exception:
            return None
