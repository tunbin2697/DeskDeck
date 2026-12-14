from __future__ import annotations

import ctypes
import os
import shlex
import shutil
import subprocess
import sys
from contextlib import contextmanager
from typing import Iterator

from host.domain.models import ActionType, DeckButton, VolumeState

VK_LWIN = 0x5B
VK_SHIFT = 0x10
VK_D = 0x44
VK_S = 0x53
VK_VOLUME_MUTE = 0xAD
VK_VOLUME_DOWN = 0xAE
VK_VOLUME_UP = 0xAF
VK_MEDIA_NEXT_TRACK = 0xB0
VK_MEDIA_PREV_TRACK = 0xB1
VK_MEDIA_PLAY_PAUSE = 0xB3
KEYEVENTF_EXTENDEDKEY = 0x0001
KEYEVENTF_KEYUP = 0x0002

CONSOLE_EXES = {"wt.exe", "cmd.exe", "powershell.exe", "pwsh.exe"}

_EXE_PROCESS_ALIASES: dict[str, set[str]] = {
    "wt.exe": {"wt.exe", "windowsterminal.exe"},
    "wt": {"wt.exe", "windowsterminal.exe"},
    "code": {"code.exe"},
    "code.exe": {"code.exe"},
    "calc.exe": {"calculatorapp.exe", "calc.exe"},
    "notepad.exe": {"notepad.exe"},
    "explorer.exe": {"explorer.exe"},
    "taskmgr.exe": {"taskmgr.exe"},
}

SW_RESTORE = 9


def _target_process_names(exe_lower: str) -> set[str]:
    base = exe_lower if exe_lower.endswith(".exe") else f"{exe_lower}.exe"
    return _EXE_PROCESS_ALIASES.get(exe_lower, {exe_lower, base})


def _send_virtual_key(vk_code: int) -> None:
    if sys.platform != "win32":
        return
    user32 = ctypes.windll.user32
    user32.keybd_event(vk_code, 0, KEYEVENTF_EXTENDEDKEY, 0)
    user32.keybd_event(vk_code, 0, KEYEVENTF_EXTENDEDKEY | KEYEVENTF_KEYUP, 0)


def _send_combo(vk_codes: tuple[int, ...]) -> None:
    if sys.platform != "win32":
        return
    user32 = ctypes.windll.user32
    for vk in vk_codes:
        user32.keybd_event(vk, 0, 0, 0)
    for vk in reversed(vk_codes):
        user32.keybd_event(vk, 0, KEYEVENTF_KEYUP, 0)


@contextmanager
def _com_endpoint() -> Iterator[object | None]:
    """Safely initialize COM on current thread and obtain Windows master volume."""
    if sys.platform != "win32":
        yield None
        return

    import comtypes
    from comtypes import CLSCTX_ALL
    from pycaw.pycaw import AudioUtilities, IAudioEndpointVolume

    comtypes.CoInitialize()
    try:
        devices = AudioUtilities.GetSpeakers()
        if devices is None:
            yield None
            return
        endpoint = getattr(devices, "EndpointVolume", None)
        if endpoint is None:
            interface = devices.Activate(IAudioEndpointVolume._iid_, CLSCTX_ALL, None)
            endpoint = interface.QueryInterface(IAudioEndpointVolume)
        yield endpoint
    except Exception:
        yield None
    finally:
        comtypes.CoUninitialize()


class WindowsActionExecutor:
    """Executes allowlisted Windows actions (Core Audio volume, media keys, apps)."""

    def __init__(self) -> None:
        self._fallback_level = 50
        self._fallback_muted = False

    def get_volume_state(self) -> VolumeState:
        with _com_endpoint() as ep:
            if ep is not None:
                scalar = float(ep.GetMasterVolumeLevelScalar())
                muted = bool(ep.GetMute())
                return VolumeState(level=max(0, min(100, round(scalar * 100))), muted=muted)
        return VolumeState(level=self._fallback_level, muted=self._fallback_muted)

    def set_volume(self, level: int) -> VolumeState:
        clamped = max(0, min(100, int(level)))
        with _com_endpoint() as ep:
            if ep is not None:
                ep.SetMasterVolumeLevelScalar(clamped / 100.0, None)
                if clamped > 0 and bool(ep.GetMute()):
                    ep.SetMute(0, None)
                muted = bool(ep.GetMute())
                return VolumeState(level=clamped, muted=muted)

        self._fallback_level = clamped
        if clamped > 0:
            self._fallback_muted = False
        return VolumeState(level=self._fallback_level, muted=self._fallback_muted)

    def adjust_volume(self, delta: int) -> VolumeState:
        with _com_endpoint() as ep:
            if ep is not None:
                current = round(float(ep.GetMasterVolumeLevelScalar()) * 100)
                target = max(0, min(100, current + int(delta)))
                ep.SetMasterVolumeLevelScalar(target / 100.0, None)
                if delta > 0 and bool(ep.GetMute()):
                    ep.SetMute(0, None)
                muted = bool(ep.GetMute())
                return VolumeState(level=target, muted=muted)

        _send_virtual_key(VK_VOLUME_UP if delta >= 0 else VK_VOLUME_DOWN)
        self._fallback_level = max(0, min(100, self._fallback_level + int(delta)))
        return VolumeState(level=self._fallback_level, muted=self._fallback_muted)

    def toggle_mute(self) -> VolumeState:
        with _com_endpoint() as ep:
            if ep is not None:
                new_mute = 0 if bool(ep.GetMute()) else 1
                ep.SetMute(new_mute, None)
                level = round(float(ep.GetMasterVolumeLevelScalar()) * 100)
                return VolumeState(level=level, muted=bool(new_mute))

        _send_virtual_key(VK_VOLUME_MUTE)
        self._fallback_muted = not self._fallback_muted
        return VolumeState(level=self._fallback_level, muted=self._fallback_muted)

    def send_media_key(self, action_name: str) -> str:
        mapping = {
            ActionType.MEDIA_PLAY_PAUSE.value: VK_MEDIA_PLAY_PAUSE,
            ActionType.MEDIA_NEXT.value: VK_MEDIA_NEXT_TRACK,
            ActionType.MEDIA_PREV.value: VK_MEDIA_PREV_TRACK,
        }
        vk = mapping.get(action_name)
        if vk is None:
            return f"Unsupported media key: {action_name}"
        _send_virtual_key(vk)
        return f"Sent {action_name}"

    def open_url(self, target: str) -> str:
        if not target or not target.startswith(("http://", "https://")):
            raise ValueError("URL must start with http:// or https://")
        if sys.platform == "win32":
            os.startfile(target)  # noqa: S606 - validated http/https URL from allowlist
        return f"Opened URL {target}"

    def _focus_running_window(
        self,
        exe_names: set[str],
        *,
        explorer_only_cabinet: bool = False,
    ) -> bool:
        if sys.platform != "win32" or not exe_names:
            return False
        import psutil

        user32 = ctypes.windll.user32
        matched_hwnd: list[int] = []
        enum_proc = ctypes.WINFUNCTYPE(ctypes.c_bool, ctypes.c_void_p, ctypes.c_void_p)

        def callback(hwnd: int, _lparam: int) -> bool:
            if not user32.IsWindowVisible(hwnd):
                return True
            pid = ctypes.c_ulong()
            user32.GetWindowThreadProcessId(hwnd, ctypes.byref(pid))
            if not pid.value:
                return True
            try:
                pname = psutil.Process(pid.value).name().lower()
            except Exception:
                return True
            if pname not in exe_names:
                return True
            if explorer_only_cabinet:
                buf = ctypes.create_unicode_buffer(128)
                user32.GetClassNameW(hwnd, buf, 128)
                if buf.value != "CabinetWClass":
                    return True
            matched_hwnd.append(hwnd)
            return False

        try:
            user32.EnumWindows(enum_proc(callback), 0)
            if not matched_hwnd:
                return False
            hwnd = matched_hwnd[0]
            if user32.IsIconic(hwnd):
                user32.ShowWindow(hwnd, SW_RESTORE)
            user32.SetForegroundWindow(hwnd)
            return True
        except Exception:
            return False

    def launch_app(self, target: str) -> str:
        if not target:
            raise ValueError("Button has no target configured")

        if target.startswith(("http://", "https://")):
            return self.open_url(target)

        args = shlex.split(target, posix=False)
        if not args:
            raise ValueError("Empty command target")

        exe_lower = os.path.basename(args[0]).lower()
        if self._focus_running_window(
            _target_process_names(exe_lower),
            explorer_only_cabinet=(exe_lower == "explorer.exe"),
        ):
            return f"Focused {os.path.basename(args[0])}"

        if exe_lower == "wt.exe":
            resolved_wt = shutil.which("wt.exe")
            if resolved_wt:
                args[0] = resolved_wt
            else:
                args = ["cmd.exe"]
                exe_lower = "cmd.exe"

        if exe_lower in CONSOLE_EXES and sys.platform == "win32":
            # Do NOT pass stdin=DEVNULL or stdout=DEVNULL so interactive consoles stay open
            creation_flags = getattr(subprocess, "CREATE_NEW_CONSOLE", 0x00000010)
            subprocess.Popen(args, shell=False, creationflags=creation_flags)
            return f"Opened {os.path.basename(args[0])}"

        subprocess.Popen(
            args,
            shell=False,
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            close_fds=True,
        )
        return f"Launched {args[0]}"

    def execute_button(self, button: DeckButton) -> tuple[bool, str, VolumeState]:
        try:
            if button.action == ActionType.VOLUME_UP:
                vol = self.adjust_volume(abs(button.step))
                return True, f"Volume {vol.level}%", vol
            if button.action == ActionType.VOLUME_DOWN:
                vol = self.adjust_volume(-abs(button.step))
                return True, f"Volume {vol.level}%", vol
            if button.action == ActionType.VOLUME_SET:
                vol = self.set_volume(button.step)
                return True, f"Volume {vol.level}%", vol
            if button.action == ActionType.VOLUME_MUTE:
                vol = self.toggle_mute()
                return True, ("Muted" if vol.muted else "Unmuted"), vol
            if button.action == ActionType.MIC_MUTE:
                _send_combo((VK_LWIN, 0x12, 0x4B))  # Win+Alt+K
                return True, "Toggled Mic Mute", self.get_volume_state()
            if button.action == ActionType.BRIGHTNESS_SET:
                from host.adapters.system_controls import WindowsSystemControls

                lvl = max(0, min(100, int(button.step)))
                ok = WindowsSystemControls().set_monitor_brightness(button.monitor_index, lvl)
                return ok, f"Brightness {lvl}%", self.get_volume_state()
            if button.action in (
                ActionType.MEDIA_PLAY_PAUSE,
                ActionType.MEDIA_NEXT,
                ActionType.MEDIA_PREV,
            ):
                msg = self.send_media_key(button.action.value)
                return True, msg, self.get_volume_state()
            if button.action == ActionType.OPEN_URL:
                msg = self.open_url(button.target or "")
                return True, msg, self.get_volume_state()
            if button.action == ActionType.LAUNCH_APP:
                msg = self.launch_app(button.target or "")
                return True, msg, self.get_volume_state()
            if button.action == ActionType.LOCK_SCREEN:
                if sys.platform == "win32":
                    ctypes.windll.user32.LockWorkStation()
                return True, "Locked screen", self.get_volume_state()
            if button.action == ActionType.SLEEP_PC:
                if sys.platform == "win32":
                    ctypes.windll.powrprof.SetSuspendState(0, 1, 0)
                return True, "PC Sleep triggered", self.get_volume_state()
            if button.action == ActionType.SHOW_DESKTOP:
                _send_combo((VK_LWIN, VK_D))
                return True, "Toggled Desktop", self.get_volume_state()
            if button.action == ActionType.SCREENSHOT:
                _send_combo((VK_LWIN, VK_SHIFT, VK_S))
                return True, "Opened Screenshot", self.get_volume_state()
            if button.action == ActionType.WINDOW_CLOSE:
                _send_combo((0x12, 0x73))  # Alt+F4
                return True, "Closed active window", self.get_volume_state()
            if button.action == ActionType.WINDOW_SWITCH:
                _send_combo((0x12, 0x09))  # Alt+Tab
                return True, "Switched window", self.get_volume_state()
            if button.action == ActionType.DESKTOP_PREV:
                _send_combo((0x11, VK_LWIN, 0x25))  # Ctrl+Win+Left
                return True, "Previous virtual desktop", self.get_volume_state()
            if button.action == ActionType.DESKTOP_NEXT:
                _send_combo((0x11, VK_LWIN, 0x27))  # Ctrl+Win+Right
                return True, "Next virtual desktop", self.get_volume_state()
            if button.action == ActionType.HOTKEY:
                combo = _parse_safe_hotkey(button.target or "")
                _send_combo(combo)
                return True, f"Sent hotkey {button.target}", self.get_volume_state()
            return False, f"Unsupported action: {button.action}", self.get_volume_state()
        except Exception as exc:
            return False, f"Action failed: {exc}", self.get_volume_state()


_HOTKEY_VK_MAP: dict[str, int] = {
    "ctrl": 0x11, "control": 0x11, "alt": 0x12, "shift": 0x10,
    "win": 0x5B, "meta": 0x5B, "tab": 0x09, "enter": 0x0D, "esc": 0x1B,
    "space": 0x20, "left": 0x25, "up": 0x26, "right": 0x27, "down": 0x28,
    "del": 0x2E, "delete": 0x2E, "home": 0x24, "end": 0x23,
    **{chr(c): c for c in range(ord("a"), ord("z") + 1)},
    **{str(d): ord(str(d)) for d in range(10)},
    **{f"f{n}": 0x6F + n for n in range(1, 13)},
}


def _parse_safe_hotkey(raw: str) -> tuple[int, ...]:
    parts = [p.strip().lower() for p in raw.split("+") if p.strip()]
    if not parts or len(parts) > 4:
        raise ValueError("Hotkey must have 1-4 keys (e.g. Ctrl+Shift+M)")
    vks: list[int] = []
    for p in parts:
        vk = _HOTKEY_VK_MAP.get(p)
        if vk is None:
            raise ValueError(f"Unsupported key in hotkey: {p!r}")
        vks.append(vk)
    return tuple(vks)
