from __future__ import annotations

import json
import re
import secrets
import socket
from pathlib import Path

from host.domain.models import (
    ActionType,
    DeckButton,
    HostConfig,
)

VALID_ICON_TYPES = {"material", "host_asset", "url"}
VALID_KINDS = {"button", "slider"}
VALID_SLIDER_KINDS = {"master_volume", "monitor_brightness", "app_volume"}
_SAFE_ID_RE = re.compile(r"^[a-zA-Z0-9_-]{1,48}$")
_HEX_COLOR_RE = re.compile(r"^#[0-9a-fA-F]{6}$")


class JsonConfigRepository:
    """Loads/saves HostConfig from JSON and manages pairing PIN/bearer token."""

    def __init__(
        self,
        project_root: Path,
        config_path: Path | None = None,
        example_path: Path | None = None,
        pairing_path: Path | None = None,
    ) -> None:
        self._root = project_root.resolve()
        host_dir = self._root / "host"
        self._config_path = config_path or (host_dir / "config.json")
        self._example_path = example_path or (host_dir / "config.example.json")
        self._pairing_path = pairing_path or (host_dir / ".pairing.json")

    def _ensure_config_file(self) -> None:
        if not self._config_path.exists():
            if self._example_path.exists():
                self._config_path.parent.mkdir(parents=True, exist_ok=True)
                self._config_path.write_text(
                    self._example_path.read_text(encoding="utf-8"),
                    encoding="utf-8",
                )
            else:
                raise FileNotFoundError(
                    f"Missing both {self._config_path} and {self._example_path}"
                )

    def _parse_button(self, item: dict) -> DeckButton:
        icon_type = str(item.get("iconType", "material"))
        if icon_type not in VALID_ICON_TYPES:
            icon_type = "material"
        kind = str(item.get("kind", "button"))
        if kind not in VALID_KINDS:
            kind = "button"
        slider_kind = str(item.get("sliderKind", "master_volume"))
        if slider_kind not in VALID_SLIDER_KINDS:
            slider_kind = "master_volume"
        raw_action = str(
            item.get("action") or ("volume_set" if kind == "slider" else "launch_app")
        )
        col_span = max(1, min(3, int(item.get("colSpan", 2 if kind == "slider" else 1))))
        row_span = max(1, min(3, int(item.get("rowSpan", 1)))) if kind == "slider" else 1
        if row_span > 1:
            col_span = 1

        return DeckButton(
            id=str(item["id"]),
            label=str(item["label"]),
            icon=str(item.get("icon", "apps")),
            icon_type=icon_type,
            color=str(item.get("color", "#3B82F6")),
            action=ActionType(raw_action),
            target=item.get("target"),
            step=int(item.get("step", 5)),
            kind=kind,
            col=int(item.get("col", -1)),
            row=int(item.get("row", -1)),
            col_span=col_span,
            row_span=row_span,
            slider_kind=slider_kind,
            monitor_index=max(0, int(item.get("monitorIndex", 0))),
        )

    def load_config(self) -> HostConfig:
        self._ensure_config_file()
        raw = json.loads(self._config_path.read_text(encoding="utf-8"))

        buttons = [self._parse_button(item) for item in raw.get("buttons", [])]

        default_name = socket.gethostname() or "Windows PC"
        return HostConfig(
            port=int(raw.get("port", 8765)),
            discovery_port=int(raw.get("discoveryPort", 53841)),
            host_name=str(raw.get("hostName") or default_name),
            grid_columns=max(2, min(6, int(raw.get("gridColumns", 5)))),
            buttons=tuple(buttons),
        )

    def load_custom_presets(self) -> list[dict]:
        self._ensure_config_file()
        raw = json.loads(self._config_path.read_text(encoding="utf-8"))
        presets = raw.get("presets")
        return [p for p in presets if isinstance(p, dict)] if isinstance(presets, list) else []

    def _find_preset_target(self, action: ActionType, label: str) -> str | None:
        from host.adapters.system_controls import PRESET_CATALOG

        norm_label = label.strip().lower()
        for catalog in (self.load_custom_presets(), PRESET_CATALOG):
            for preset in catalog:
                if str(preset.get("action", "")) != action.value:
                    continue
                if str(preset.get("label", "")).strip().lower() == norm_label:
                    target = str(preset.get("target") or "").strip()
                    if target:
                        return target
        return None

    def save_buttons(self, raw_buttons: list[dict]) -> HostConfig:
        if not isinstance(raw_buttons, list) or len(raw_buttons) > 60:
            raise ValueError("buttons must be a list of at most 60 items")

        current_cfg = self.load_config()
        existing_by_id = {b.id: b for b in current_cfg.buttons}
        raw_config = json.loads(self._config_path.read_text(encoding="utf-8"))

        validated: list[dict] = []
        seen_ids: set[str] = set()
        for entry in raw_buttons:
            if not isinstance(entry, dict):
                raise ValueError("Each button must be an object")

            btn_id = str(entry.get("id", "")).strip()
            if not _SAFE_ID_RE.match(btn_id):
                raise ValueError(f"Invalid button id: {btn_id!r}")
            if btn_id in seen_ids:
                raise ValueError(f"Duplicate button id: {btn_id!r}")
            seen_ids.add(btn_id)

            label = str(entry.get("label", "")).strip()[:40]
            if not label:
                raise ValueError(f"Button {btn_id} requires a non-empty label")

            kind = str(entry.get("kind", "button"))
            if kind not in VALID_KINDS:
                raise ValueError(f"Invalid kind: {kind!r}")

            slider_kind = str(entry.get("sliderKind", "master_volume"))
            if slider_kind not in VALID_SLIDER_KINDS:
                raise ValueError(f"Invalid sliderKind: {slider_kind!r}")

            raw_action = str(entry.get("action") or ("volume_set" if kind == "slider" else ""))
            action = ActionType(raw_action)
            icon_type = str(entry.get("iconType", "material"))
            if icon_type not in VALID_ICON_TYPES:
                raise ValueError(f"Invalid iconType: {icon_type!r}")

            icon = str(entry.get("icon", "apps")).strip()[:512]
            if icon_type == "url" and icon and not icon.startswith(("http://", "https://")):
                raise ValueError("Network icon URL must start with http:// or https://")

            color = str(entry.get("color", "#3B82F6")).strip()
            if not _HEX_COLOR_RE.match(color):
                color = "#3B82F6"

            target = entry.get("target")
            if target is not None:
                target = str(target).strip()
            # Preserve server-side target or fall back to catalog preset target
            if (not target) and btn_id in existing_by_id and existing_by_id[btn_id].action == action:
                target = existing_by_id[btn_id].target
            if (not target) and action in (ActionType.LAUNCH_APP, ActionType.OPEN_URL):
                target = self._find_preset_target(action, label)

            if kind == "button":
                if action == ActionType.OPEN_URL:
                    if not target or not target.startswith(("http://", "https://")):
                        raise ValueError(
                            f"Button {btn_id} with open_url requires an http(s):// target"
                        )
                elif action == ActionType.LAUNCH_APP and not target:
                    raise ValueError(f"Button {btn_id} with launch_app requires a target")

            col = max(-1, min(10, int(entry.get("col", -1))))
            row = max(-1, min(10, int(entry.get("row", -1))))
            col_span = max(1, min(3, int(entry.get("colSpan", 2 if kind == "slider" else 1))))
            row_span = max(1, min(3, int(entry.get("rowSpan", 1)))) if kind == "slider" else 1
            if kind == "button":
                col_span = 1
            elif row_span > 1:
                col_span = 1
            monitor_index = max(0, min(10, int(entry.get("monitorIndex", 0))))

            btn = DeckButton(
                id=btn_id,
                label=label,
                icon=icon,
                icon_type=icon_type,
                color=color,
                action=action,
                target=target,
                step=max(0, min(100, int(entry.get("step", 5)))),
                kind=kind,
                col=col,
                row=row,
                col_span=col_span,
                row_span=row_span,
                slider_kind=slider_kind,
                monitor_index=monitor_index,
            )
            validated.append(btn.to_config_dict())

        raw_config["buttons"] = validated
        tmp_path = self._config_path.with_suffix(".tmp")
        tmp_path.write_text(json.dumps(raw_config, indent=2, ensure_ascii=False), encoding="utf-8")
        tmp_path.replace(self._config_path)
        return self.load_config()

    def get_or_create_pairing(self) -> tuple[str, str]:
        if self._pairing_path.exists():
            try:
                data = json.loads(self._pairing_path.read_text(encoding="utf-8"))
                pin = str(data.get("pin", ""))
                token = str(data.get("token", ""))
                if len(pin) == 6 and pin.isdigit() and len(token) >= 32:
                    return pin, token
            except (json.JSONDecodeError, OSError):
                pass
        return self.rotate_pairing()

    def rotate_pairing(self) -> tuple[str, str]:
        pin = f"{secrets.randbelow(900000) + 100000}"
        token = secrets.token_urlsafe(32)
        self._pairing_path.parent.mkdir(parents=True, exist_ok=True)
        self._pairing_path.write_text(
            json.dumps({"pin": pin, "token": token}, indent=2),
            encoding="utf-8",
        )
        return pin, token
