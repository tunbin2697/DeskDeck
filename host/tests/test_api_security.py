from __future__ import annotations

from pathlib import Path

from aiohttp.test_utils import TestClient, TestServer
from PIL import Image

from host.adapters.config_repo import JsonConfigRepository
from host.adapters.http_ws_server import DeskDeckServer
from host.adapters.icon_provider import LocalIconProvider
from host.adapters.system_controls import ACTION_CATALOG, PRESET_CATALOG
from host.domain.models import (
    AudioSessionInfo,
    MonitorInfo,
    PcContextState,
)
from host.tests.test_deck_service import FakeExecutor
from host.use_cases.deck_service import DeckService


class FakeSystemControls:
    def list_audio_sessions(self) -> list[AudioSessionInfo]:
        return [AudioSessionInfo(id="chrome.exe", name="chrome", volume=80, muted=False)]

    def set_app_volume(self, app_name: str, level: int) -> bool:
        return True

    def list_monitors(self) -> list[MonitorInfo]:
        return [MonitorInfo(id=0, name="LG UltraGear", brightness=65)]

    def set_monitor_brightness(self, monitor_index: int, level: int) -> bool:
        return True

    def get_pc_context(self) -> PcContextState:
        return PcContextState(active_app="Code.exe", mode="focus")

    def get_action_catalog(self) -> list[dict]:
        return [item.to_dict() for item in ACTION_CATALOG]

    def get_preset_catalog(self) -> list[dict]:
        return [dict(item) for item in PRESET_CATALOG]


def _make_server(tmp_path: Path) -> tuple[DeskDeckServer, str, str]:
    icons_dir = tmp_path / "icons"
    icons_dir.mkdir()
    Image.new("RGBA", (64, 64), (255, 180, 0, 255)).save(icons_dir / "sparkles.webp", format="WEBP")

    config_path = tmp_path / "config.json"
    example_path = tmp_path / "config.example.json"
    example_path.write_text(
        """{
  "port": 8765,
  "discoveryPort": 53841,
  "hostName": "TestHost",
  "gridColumns": 5,
  "buttons": [
    {"id": "vol_up", "label": "Vol+", "icon": "volume_up", "color": "#3B82F6", "action": "volume_up", "step": 5},
    {"id": "app_calc", "label": "Calc", "icon": "calculate", "color": "#EC4899", "action": "launch_app", "target": "calc.exe"}
  ]
}""",
        encoding="utf-8",
    )

    config_repo = JsonConfigRepository(
        project_root=tmp_path,
        config_path=config_path,
        example_path=example_path,
        pairing_path=tmp_path / ".pairing.json",
    )
    pin = "654321"
    token = "secret-bearer-token-value-1234567890"
    service = DeckService(
        config_repo,
        FakeExecutor(),
        icon_provider=LocalIconProvider(icons_dir),
        system_controls=FakeSystemControls(),
    )
    srv = DeskDeckServer(service, pin=pin, token=token, host_name="TestHost", poll_interval_sec=60.0)
    return srv, pin, token


async def test_auth_pairing_rate_limit_and_ws(tmp_path: Path) -> None:
    srv, pin, token = _make_server(tmp_path)
    app = srv.build_app()

    async with TestClient(TestServer(app)) as client:
        health = await client.get("/api/v1/health")
        assert health.status == 200
        assert (await health.json())["hostName"] == "TestHost"

        unauth = await client.get("/api/v1/deck")
        assert unauth.status == 401

        for _ in range(10):
            bad = await client.post("/api/v1/pair", json={"pin": "000000"})
            assert bad.status == 401
        limited = await client.post("/api/v1/pair", json={"pin": "000000"})
        assert limited.status == 429

        srv._failed_pair_attempts.clear()
        good = await client.post("/api/v1/pair", json={"pin": pin, "deviceName": "TestPhone"})
        assert good.status == 200
        pair_body = await good.json()
        device_token = pair_body["token"]
        assert isinstance(device_token, str) and len(device_token) >= 32
        assert pair_body["deviceId"].startswith("dev_")

        headers = {"Authorization": f"Bearer {device_token}"}
        deck_resp = await client.get("/api/v1/deck", headers=headers)
        assert deck_resp.status == 200
        deck = await deck_resp.json()
        assert deck["hostName"] == "TestHost"
        assert "slideshow" not in deck

        # Test catalog, icon serving & path traversal rejection, mixer
        cat_resp = await client.get("/api/v1/catalog", headers=headers)
        assert cat_resp.status == 200
        cat = await cat_resp.json()
        assert "sparkles" in cat["icons"]
        assert any(a["action"] == "open_url" for a in cat["actions"])
        assert any(p["id"] == "preset_terminal" for p in cat["presets"])

        icon_resp = await client.get("/api/v1/icons/sparkles", headers=headers)
        assert icon_resp.status == 200
        bad_icon = await client.get("/api/v1/icons/..%2F..%2Fsecret", headers=headers)
        assert bad_icon.status == 404

        mixer_resp = await client.get("/api/v1/mixer", headers=headers)
        assert mixer_resp.status == 200
        mixer = await mixer_resp.json()
        assert mixer["audioSessions"][0]["name"] == "chrome"
        assert mixer["monitors"][0]["brightness"] == 65

        # Test PUT /api/v1/deck/buttons validation and persistence
        bad_put = await client.put(
            "/api/v1/deck/buttons",
            headers=headers,
            json={
                "buttons": [
                    {
                        "id": "bad_url",
                        "label": "Bad",
                        "icon": "public",
                        "iconType": "material",
                        "color": "#3B82F6",
                        "action": "open_url",
                        "target": "javascript:alert(1)",
                    }
                ]
            },
        )
        assert bad_put.status == 422

        good_put = await client.put(
            "/api/v1/deck/buttons",
            headers=headers,
            json={
                "buttons": [
                    {
                        "id": "app_calc",
                        "label": "Calculator",
                        "icon": "calculate",
                        "iconType": "material",
                        "color": "#EC4899",
                        "action": "launch_app",
                        "col": 1,
                        "row": 0
                    },
                    {
                        "id": "vert_vol",
                        "label": "Vol",
                        "icon": "volume_up",
                        "iconType": "material",
                        "color": "#3B82F6",
                        "action": "volume_set",
                        "kind": "slider",
                        "sliderKind": "master_volume",
                        "col": 0,
                        "row": 0,
                        "colSpan": 1,
                        "rowSpan": 2
                    },
                    {
                        "id": "yt_btn",
                        "label": "YouTube",
                        "icon": "sparkles",
                        "iconType": "host_asset",
                        "color": "#EF4444",
                        "action": "open_url",
                        "target": "https://youtube.com",
                    }
                ]
            },
        )
        assert good_put.status == 200
        updated_deck = await good_put.json()
        assert updated_deck["buttons"][1]["rowSpan"] == 2
        assert updated_deck["buttons"][1]["colSpan"] == 1
        assert updated_deck["buttons"][2]["iconType"] == "host_asset"

        async with client.ws_connect("/ws") as ws:
            await ws.send_json({"type": "auth", "token": token})
            welcome = await ws.receive_json()
            assert welcome["type"] == "welcome"
            assert welcome["context"]["mode"] == "focus"
