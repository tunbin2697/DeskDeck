from __future__ import annotations

from datetime import datetime
from pathlib import Path

import pytest
from aiohttp.test_utils import TestClient, TestServer

from host.adapters.ai_theme_director import AiThemeDirector
from host.adapters.http_ws_server import DeskDeckServer
from host.domain.models import ActionType, DeckButton, HostConfig, VolumeState
from host.features.wallpaper.core import (
    compute_time_slot_key,
    parse_bing_image_urls,
    parse_wallhaven_image_urls,
    pick_url_for_slot,
)
from host.features.wallpaper.handler import WallpaperService
from host.features.wallpaper.schema import (
    WallpaperSourceKind,
    parse_wallpaper_source_config,
)
from host.shared.event_bus import DeckUpdatedEvent, EventBus
from host.use_cases.deck_service import DeckService


def test_wallpaper_core_is_pure_and_deterministic() -> None:
    dt = datetime(2026, 12, 14, 15, 45)
    assert compute_time_slot_key(60, dt) == "20261214_15"
    assert compute_time_slot_key(30, dt) == "20261214_31"

    urls = ["https://a.test/1.jpg", "https://a.test/2.jpg", "https://a.test/3.jpg"]
    picked_a = pick_url_for_slot(urls, "20261214_15")
    picked_b = pick_url_for_slot(urls, "20261214_15")
    assert picked_a == picked_b
    assert picked_a in urls

    bing = parse_bing_image_urls({"images": [{"url": "/th?id=OHR.Test.jpg"}]})
    assert bing == ["https://www.bing.com/th?id=OHR.Test.jpg"]

    wh = parse_wallhaven_image_urls({"data": [{"path": "https://w.wallhaven.cc/full/1.jpg"}]})
    assert wh == ["https://w.wallhaven.cc/full/1.jpg"]


def test_parse_wallpaper_source_config_rejects_invalid_source() -> None:
    cfg = parse_wallpaper_source_config(
        {"source": "anime_online", "animeIntervalMinutes": 300, "bingIndex": 2}
    )
    assert cfg.source == WallpaperSourceKind.ANIME_ONLINE
    assert cfg.anime_interval_minutes == 300
    assert cfg.bing_index == 2

    with pytest.raises(ValueError):
        parse_wallpaper_source_config({"source": "unknown_source"})


class _EditableFakeRepo:
    def __init__(self) -> None:
        self._buttons = (
            DeckButton(
                id="btn_1",
                label="Terminal",
                icon="terminal",
                color="#64748B",
                action=ActionType.LAUNCH_APP,
                target="wt.exe",
            ),
        )

    def load_config(self) -> HostConfig:
        return HostConfig(
            port=8765,
            discovery_port=8766,
            host_name="SlicePC",
            grid_columns=5,
            buttons=self._buttons,
        )

    def save_buttons(self, raw_buttons: list[dict]) -> HostConfig:
        saved = []
        for b in raw_buttons:
            saved.append(
                DeckButton(
                    id=str(b["id"]),
                    label=str(b["label"]),
                    icon=str(b.get("icon", "apps")),
                    color=str(b.get("color", "#3B82F6")),
                    action=ActionType(b.get("action", "open_url")),
                    target=b.get("target"),
                    col=int(b.get("col", 0)),
                    row=int(b.get("row", 0)),
                )
            )
        self._buttons = tuple(saved)
        return self.load_config()

    def load_custom_presets(self) -> list[dict]:
        return []


class _DummyExecutor:
    def get_volume_state(self) -> VolumeState:
        return VolumeState(level=45, muted=False)

    def execute_button(self, button: DeckButton) -> tuple[bool, str, VolumeState]:
        return True, "ok", self.get_volume_state()

    def set_volume(self, level: int) -> VolumeState:
        return VolumeState(level=level, muted=False)


async def test_studio_deck_save_and_sync_broadcast_via_event_bus(tmp_path: Path) -> None:
    bus = EventBus()
    captured: list[DeckUpdatedEvent] = []
    bus.subscribe(DeckUpdatedEvent, lambda ev: captured.append(ev))

    wp_service = WallpaperService(project_root=tmp_path, event_bus=bus)
    director = AiThemeDirector(project_root=Path(__file__).resolve().parents[2], api_key="")
    service = DeckService(
        config_repo=_EditableFakeRepo(),
        executor=_DummyExecutor(),
        theme_director=director,
        wallpaper_service=wp_service,
        event_bus=bus,
    )
    server = DeskDeckServer(
        deck_service=service,
        pin="654321",
        token="slice-secret",
        host_name="SlicePC",
    )

    async with TestClient(TestServer(server.build_app())) as client:
        resp_put = await client.put(
            "/api/v1/studio/deck/buttons",
            json={
                "buttons": [
                    {
                        "id": "btn_zalo",
                        "label": "Zalo Web",
                        "action": "open_url",
                        "target": "https://chat.zalo.me",
                        "icon": "public",
                        "color": "#06B6D4",
                        "col": 1,
                        "row": 2,
                    }
                ]
            },
        )
        assert resp_put.status == 200
        body = await resp_put.json()
        assert body["deck"]["buttons"][0]["label"] == "Zalo Web"
        assert len(captured) == 1
        assert captured[0].origin == "studio"

        resp_sync = await client.post("/api/v1/studio/sync")
        assert resp_sync.status == 200
        sync_body = await resp_sync.json()
        assert sync_body["ok"] is True
