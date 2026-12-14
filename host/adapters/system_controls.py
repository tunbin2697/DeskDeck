from __future__ import annotations

import ctypes
import sys

from host.domain.models import (
    ActionCatalogItem,
    ActionType,
    AudioSessionInfo,
    MonitorInfo,
    PcContextState,
)

FOCUS_APPS = {
    "code.exe",
    "devenv.exe",
    "pycharm64.exe",
    "idea64.exe",
    "windowsterminal.exe",
    "wt.exe",
    "obsidian.exe",
    "notion.exe",
}

MUSIC_APPS = {
    "spotify.exe",
    "music.ui.exe",
    "vlc.exe",
    "foobar2000.exe",
    "aimp.exe",
}

ACTION_CATALOG: tuple[ActionCatalogItem, ...] = (
    # Audio
    ActionCatalogItem(ActionType.VOLUME_UP.value, "Tăng âm lượng (+%)", "Âm thanh", False, "", "button", "master_volume", 5, "Bước tăng (%)", 1, 50, False, "volume_up"),
    ActionCatalogItem(ActionType.VOLUME_DOWN.value, "Giảm âm lượng (-%)", "Âm thanh", False, "", "button", "master_volume", 5, "Bước giảm (%)", 1, 50, False, "volume_down"),
    ActionCatalogItem(ActionType.VOLUME_SET.value, "Đặt âm lượng cố định (%)", "Âm thanh", False, "", "button", "master_volume", 70, "Mức âm lượng (%)", 0, 100, False, "volume_up"),
    ActionCatalogItem(ActionType.VOLUME_MUTE.value, "Tắt / Bật tiếng (Mute)", "Âm thanh", False, "", "button", "master_volume", None, "", 1, 100, False, "volume_off"),
    ActionCatalogItem(ActionType.MIC_MUTE.value, "Tắt / Bật Micro (Win+Alt+K)", "Âm thanh", False, "", "button", "master_volume", None, "", 1, 100, False, "volume_off"),
    ActionCatalogItem("slider_master_volume", "Thanh trượt: Âm lượng tổng PC", "Âm thanh", False, "", "slider", "master_volume", None, "", 0, 100, False, "volume_up"),
    ActionCatalogItem("slider_app_volume", "Thanh trượt: Âm lượng từng App", "Âm thanh", True, "spotify.exe, chrome.exe", "slider", "app_volume", None, "", 0, 100, False, "music_note"),
    # Display
    ActionCatalogItem(ActionType.BRIGHTNESS_SET.value, "Đặt độ sáng màn hình (%)", "Màn hình", False, "", "button", "master_volume", 60, "Mức độ sáng (%)", 0, 100, True, "speed"),
    ActionCatalogItem("slider_monitor_brightness", "Thanh trượt: Độ sáng màn hình PC", "Màn hình", False, "", "slider", "monitor_brightness", None, "", 0, 100, True, "speed"),
    ActionCatalogItem(ActionType.SCREENSHOT.value, "Chụp màn hình (Win+Shift+S)", "Màn hình", False, "", "button", "master_volume", None, "", 1, 100, False, "screenshot"),
    ActionCatalogItem(ActionType.LOCK_SCREEN.value, "Khóa màn hình (Lock PC)", "Màn hình", False, "", "button", "master_volume", None, "", 1, 100, False, "lock"),
    ActionCatalogItem(ActionType.SLEEP_PC.value, "Chế độ Ngủ (Sleep PC)", "Màn hình", False, "", "button", "master_volume", None, "", 1, 100, False, "lock"),
    # Media
    ActionCatalogItem(ActionType.MEDIA_PLAY_PAUSE.value, "Phát / Tạm dừng Media", "Media", False, "", "button", "master_volume", None, "", 1, 100, False, "play_arrow"),
    ActionCatalogItem(ActionType.MEDIA_NEXT.value, "Bài kế tiếp", "Media", False, "", "button", "master_volume", None, "", 1, 100, False, "skip_next"),
    ActionCatalogItem(ActionType.MEDIA_PREV.value, "Bài trước đó", "Media", False, "", "button", "master_volume", None, "", 1, 100, False, "skip_previous"),
    # Window & System
    ActionCatalogItem(ActionType.SHOW_DESKTOP.value, "Hiện Desktop (Win+D)", "Cửa sổ & Hệ thống", False, "", "button", "master_volume", None, "", 1, 100, False, "apps"),
    ActionCatalogItem(ActionType.WINDOW_SWITCH.value, "Chuyển cửa sổ (Alt+Tab)", "Cửa sổ & Hệ thống", False, "", "button", "master_volume", None, "", 1, 100, False, "apps"),
    ActionCatalogItem(ActionType.WINDOW_CLOSE.value, "Đóng cửa sổ hiện tại (Alt+F4)", "Cửa sổ & Hệ thống", False, "", "button", "master_volume", None, "", 1, 100, False, "apps"),
    ActionCatalogItem(ActionType.DESKTOP_PREV.value, "Desktop ảo trước (Ctrl+Win+←)", "Cửa sổ & Hệ thống", False, "", "button", "master_volume", None, "", 1, 100, False, "apps"),
    ActionCatalogItem(ActionType.DESKTOP_NEXT.value, "Desktop ảo sau (Ctrl+Win+→)", "Cửa sổ & Hệ thống", False, "", "button", "master_volume", None, "", 1, 100, False, "apps"),
    ActionCatalogItem(ActionType.HOTKEY.value, "Phím tắt tùy chỉnh (Hotkey)", "Cửa sổ & Hệ thống", True, "Ctrl+Shift+M, Win+E, Alt+F4", "button", "master_volume", None, "", 1, 100, False, "code"),
    # Apps & Web
    ActionCatalogItem(ActionType.LAUNCH_APP.value, "Mở / Focus Ứng dụng (EXE)", "Ứng dụng & Web", True, "wt.exe, code, explorer.exe, calc.exe", "button", "master_volume", None, "", 1, 100, False, "terminal"),
    ActionCatalogItem(ActionType.OPEN_URL.value, "Mở / Focus Trang Web (URL)", "Ứng dụng & Web", True, "https://www.youtube.com, https://chat.zalo.me", "button", "master_volume", None, "", 1, 100, False, "public"),
)

PRESET_CATALOG: tuple[dict, ...] = (
    {"id": "preset_vol_up", "label": "Tăng âm +5%", "category": "Audio", "action": "volume_up", "icon": "volume_up", "color": "#3B82F6"},
    {"id": "preset_vol_down", "label": "Giảm âm -5%", "category": "Audio", "action": "volume_down", "icon": "volume_down", "color": "#3B82F6"},
    {"id": "preset_vol_mute", "label": "Mute / Unmute", "category": "Audio", "action": "volume_mute", "icon": "volume_off", "color": "#F59E0B"},
    {"id": "preset_media_play", "label": "Play / Pause", "category": "Media", "action": "media_play_pause", "icon": "play_arrow", "color": "#10B981"},
    {"id": "preset_media_next", "label": "Next", "category": "Media", "action": "media_next", "icon": "skip_next", "color": "#8B5CF6"},
    {"id": "preset_media_prev", "label": "Previous", "category": "Media", "action": "media_prev", "icon": "skip_previous", "color": "#8B5CF6"},
    {"id": "preset_terminal", "label": "Terminal", "category": "Apps", "action": "launch_app", "target": "wt.exe", "icon": "terminal", "color": "#64748B"},
    {"id": "preset_files", "label": "Files", "category": "Apps", "action": "launch_app", "target": "explorer.exe", "icon": "folder", "color": "#06B6D4"},
    {"id": "preset_notepad", "label": "Notepad", "category": "Apps", "action": "launch_app", "target": "notepad.exe", "icon": "edit_note", "color": "#6366F1"},
    {"id": "preset_calc", "label": "Calculator", "category": "Apps", "action": "launch_app", "target": "calc.exe", "icon": "calculate", "color": "#EC4899"},
    {"id": "preset_taskmgr", "label": "Task Mgr", "category": "Apps", "action": "launch_app", "target": "taskmgr.exe", "icon": "speed", "color": "#EF4444"},
    {"id": "preset_vscode", "label": "VS Code", "category": "Apps", "action": "launch_app", "target": "code", "icon": "code", "color": "#38BDF8"},
    {"id": "preset_google", "label": "Google", "category": "Web", "action": "open_url", "target": "https://www.google.com", "icon": "public", "color": "#14B8A6"},
    {"id": "preset_youtube", "label": "YouTube", "category": "Web", "action": "open_url", "target": "https://www.youtube.com", "icon": "play_arrow", "color": "#EF4444"},
    {"id": "preset_chatgpt", "label": "ChatGPT", "category": "Web", "action": "open_url", "target": "https://chatgpt.com", "icon": "public", "color": "#10B981"},
    {"id": "preset_gemini", "label": "Gemini", "category": "Web", "action": "open_url", "target": "https://gemini.google.com", "icon": "public", "color": "#3B82F6"},
    {"id": "preset_github", "label": "GitHub", "category": "Web", "action": "open_url", "target": "https://github.com", "icon": "code", "color": "#8B5CF6"},
    {"id": "preset_spotify_web", "label": "Spotify Web", "category": "Web", "action": "open_url", "target": "https://open.spotify.com", "icon": "music_note", "color": "#10B981"},
    {"id": "preset_lock", "label": "Lock PC", "category": "System", "action": "lock_screen", "icon": "lock", "color": "#F97316"},
    {"id": "preset_desktop", "label": "Desktop", "category": "System", "action": "show_desktop", "icon": "apps", "color": "#06B6D4"},
    {"id": "preset_shot", "label": "Screenshot", "category": "System", "action": "screenshot", "icon": "screenshot", "color": "#EC4899"},
)


class WindowsSystemControls:
    """Provides per-app audio mixer, DDC/CI monitor brightness, context, and catalog."""

    def list_audio_sessions(self) -> list[AudioSessionInfo]:
        if sys.platform != "win32":
            return []
        import comtypes
        from pycaw.pycaw import AudioUtilities

        comtypes.CoInitialize()
        sessions_out: list[AudioSessionInfo] = []
        seen_names: set[str] = set()
        try:
            sessions = AudioUtilities.GetAllSessions()
            for session in sessions:
                proc = getattr(session, "Process", None)
                if proc is None:
                    continue
                try:
                    raw_name = proc.name()
                except Exception:
                    continue
                if not raw_name:
                    continue
                display = raw_name[:-4] if raw_name.lower().endswith(".exe") else raw_name
                key = raw_name.lower()
                if key in seen_names:
                    continue
                seen_names.add(key)

                vol_iface = getattr(session, "SimpleAudioVolume", None)
                if vol_iface is None:
                    continue
                try:
                    level = max(0, min(100, round(float(vol_iface.GetMasterVolume()) * 100)))
                    muted = bool(vol_iface.GetMute())
                    sessions_out.append(
                        AudioSessionInfo(
                            id=raw_name,
                            name=display,
                            volume=level,
                            muted=muted,
                        )
                    )
                except Exception:
                    continue
        except Exception:
            return []
        finally:
            comtypes.CoUninitialize()
        return sorted(sessions_out, key=lambda s: s.name.lower())

    def set_app_volume(self, app_name: str, level: int) -> bool:
        if sys.platform != "win32" or not app_name:
            return False
        import comtypes
        from pycaw.pycaw import AudioUtilities

        target_lower = app_name.lower()
        clamped = max(0, min(100, int(level)))
        updated = False

        comtypes.CoInitialize()
        try:
            for session in AudioUtilities.GetAllSessions():
                proc = getattr(session, "Process", None)
                if proc is None:
                    continue
                try:
                    proc_name = proc.name().lower()
                except Exception:
                    continue
                if proc_name == target_lower or proc_name == f"{target_lower}.exe":
                    vol_iface = getattr(session, "SimpleAudioVolume", None)
                    if vol_iface is not None:
                        vol_iface.SetMasterVolume(clamped / 100.0, None)
                        if clamped > 0 and bool(vol_iface.GetMute()):
                            vol_iface.SetMute(0, None)
                        updated = True
        except Exception:
            return False
        finally:
            comtypes.CoUninitialize()
        return updated

    def list_monitors(self) -> list[MonitorInfo]:
        if sys.platform != "win32":
            return []
        try:
            import screen_brightness_control as sbc

            names = sbc.list_monitors()
            monitors: list[MonitorInfo] = []
            for idx, name in enumerate(names):
                try:
                    vals = sbc.get_brightness(display=idx)
                    val = int(vals[0]) if isinstance(vals, list) and vals else int(vals)
                except Exception:
                    val = 50
                monitors.append(
                    MonitorInfo(
                        id=idx,
                        name=str(name),
                        brightness=max(0, min(100, val)),
                    )
                )
            return monitors
        except Exception:
            return []

    def set_monitor_brightness(self, monitor_index: int, level: int) -> bool:
        if sys.platform != "win32":
            return False
        clamped = max(0, min(100, int(level)))
        try:
            import screen_brightness_control as sbc

            sbc.set_brightness(clamped, display=int(monitor_index))
            return True
        except Exception:
            return False

    def get_pc_context(self) -> PcContextState:
        if sys.platform != "win32":
            return PcContextState(active_app="", mode="normal")
        try:
            import psutil

            hwnd = ctypes.windll.user32.GetForegroundWindow()
            if not hwnd:
                return PcContextState(active_app="", mode="normal")
            pid = ctypes.c_ulong()
            ctypes.windll.user32.GetWindowThreadProcessId(hwnd, ctypes.byref(pid))
            if not pid.value:
                return PcContextState(active_app="", mode="normal")
            name = psutil.Process(pid.value).name()
            lower = name.lower()
            mode = "normal"
            if lower in FOCUS_APPS:
                mode = "focus"
            elif lower in MUSIC_APPS:
                mode = "music"
            return PcContextState(active_app=name, mode=mode)
        except Exception:
            return PcContextState(active_app="", mode="normal")

    def get_action_catalog(self) -> list[dict]:
        return [item.to_dict() for item in ACTION_CATALOG]

    def get_preset_catalog(self) -> list[dict]:
        return [dict(item) for item in PRESET_CATALOG]
