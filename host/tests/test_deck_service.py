from __future__ import annotations

from pathlib import Path

from host.domain.models import (
    ActionType,
    DeckButton,
    HostConfig,
    VolumeState,
)
from host.use_cases.deck_service import DeckService


class FakeConfigRepo:
    def __init__(self, config: HostConfig) -> None:
        self._config = config

    def load_config(self) -> HostConfig:
        return self._config

    def load_custom_presets(self) -> list[dict]:
        return []

    def save_buttons(self, raw_buttons: list[dict]) -> HostConfig:
        return self._config

    def get_or_create_pairing(self) -> tuple[str, str]:
        return ("123456", "test-token-123456789012345678901234567890")

    def rotate_pairing(self) -> tuple[str, str]:
        return self.get_or_create_pairing()


class FakeExecutor:
    def __init__(self) -> None:
        self.volume = VolumeState(level=40, muted=False)
        self.executed: list[str] = []

    def get_volume_state(self) -> VolumeState:
        return self.volume

    def set_volume(self, level: int) -> VolumeState:
        self.volume = VolumeState(level=level, muted=False)
        return self.volume

    def adjust_volume(self, delta: int) -> VolumeState:
        nxt = max(0, min(100, self.volume.level + delta))
        self.volume = VolumeState(level=nxt, muted=self.volume.muted)
        return self.volume

    def toggle_mute(self) -> VolumeState:
        self.volume = VolumeState(level=self.volume.level, muted=not self.volume.muted)
        return self.volume

    def send_media_key(self, action_name: str) -> str:
        return action_name

    def launch_app(self, target: str) -> str:
        return target

    def execute_button(self, button: DeckButton) -> tuple[bool, str, VolumeState]:
        self.executed.append(button.id)
        if button.action == ActionType.VOLUME_UP:
            vol = self.adjust_volume(button.step)
            return True, f"Volume {vol.level}%", vol
        return True, f"Executed {button.id}", self.volume


def _build_service() -> tuple[DeckService, FakeExecutor]:
    config = HostConfig(
        port=8765,
        discovery_port=53841,
        host_name="TestPC",
        grid_columns=3,
        buttons=(
            DeckButton(
                id="vol_up",
                label="Vol +5%",
                icon="volume_up",
                color="#3B82F6",
                action=ActionType.VOLUME_UP,
                step=5,
            ),
            DeckButton(
                id="secret_app",
                label="Secret",
                icon="terminal",
                color="#10B981",
                action=ActionType.LAUNCH_APP,
                target=r"C:\Private\tool.exe --secret",
            ),
        ),
    )
    executor = FakeExecutor()
    service = DeckService(FakeConfigRepo(config), executor)
    return service, executor


def test_get_deck_state_sanitizes_targets() -> None:
    service, _ = _build_service()
    state = service.get_deck_state()

    assert state["hostName"] == "TestPC"
    assert len(state["buttons"]) == 2
    for btn in state["buttons"]:
        assert "target" not in btn
    assert "slideshow" not in state


def test_trigger_allowlisted_button_succeeds() -> None:
    service, executor = _build_service()
    res = service.trigger_button("vol_up")

    assert res.ok is True
    assert res.volume.level == 45
    assert executor.executed == ["vol_up"]


def test_trigger_unknown_button_rejected() -> None:
    service, executor = _build_service()
    res = service.trigger_button("rm -rf /")

    assert res.ok is False
    assert "Unknown" in res.message
    assert executor.executed == []


def test_set_volume_clamps_bounds() -> None:
    service, _ = _build_service()
    assert service.set_volume(150).level == 100
    assert service.set_volume(-20).level == 0


def test_save_buttons_preserves_existing_and_preset_targets(tmp_path: Path) -> None:
    import json
    from host.adapters.config_repo import JsonConfigRepository

    cfg_path = tmp_path / "config.json"
    cfg_path.write_text(
        json.dumps(
            {
                "port": 8765,
                "discoveryPort": 53841,
                "hostName": "TestPC",
                "gridColumns": 5,
                "buttons": [
                    {
                        "id": "existing_app",
                        "label": "My App",
                        "icon": "apps",
                        "color": "#3B82F6",
                        "action": "launch_app",
                        "target": "notepad.exe",
                    }
                ],
                "slideshow": {"photosDir": ".", "intervalSeconds": 8, "maxWidth": 720},
            }
        ),
        encoding="utf-8",
    )
    repo = JsonConfigRepository(project_root=tmp_path, config_path=cfg_path)
    saved = repo.save_buttons(
        [
            {
                "id": "existing_app",
                "label": "My App",
                "icon": "apps",
                "color": "#3B82F6",
                "action": "launch_app",
            },
            {
                "id": "new_terminal",
                "label": "Terminal",
                "icon": "terminal",
                "color": "#64748B",
                "action": "launch_app",
            },
        ]
    )
    targets = {b.id: b.target for b in saved.buttons}
    assert targets["existing_app"] == "notepad.exe"
    assert targets["new_terminal"] == "wt.exe"


def test_launch_app_focuses_existing_window_before_spawning(monkeypatch) -> None:
    from host.adapters.windows_executor import WindowsActionExecutor

    executor = WindowsActionExecutor()
    called_focus: list[tuple[set[str], bool]] = []
    spawned: list[object] = []

    def fake_focus(exe_names: set[str], *, explorer_only_cabinet: bool = False) -> bool:
        called_focus.append((exe_names, explorer_only_cabinet))
        return True

    monkeypatch.setattr(executor, "_focus_running_window", fake_focus)
    monkeypatch.setattr("subprocess.Popen", lambda *a, **kw: spawned.append(a))

    msg = executor.launch_app("wt.exe")
    assert msg == "Focused wt.exe"
    assert "windowsterminal.exe" in called_focus[0][0]
    assert spawned == []
