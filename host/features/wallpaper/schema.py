from __future__ import annotations

from dataclasses import dataclass
from enum import Enum
from typing import Any


class WallpaperSourceKind(str, Enum):
    WINDOWS_PC = "windows_pc"
    BING_DAILY = "bing_daily"
    ANIME_ONLINE = "anime_online"


ALLOWED_ANIME_INTERVALS: tuple[int, ...] = (30, 60, 300, 600, 1440)


@dataclass(frozen=True)
class WallpaperSourceConfig:
    source: WallpaperSourceKind = WallpaperSourceKind.WINDOWS_PC
    anime_interval_minutes: int = 60
    bing_index: int = 0

    def to_dict(self) -> dict[str, Any]:
        return {
            "source": self.source.value,
            "animeIntervalMinutes": self.anime_interval_minutes,
            "bingIndex": self.bing_index,
        }


@dataclass(frozen=True)
class WallpaperSnapshot:
    webp_bytes: bytes
    etag: str
    source_kind: WallpaperSourceKind
    source_label: str
    origin_url: str = ""


def parse_wallpaper_source_config(raw: Any) -> WallpaperSourceConfig:
    """Parse external JSON/dict payload into a strict WallpaperSourceConfig."""
    if not isinstance(raw, dict):
        raise ValueError("Wallpaper config must be a JSON object")

    raw_source = str(raw.get("source", WallpaperSourceKind.WINDOWS_PC.value)).strip()
    try:
        source = WallpaperSourceKind(raw_source)
    except ValueError as exc:
        allowed = ", ".join(s.value for s in WallpaperSourceKind)
        raise ValueError(f"Unsupported wallpaper source '{raw_source}'. Allowed: {allowed}") from exc

    raw_interval = raw.get("animeIntervalMinutes", 60)
    try:
        interval = int(raw_interval)
    except (TypeError, ValueError) as exc:
        raise ValueError("animeIntervalMinutes must be an integer") from exc
    if interval not in ALLOWED_ANIME_INTERVALS:
        interval = 60

    raw_bing_idx = raw.get("bingIndex", 0)
    try:
        bing_idx = max(0, min(7, int(raw_bing_idx)))
    except (TypeError, ValueError):
        bing_idx = 0

    return WallpaperSourceConfig(
        source=source,
        anime_interval_minutes=interval,
        bing_index=bing_idx,
    )
