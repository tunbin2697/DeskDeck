from __future__ import annotations

from typing import Any

from host.domain.models import ActionResult, PcContextState, VolumeState
from host.domain.ports import (
    IActionExecutor,
    IConfigRepository,
    IIconProvider,
    ISystemControls,
)


from host.shared.event_bus import DeckUpdatedEvent, EventBus, ThemeUpdatedEvent


class DeckService:
    """Orchestrates deck state, allowlisted actions, icons, wallpaper, and AI theme."""

    def __init__(
        self,
        config_repo: IConfigRepository,
        executor: IActionExecutor,
        icon_provider: IIconProvider | None = None,
        system_controls: ISystemControls | None = None,
        wallpaper_provider: Any = None,
        theme_director: Any = None,
        wallpaper_service: Any = None,
        event_bus: EventBus | None = None,
    ) -> None:
        self._config_repo = config_repo
        self._executor = executor
        self._icon_provider = icon_provider
        self._system_controls = system_controls
        self._wallpaper_provider = wallpaper_provider
        self._theme_director = theme_director
        self._wallpaper_service = wallpaper_service
        self._event_bus = event_bus

    def get_deck_state(self) -> dict:
        config = self._config_repo.load_config()
        volume = self._executor.get_volume_state()

        return {
            "hostName": config.host_name,
            "gridColumns": config.grid_columns,
            "volume": volume.to_dict(),
            "buttons": [btn.to_public_dict() for btn in config.buttons],
        }

    def update_buttons(self, raw_buttons: list[dict]) -> dict:
        self._config_repo.save_buttons(raw_buttons)
        return self.get_deck_state()

    def trigger_button(self, button_id: str) -> ActionResult:
        config = self._config_repo.load_config()
        button = config.find_button(button_id)
        if button is None:
            current_vol = self._executor.get_volume_state()
            return ActionResult(
                ok=False,
                button_id=button_id,
                message="Unknown or unauthorized buttonId",
                volume=current_vol,
            )

        ok, message, volume = self._executor.execute_button(button)
        return ActionResult(
            ok=ok,
            button_id=button.id,
            message=message,
            volume=volume,
        )

    def set_volume(self, level: int) -> VolumeState:
        clamped = max(0, min(100, int(level)))
        return self._executor.set_volume(clamped)

    def get_volume(self) -> VolumeState:
        return self._executor.get_volume_state()

    def get_catalog(self) -> dict:
        actions = (
            self._system_controls.get_action_catalog()
            if self._system_controls is not None
            else []
        )
        default_presets = (
            self._system_controls.get_preset_catalog()
            if self._system_controls is not None
            else []
        )
        custom_presets = self._config_repo.load_custom_presets()
        presets = custom_presets if custom_presets else default_presets
        icons = (
            self._icon_provider.list_icons()
            if self._icon_provider is not None
            else []
        )
        return {"actions": actions, "presets": presets, "icons": icons}

    def get_icon_bytes(self, name: str) -> bytes | None:
        if self._icon_provider is None:
            return None
        return self._icon_provider.get_icon_bytes(name)

    def get_mixer_state(self) -> dict:
        if self._system_controls is None:
            return {"audioSessions": [], "monitors": []}
        sessions = self._system_controls.list_audio_sessions()
        monitors = self._system_controls.list_monitors()
        return {
            "audioSessions": [s.to_dict() for s in sessions],
            "monitors": [m.to_dict() for m in monitors],
        }

    def set_app_volume(self, app_name: str, level: int) -> bool:
        if self._system_controls is None:
            return False
        return self._system_controls.set_app_volume(app_name, level)

    def set_monitor_brightness(self, monitor_index: int, level: int) -> bool:
        if self._system_controls is None:
            return False
        return self._system_controls.set_monitor_brightness(monitor_index, level)

    def get_pc_context(self) -> PcContextState:
        if self._system_controls is None:
            return PcContextState(active_app="", mode="normal")
        return self._system_controls.get_pc_context()

    def get_wallpaper(self) -> tuple[bytes, str, str] | None:
        if self._wallpaper_service is not None:
            snap = self._wallpaper_service.get_cached_snapshot()
            if snap is not None:
                return snap.webp_bytes, snap.etag, snap.source_label
        if self._wallpaper_provider is None:
            return None
        return self._wallpaper_provider.get_wallpaper_webp()

    async def get_active_wallpaper(
        self, *, force: bool = False
    ) -> tuple[bytes, str, str] | None:
        if self._wallpaper_service is not None:
            snap = await self._wallpaper_service.get_active_wallpaper(force=force)
            if snap is not None:
                return snap.webp_bytes, snap.etag, snap.source_label
            return None
        return self.get_wallpaper()

    def get_wallpaper_config(self) -> dict:
        if self._wallpaper_service is not None:
            return self._wallpaper_service.config.to_dict()
        return {"source": "windows_pc", "animeIntervalMinutes": 60, "bingIndex": 0}

    async def set_wallpaper_source(
        self,
        raw_config: dict,
        *,
        refresh_ai: bool = True,
    ) -> tuple[dict, dict]:
        if self._wallpaper_service is not None:
            await self._wallpaper_service.set_source_config(
                raw_config, refresh_ai=refresh_ai
            )
        spec = await self.get_idle_theme(refresh=refresh_ai, force_wallpaper=False)
        return self.get_wallpaper_config(), spec

    def get_button_by_id(self, button_id: str) -> Any:
        config = self._config_repo.load_config()
        return config.find_button(button_id)

    def get_ai_debug_info(self) -> dict:
        if self._theme_director is None or not hasattr(self._theme_director, "get_debug_info"):
            return {"source": "local", "selectedModel": "Local", "attempts": []}
        return self._theme_director.get_debug_info()

    def apply_manual_theme_override(self, override: dict) -> dict:
        from host.adapters.theme_catalog import build_theme_payload

        wp = self.get_wallpaper()
        _, etag, wp_source = wp if wp is not None else (None, "", "None")
        if self._theme_director is not None and hasattr(
            self._theme_director, "apply_manual_override"
        ):
            spec = self._theme_director.apply_manual_override(override)
        else:
            spec = build_theme_payload(
                str(override.get("themeId", "notion_dark")), source="manual"
            )
        return {**spec, "wallpaperSource": wp_source, "wallpaperEtag": etag}

    async def get_idle_theme(
        self,
        refresh: bool = False,
        *,
        force_wallpaper: bool | None = None,
    ) -> dict:
        from host.adapters.theme_catalog import build_theme_payload

        should_force_wp = refresh if force_wallpaper is None else force_wallpaper
        wp = await self.get_active_wallpaper(force=should_force_wp)
        webp_bytes, etag, wp_source = wp if wp is not None else (None, "", "None")
        if self._theme_director is None:
            spec = build_theme_payload("notion_dark", source="local")
        else:
            spec = await self._theme_director.analyze_wallpaper(
                webp_bytes, etag, force=refresh
            )
        return {**spec, "wallpaperSource": wp_source, "wallpaperEtag": etag}

    async def publish_deck_updated(self, deck_state: dict, origin: str) -> None:
        if self._event_bus is not None:
            await self._event_bus.publish(
                DeckUpdatedEvent(deck_state=deck_state, origin=origin)
            )

    async def publish_theme_updated(self, spec: dict, origin: str) -> None:
        if self._event_bus is not None:
            await self._event_bus.publish(
                ThemeUpdatedEvent(spec=spec, origin=origin)
            )
