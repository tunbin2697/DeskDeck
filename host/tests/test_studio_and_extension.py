from __future__ import annotations

import asyncio
from pathlib import Path

from aiohttp.test_utils import TestClient, TestServer

from host.adapters.ai_theme_director import AiThemeDirector
from host.adapters.http_ws_server import DeskDeckServer
from host.domain.models import ActionType, DeckButton, HostConfig, VolumeState
from host.use_cases.deck_service import DeckService


class _FakeRepo:
    def __init__(self) -> None:
        self._buttons = (
            DeckButton(
                id="btn_yt",
                label="YouTube",
                icon="public",
                color="#EF4444",
                action=ActionType.OPEN_URL,
                target="https://youtube.com",
            ),
        )

    def load_config(self) -> HostConfig:
        return HostConfig(
            port=8765,
            discovery_port=8766,
            host_name="StudioPC",
            grid_columns=5,
            buttons=self._buttons,
        )

    def save_buttons(self, raw_buttons: list[dict]) -> HostConfig:
        return self.load_config()

    def load_custom_presets(self) -> list[dict]:
        return []


class _FakeExecutor:
    def __init__(self) -> None:
        self.fallback_called = False

    def get_volume_state(self) -> VolumeState:
        return VolumeState(level=50, muted=False)

    def execute_button(self, button: DeckButton) -> tuple[bool, str, VolumeState]:
        self.fallback_called = True
        return True, f"fallback {button.target}", self.get_volume_state()

    def set_volume(self, level: int) -> VolumeState:
        return VolumeState(level=level, muted=False)


async def test_studio_routes_ai_override_and_extension_bridge() -> None:
    root = Path(__file__).resolve().parents[2]
    director = AiThemeDirector(project_root=root, api_key="")
    executor = _FakeExecutor()
    service = DeckService(
        config_repo=_FakeRepo(),
        executor=executor,
        theme_director=director,
    )
    server = DeskDeckServer(
        deck_service=service,
        pin="123456",
        token="studio-secret-token",
        host_name="StudioPC",
    )
    app = server.build_app()

    async with TestClient(TestServer(app)) as client:
        # 1. Studio HTML & State work on loopback
        resp_html = await client.get("/studio")
        assert resp_html.status == 200
        text = await resp_html.text()
        assert "DeskDeck Studio" in text

        resp_state = await client.get("/api/v1/studio/state")
        assert resp_state.status == 200
        state = await resp_state.json()
        assert state["hostName"] == "StudioPC"
        assert state["extensionConnected"] is False

        # 2. Manual AI override updates debug info and returns valid theme
        resp_ov = await client.post(
            "/api/v1/studio/ai/override",
            json={
                "themeId": "tokyo_night",
                "layoutPreset": "cluster_left_clock_right",
                "scrimOpacity": 0.42,
                "fontStyle": "mono",
                "showPomodoro": False,
            },
        )
        assert resp_ov.status == 200
        ov_data = await resp_ov.json()
        assert ov_data["spec"]["themeId"] == "tokyo_night"
        assert ov_data["spec"]["source"] == "manual"
        assert ov_data["aiDebug"]["selectedModel"] == "Studio Override"

        # 3. Connect Extension WS and verify open_url routes to extension instead of OS fallback
        async with client.ws_connect("/ws/extension") as ext_ws:
            await ext_ws.send_json({"type": "auth", "token": "studio-secret-token"})
            welcome = await ext_ws.receive_json()
            assert welcome["type"] == "welcome"

            async with client.ws_connect(
                "/ws", headers={"Authorization": "Bearer studio-secret-token"}
            ) as mob_ws:
                await mob_ws.receive_json()  # welcome

                async def _ext_responder() -> None:
                    req = await ext_ws.receive_json()
                    assert req["type"] == "focus_or_open"
                    assert req["url"] == "https://youtube.com"
                    await ext_ws.send_json(
                        {
                            "type": "focus_result",
                            "requestId": req["requestId"],
                            "ok": True,
                            "action": "focused",
                        }
                    )

                task = asyncio.create_task(_ext_responder())
                await mob_ws.send_json({"type": "trigger", "buttonId": "btn_yt"})
                action_res = await mob_ws.receive_json()
                await task

                assert action_res["type"] == "action_result"
                assert action_res["ok"] is True
                assert "focused" in action_res["message"]
                assert executor.fallback_called is False
