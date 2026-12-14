from __future__ import annotations

from dataclasses import dataclass, field
from enum import Enum
from typing import Optional


class ActionType(str, Enum):
    LAUNCH_APP = "launch_app"
    OPEN_URL = "open_url"
    VOLUME_UP = "volume_up"
    VOLUME_DOWN = "volume_down"
    VOLUME_SET = "volume_set"
    VOLUME_MUTE = "volume_mute"
    MIC_MUTE = "mic_mute"
    BRIGHTNESS_SET = "brightness_set"
    MEDIA_PLAY_PAUSE = "media_play_pause"
    MEDIA_NEXT = "media_next"
    MEDIA_PREV = "media_prev"
    LOCK_SCREEN = "lock_screen"
    SLEEP_PC = "sleep_pc"
    SHOW_DESKTOP = "show_desktop"
    SCREENSHOT = "screenshot"
    WINDOW_CLOSE = "window_close"
    WINDOW_SWITCH = "window_switch"
    DESKTOP_PREV = "desktop_prev"
    DESKTOP_NEXT = "desktop_next"
    HOTKEY = "hotkey"


@dataclass(frozen=True)
class DeckButton:
    """Configured deck button or slider widget on the host."""

    id: str
    label: str
    icon: str
    color: str
    action: ActionType
    icon_type: str = "material"
    target: Optional[str] = None
    step: int = 5
    kind: str = "button"
    col: int = -1
    row: int = -1
    col_span: int = 1
    row_span: int = 1
    slider_kind: str = "master_volume"
    monitor_index: int = 0

    def to_public_dict(self) -> dict:
        """Return sanitized button/widget metadata safe to send to mobile clients."""
        data: dict = {
            "id": self.id,
            "label": self.label,
            "icon": self.icon,
            "iconType": self.icon_type,
            "color": self.color,
            "action": self.action.value,
            "kind": self.kind,
            "col": self.col,
            "row": self.row,
            "colSpan": self.col_span,
            "rowSpan": self.row_span,
            "sliderKind": self.slider_kind,
            "monitorIndex": self.monitor_index,
            "step": self.step,
        }
        if self.target and (
            self.action in (ActionType.LAUNCH_APP, ActionType.OPEN_URL, ActionType.HOTKEY)
            or self.kind == "slider"
        ):
            data["hasTarget"] = True
            if self.action in (ActionType.OPEN_URL, ActionType.HOTKEY) or self.kind == "slider":
                data["target"] = self.target
        return data

    def to_config_dict(self) -> dict:
        data: dict = {
            "id": self.id,
            "label": self.label,
            "icon": self.icon,
            "iconType": self.icon_type,
            "color": self.color,
            "action": self.action.value,
            "kind": self.kind,
            "col": self.col,
            "row": self.row,
            "colSpan": self.col_span,
            "rowSpan": self.row_span,
        }
        if self.kind == "slider":
            data["sliderKind"] = self.slider_kind
            data["monitorIndex"] = self.monitor_index
        if self.target is not None:
            data["target"] = self.target
        if self.action in (
            ActionType.VOLUME_UP,
            ActionType.VOLUME_DOWN,
            ActionType.VOLUME_SET,
            ActionType.BRIGHTNESS_SET,
        ):
            data["step"] = self.step
            if self.action == ActionType.BRIGHTNESS_SET:
                data["monitorIndex"] = self.monitor_index
        return data


@dataclass(frozen=True)
class VolumeState:
    level: int
    muted: bool

    def to_dict(self) -> dict:
        return {"level": self.level, "muted": self.muted}


@dataclass(frozen=True)
class AudioSessionInfo:
    id: str
    name: str
    volume: int
    muted: bool

    def to_dict(self) -> dict:
        return {
            "id": self.id,
            "name": self.name,
            "volume": self.volume,
            "muted": self.muted,
        }


@dataclass(frozen=True)
class MonitorInfo:
    id: int
    name: str
    brightness: int

    def to_dict(self) -> dict:
        return {
            "id": self.id,
            "name": self.name,
            "brightness": self.brightness,
        }


@dataclass(frozen=True)
class PcContextState:
    active_app: str
    mode: str

    def to_dict(self) -> dict:
        return {"activeApp": self.active_app, "mode": self.mode}


@dataclass(frozen=True)
class ActionCatalogItem:
    action: str
    label: str
    category: str
    needs_target: bool = False
    target_hint: str = ""
    kind: str = "button"
    slider_kind: str = "master_volume"
    default_step: int | None = None
    step_label: str = ""
    step_min: int = 1
    step_max: int = 100
    needs_monitor: bool = False
    default_icon: str = "apps"

    def to_dict(self) -> dict:
        return {
            "action": self.action,
            "label": self.label,
            "category": self.category,
            "needsTarget": self.needs_target,
            "targetHint": self.target_hint,
            "kind": self.kind,
            "sliderKind": self.slider_kind,
            "defaultStep": self.default_step,
            "stepLabel": self.step_label,
            "stepMin": self.step_min,
            "stepMax": self.step_max,
            "needsMonitor": self.needs_monitor,
            "defaultIcon": self.default_icon,
        }


@dataclass(frozen=True)
class ActionResult:
    ok: bool
    button_id: str
    message: str
    volume: VolumeState

    def to_dict(self) -> dict:
        return {
            "ok": self.ok,
            "buttonId": self.button_id,
            "message": self.message,
            "volume": self.volume.to_dict(),
        }


@dataclass(frozen=True)
class HostConfig:
    port: int
    discovery_port: int
    host_name: str
    grid_columns: int
    buttons: tuple[DeckButton, ...] = field(default_factory=tuple)

    def find_button(self, button_id: str) -> Optional[DeckButton]:
        for btn in self.buttons:
            if btn.id == button_id:
                return btn
        return None
