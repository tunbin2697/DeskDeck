from __future__ import annotations

import asyncio
import hmac
import json
import sys
import time
import uuid
from collections import deque
from pathlib import Path
from typing import Any, Callable, Coroutine

from aiohttp import WSMsgType, web

from host.adapters.theme_catalog import LAYOUT_PRESETS, THEME_CATALOG

_LOOPBACK_HOSTS = frozenset({"127.0.0.1", "::1", "localhost"})
_ALLOWED_UI_ASSETS: dict[str, tuple[str, str]] = {
    "studio.css": ("studio.css", "text/css; charset=utf-8"),
    "studio.js": ("studio.js", "application/javascript; charset=utf-8"),
    "deck_editor.js": ("deck_editor.js", "application/javascript; charset=utf-8"),
    "deck_display.css": ("deck_display.css", "text/css; charset=utf-8"),
    "deck_display.js": ("deck_display.js", "application/javascript; charset=utf-8"),
}
_BROWSER_EXES = frozenset({"chrome.exe", "msedge.exe", "brave.exe", "firefox.exe", "opera.exe"})


def is_loopback_request(request: web.Request) -> bool:
    remote = (request.remote or "").strip()
    return remote in _LOOPBACK_HOSTS


class EventLogBuffer:
    """Thread-safe bounded ring buffer + optional file logger for Host Backend logs."""

    def __init__(self, maxlen: int = 160, log_file: Path | None = None) -> None:
        self._items: deque[dict] = deque(maxlen=maxlen)
        self._log_file = log_file

    def set_log_file(self, log_file: Path) -> None:
        self._log_file = log_file

    def add(self, category: str, message: str, *, level: str = "info", detail: str = "") -> None:
        ts = time.strftime("%H:%M:%S")
        self._items.appendleft(
            {
                "ts": ts,
                "level": level,
                "category": category,
                "message": message,
                "detail": detail,
            }
        )
        if self._log_file is not None:
            try:
                self._log_file.parent.mkdir(parents=True, exist_ok=True)
                with self._log_file.open("a", encoding="utf-8") as fh:
                    fh.write(f"[{ts}] [{level.upper()}] [{category}] {message}\n")
            except OSError:
                pass

    def list_items(self) -> list[dict]:
        return list(self._items)


class ExtensionBridge:
    """Loopback WebSocket bridge to DeskDeck Chrome/Edge Tab Bridge extension."""

    def __init__(self, logs: EventLogBuffer) -> None:
        self._logs = logs
        self._clients: set[web.WebSocketResponse] = set()
        self._pending: dict[str, asyncio.Future[dict]] = {}

    @property
    def is_connected(self) -> bool:
        return any(not ws.closed for ws in self._clients)

    @property
    def connected_count(self) -> int:
        return sum(1 for ws in self._clients if not ws.closed)

    def register(self, ws: web.WebSocketResponse) -> None:
        self._clients.add(ws)
        self._logs.add("extension", "Browser Extension connected", level="success")

    def unregister(self, ws: web.WebSocketResponse) -> None:
        self._clients.discard(ws)
        self._logs.add("extension", "Browser Extension disconnected", level="warn")

    def handle_incoming(self, data: dict) -> None:
        if data.get("type") == "focus_result":
            req_id = str(data.get("requestId", ""))
            fut = self._pending.pop(req_id, None)
            if fut is not None and not fut.done():
                fut.set_result(data)

    async def focus_or_open(self, url: str, timeout_sec: float = 1.5) -> dict | None:
        active = [ws for ws in self._clients if not ws.closed]
        if not active:
            return None
        ws = active[0]
        req_id = uuid.uuid4().hex[:10]
        loop = asyncio.get_running_loop()
        fut: asyncio.Future[dict] = loop.create_future()
        self._pending[req_id] = fut
        try:
            await ws.send_json({"type": "focus_or_open", "requestId": req_id, "url": url})
            result = await asyncio.wait_for(fut, timeout=timeout_sec)
            if result.get("ok"):
                self._logs.add(
                    "extension",
                    f"Tab {result.get('action', 'focused')}: {url}",
                    level="success",
                )
            return result
        except Exception as exc:
            self._pending.pop(req_id, None)
            self._logs.add("extension", f"Extension bridge timeout/error: {exc}", level="warn")
            return None

    async def close_all(self) -> None:
        for ws in list(self._clients):
            await ws.close()
        self._clients.clear()


class StudioController:
    """Localhost-only HTTP/WS handlers for DeskDeck Studio UI & Extension Bridge."""

    def __init__(
        self,
        *,
        deck_service: Any,
        auth_service: Any,
        host_name: str,
        logs: EventLogBuffer,
        extension_bridge: ExtensionBridge,
        get_client_count: Callable[[], int],
        broadcast_json: Callable[[dict], Coroutine[Any, Any, None]],
    ) -> None:
        self._deck_service = deck_service
        self._auth = auth_service
        self._host_name = host_name
        self._logs = logs
        self._ext = extension_bridge
        self._get_client_count = get_client_count
        self._broadcast_json = broadcast_json
        if getattr(sys, "frozen", False) and hasattr(sys, "_MEIPASS"):
            self._ui_dir = Path(getattr(sys, "_MEIPASS")) / "host" / "ui"
        else:
            self._ui_dir = Path(__file__).resolve().parent.parent / "ui"

    def register_routes(self, app: web.Application) -> None:
        app.router.add_get("/studio", self.handle_studio_index)
        app.router.add_get("/deck-display", self.handle_deck_display)
        app.router.add_get("/studio/{asset}", self.handle_studio_asset)
        app.router.add_get("/api/v1/studio/state", self.handle_studio_state)
        app.router.add_get("/api/v1/studio/wallpaper", self.handle_studio_wallpaper)
        app.router.add_get("/api/v1/studio/icons/{name}", self.handle_studio_icon)
        app.router.add_put("/api/v1/studio/wallpaper/source", self.handle_wallpaper_source)
        app.router.add_put("/api/v1/studio/deck/buttons", self.handle_studio_put_buttons)
        app.router.add_post("/api/v1/studio/sync", self.handle_studio_sync)
        app.router.add_post("/api/v1/studio/ai/refresh", self.handle_ai_refresh)
        app.router.add_post("/api/v1/studio/ai/override", self.handle_ai_override)
        app.router.add_post("/api/v1/studio/auth/rotate-pin", self.handle_rotate_pin)
        app.router.add_delete("/api/v1/studio/devices/{device_id}", self.handle_revoke_device)
        app.router.add_post("/api/v1/studio/settings/gemini-key", self.handle_save_gemini_key)
        app.router.add_put("/api/v1/studio/settings/app", self.handle_save_app_settings)
        app.router.add_get("/ws/extension", self.handle_extension_ws)

    def _deny_non_loopback(self, request: web.Request) -> web.Response | None:
        if not is_loopback_request(request):
            return web.json_response(
                {"error": {"code": "FORBIDDEN", "message": "Localhost access only"}},
                status=403,
            )
        return None

    async def handle_studio_index(self, request: web.Request) -> web.Response:
        denied = self._deny_non_loopback(request)
        if denied:
            return denied
        html_path = self._ui_dir / "index.html"
        if not html_path.exists():
            return web.Response(status=404, text="Studio UI not found")
        return web.Response(
            text=html_path.read_text(encoding="utf-8"),
            content_type="text/html",
            charset="utf-8",
            headers={"Cache-Control": "no-store"},
        )

    async def handle_deck_display(self, request: web.Request) -> web.Response:
        denied = self._deny_non_loopback(request)
        if denied:
            return denied
        html_path = self._ui_dir / "deck_display.html"
        if not html_path.exists():
            return web.Response(status=404, text="Mini Deck Display not found")
        return web.Response(
            text=html_path.read_text(encoding="utf-8"),
            content_type="text/html",
            charset="utf-8",
            headers={"Cache-Control": "no-store"},
        )

    async def handle_studio_asset(self, request: web.Request) -> web.Response:
        denied = self._deny_non_loopback(request)
        if denied:
            return denied
        asset = request.match_info.get("asset", "")
        entry = _ALLOWED_UI_ASSETS.get(asset)
        if entry is None:
            return web.Response(status=404, text="Not found")
        filename, content_type = entry
        file_path = self._ui_dir / filename
        if not file_path.exists():
            return web.Response(status=404, text="Not found")
        return web.Response(
            text=file_path.read_text(encoding="utf-8"),
            headers={"Content-Type": content_type, "Cache-Control": "no-store"},
        )

    async def handle_studio_state(self, request: web.Request) -> web.Response:
        denied = self._deny_non_loopback(request)
        if denied:
            return denied
        deck = await asyncio.to_thread(self._deck_service.get_deck_state)
        catalog = await asyncio.to_thread(self._deck_service.get_catalog)
        ai_debug = self._deck_service.get_ai_debug_info()
        wp_config = self._deck_service.get_wallpaper_config()
        pin_info = self._auth.get_pin_info()
        app_settings = load_app_settings(self._runtime_root())
        return web.json_response(
            {
                "hostName": self._host_name,
                "pin": pin_info["pin"],
                "pinInfo": pin_info,
                "appSettings": app_settings,
                "trustedDevices": self._auth.list_trusted_devices(),
                "token": self._auth.extension_token,
                "clientsCount": self._get_client_count(),
                "extensionConnected": self._ext.is_connected,
                "extensionCount": self._ext.connected_count,
                "aiDebug": ai_debug,
                "wallpaperConfig": wp_config,
                "themes": list(THEME_CATALOG.values()),
                "layoutPresets": list(LAYOUT_PRESETS),
                "deck": deck,
                "catalog": catalog,
                "logs": self._logs.list_items(),
            },
            headers={"Cache-Control": "no-store"},
        )

    async def handle_studio_wallpaper(self, request: web.Request) -> web.Response:
        denied = self._deny_non_loopback(request)
        if denied:
            return denied
        result = await self._deck_service.get_active_wallpaper()
        if result is None:
            return web.Response(status=404, text="No wallpaper")
        webp_bytes, etag, _ = result
        return web.Response(
            body=webp_bytes,
            content_type="image/webp",
            headers={"ETag": etag, "Cache-Control": "no-store"},
        )

    async def handle_studio_icon(self, request: web.Request) -> web.Response:
        denied = self._deny_non_loopback(request)
        if denied:
            return denied
        name = request.match_info.get("name", "")
        icon_bytes = await asyncio.to_thread(self._deck_service.get_icon_bytes, name)
        if icon_bytes is None:
            return web.Response(status=404, text="Icon not found")
        return web.Response(
            body=icon_bytes,
            content_type="image/webp",
            headers={"Cache-Control": "private, max-age=86400"},
        )

    async def handle_wallpaper_source(self, request: web.Request) -> web.Response:
        denied = self._deny_non_loopback(request)
        if denied:
            return denied
        try:
            body = await request.json()
        except Exception:
            return web.json_response(
                {"error": {"code": "INVALID_JSON", "message": "Expected JSON"}},
                status=400,
            )
        try:
            wp_cfg, spec = await self._deck_service.set_wallpaper_source(
                body, refresh_ai=True
            )
        except ValueError as exc:
            return web.json_response(
                {"error": {"code": "VALIDATION_ERROR", "message": str(exc)}},
                status=422,
            )
        self._logs.add(
            "wallpaper",
            f"Wallpaper source -> {wp_cfg['source']} ({spec.get('wallpaperSource')})",
            level="success",
        )
        await self._broadcast_json({"type": "idle_theme", "spec": spec})
        return web.json_response(
            {
                "wallpaperConfig": wp_cfg,
                "spec": spec,
                "aiDebug": self._deck_service.get_ai_debug_info(),
            }
        )

    async def handle_studio_put_buttons(self, request: web.Request) -> web.Response:
        denied = self._deny_non_loopback(request)
        if denied:
            return denied
        try:
            body = await request.json()
        except Exception:
            return web.json_response(
                {"error": {"code": "INVALID_JSON", "message": "Expected JSON"}},
                status=400,
            )
        raw_buttons = body.get("buttons") if isinstance(body, dict) else None
        if not isinstance(raw_buttons, list):
            return web.json_response(
                {"error": {"code": "VALIDATION_ERROR", "message": "Field 'buttons' must be a list"}},
                status=422,
            )
        try:
            deck = await asyncio.to_thread(self._deck_service.update_buttons, raw_buttons)
        except ValueError as exc:
            return web.json_response(
                {"error": {"code": "VALIDATION_ERROR", "message": str(exc)}},
                status=422,
            )
        self._logs.add(
            "deck",
            f"Studio saved {len(deck.get('buttons', []))} buttons -> pushed to Mobile",
            level="success",
        )
        await self._broadcast_json({"type": "deck_state", "deck": deck})
        await self._deck_service.publish_deck_updated(deck, origin="studio")
        return web.json_response({"deck": deck}, headers={"Cache-Control": "no-store"})

    async def handle_studio_sync(self, request: web.Request) -> web.Response:
        denied = self._deny_non_loopback(request)
        if denied:
            return denied
        deck = await asyncio.to_thread(self._deck_service.get_deck_state)
        spec = await self._deck_service.get_idle_theme(refresh=True)
        await self._broadcast_json({"type": "deck_state", "deck": deck})
        await self._broadcast_json({"type": "idle_theme", "spec": spec})
        self._logs.add(
            "sync",
            f"Full sync pushed to {self._get_client_count()} mobile client(s) ({spec.get('wallpaperSource')})",
            level="success",
        )
        return web.json_response(
            {
                "ok": True,
                "clientsNotified": self._get_client_count(),
                "spec": spec,
                "deck": deck,
                "aiDebug": self._deck_service.get_ai_debug_info(),
            }
        )

    async def handle_ai_refresh(self, request: web.Request) -> web.Response:
        denied = self._deny_non_loopback(request)
        if denied:
            return denied
        spec = await self._deck_service.get_idle_theme(refresh=True)
        debug = self._deck_service.get_ai_debug_info()
        self._logs.add(
            "ai",
            f"AI Theme refreshed -> {spec.get('themeName')} ({debug.get('selectedModel')}, {debug.get('latencyMs')}ms)",
            level="success" if spec.get("source") == "gemini" else "warn",
        )
        await self._broadcast_json({"type": "idle_theme", "spec": spec})
        return web.json_response({"spec": spec, "aiDebug": debug})

    async def handle_ai_override(self, request: web.Request) -> web.Response:
        denied = self._deny_non_loopback(request)
        if denied:
            return denied
        try:
            body = await request.json()
        except Exception:
            return web.json_response(
                {"error": {"code": "INVALID_JSON", "message": "Expected JSON"}},
                status=400,
            )
        if not isinstance(body, dict):
            return web.json_response(
                {"error": {"code": "VALIDATION_ERROR", "message": "JSON object required"}},
                status=422,
            )
        spec = self._deck_service.apply_manual_theme_override(body)
        self._logs.add(
            "ai",
            f"Studio manual override -> {spec.get('themeName')} / {spec.get('layoutPreset')}",
            level="info",
        )
        await self._broadcast_json({"type": "idle_theme", "spec": spec})
        return web.json_response(
            {"spec": spec, "aiDebug": self._deck_service.get_ai_debug_info()}
        )

    async def handle_rotate_pin(self, request: web.Request) -> web.Response:
        denied = self._deny_non_loopback(request)
        if denied:
            return denied
        self._auth.rotate_pin()
        info = self._auth.get_pin_info()
        self._logs.add("auth", "Pairing PIN rotated manually from Studio", level="info")
        return web.json_response({"pinInfo": info})

    async def handle_revoke_device(self, request: web.Request) -> web.Response:
        denied = self._deny_non_loopback(request)
        if denied:
            return denied
        dev_id = request.match_info.get("device_id", "")
        ok = self._auth.revoke_device(dev_id)
        if not ok:
            return web.json_response(
                {"error": {"code": "NOT_FOUND", "message": "Device not found"}},
                status=404,
            )
        self._logs.add("auth", f"Revoked trusted device {dev_id}", level="warn")
        return web.json_response({"ok": True, "trustedDevices": self._auth.list_trusted_devices()})

    def _runtime_root(self) -> Path:
        if getattr(sys, "frozen", False):
            return Path(sys.executable).resolve().parent
        return Path(__file__).resolve().parent.parent.parent

    async def handle_save_gemini_key(self, request: web.Request) -> web.Response:
        denied = self._deny_non_loopback(request)
        if denied:
            return denied
        try:
            body = await request.json()
        except Exception:
            return web.json_response({"error": {"code": "INVALID_JSON"}}, status=400)
        api_key = str(body.get("apiKey", "")).strip() if isinstance(body, dict) else ""
        director = getattr(self._deck_service, "_theme_director", None)
        if director is None or not hasattr(director, "save_api_key"):
            return web.json_response({"error": {"code": "UNAVAILABLE"}}, status=500)
        has_key = director.save_api_key(api_key)
        self._logs.add(
            "ai",
            "Gemini API key updated from Studio" if has_key else "Gemini API key cleared",
            level="success" if has_key else "warn",
        )
        spec = await self._deck_service.get_idle_theme(refresh=True)
        await self._broadcast_json({"type": "idle_theme", "spec": spec})
        return web.json_response(
            {"hasApiKey": has_key, "spec": spec, "aiDebug": self._deck_service.get_ai_debug_info()}
        )

    async def handle_save_app_settings(self, request: web.Request) -> web.Response:
        denied = self._deny_non_loopback(request)
        if denied:
            return denied
        try:
            body = await request.json()
        except Exception:
            return web.json_response({"error": {"code": "INVALID_JSON"}}, status=400)
        if not isinstance(body, dict):
            return web.json_response({"error": {"code": "VALIDATION_ERROR"}}, status=422)
        saved = save_app_settings(self._runtime_root(), body)
        self._logs.add(
            "host",
            f"App settings updated -> mode={saved['startupMode']}, autostart={saved['launchAtLogin']}",
            level="info",
        )
        return web.json_response({"appSettings": saved})

    async def handle_extension_ws(self, request: web.Request) -> web.WebSocketResponse:
        if not is_loopback_request(request):
            raise web.HTTPForbidden(text="Loopback only")
        ws = web.WebSocketResponse(max_msg_size=16384, heartbeat=25.0)
        await ws.prepare(request)

        ext_tok = self._auth.extension_token
        auth = request.headers.get("Authorization", "")
        authed = auth.startswith("Bearer ") and hmac.compare_digest(
            auth[7:].strip(), ext_tok
        )
        if not authed:
            try:
                msg = await asyncio.wait_for(ws.receive(), timeout=5.0)
                if msg.type == WSMsgType.TEXT:
                    payload = json.loads(msg.data)
                    tok = payload.get("token") if isinstance(payload, dict) else ""
                    authed = (
                        isinstance(payload, dict)
                        and payload.get("type") == "auth"
                        and isinstance(tok, str)
                        and hmac.compare_digest(tok, ext_tok)
                    )
            except Exception:
                authed = False

        if not authed:
            await ws.send_json({"type": "error", "code": "UNAUTHORIZED"})
            await ws.close(code=4001, message=b"Unauthorized")
            return ws

        self._ext.register(ws)
        await ws.send_json({"type": "welcome", "hostName": self._host_name})
        try:
            async for msg in ws:
                if msg.type == WSMsgType.TEXT:
                    try:
                        data = json.loads(msg.data)
                        if isinstance(data, dict):
                            if data.get("type") == "ping":
                                await ws.send_json({"type": "pong"})
                            else:
                                self._ext.handle_incoming(data)
                    except json.JSONDecodeError:
                        continue
                elif msg.type == WSMsgType.ERROR:
                    break
        finally:
            self._ext.unregister(ws)
        return ws


def load_app_settings(runtime_root: Path) -> dict[str, Any]:
    path = runtime_root / "config" / "app_settings.json"
    defaults: dict[str, Any] = {
        "startupMode": "studio",
        "launchMiniDeckOnStart": False,
        "launchAtLogin": False,
    }
    if not path.exists():
        return defaults
    try:
        raw = json.loads(path.read_text(encoding="utf-8"))
        mode = str(raw.get("startupMode", "studio"))
        if mode not in ("tray_only", "studio"):
            mode = "tray_only" if mode == "mini_deck" else "studio"
        return {
            "startupMode": mode,
            "launchMiniDeckOnStart": bool(raw.get("launchMiniDeckOnStart", False)),
            "launchAtLogin": bool(raw.get("launchAtLogin", False)),
        }
    except Exception:
        return defaults


def save_app_settings(runtime_root: Path, patch: dict[str, Any]) -> dict[str, Any]:
    cur = load_app_settings(runtime_root)
    mode = str(patch.get("startupMode", cur["startupMode"]))
    if mode not in ("tray_only", "studio"):
        mode = cur["startupMode"]
    launch_mini = bool(patch.get("launchMiniDeckOnStart", cur["launchMiniDeckOnStart"]))
    autostart = bool(patch.get("launchAtLogin", cur["launchAtLogin"]))
    data = {
        "startupMode": mode,
        "launchMiniDeckOnStart": launch_mini,
        "launchAtLogin": autostart,
    }
    path = runtime_root / "config" / "app_settings.json"
    try:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(json.dumps(data, indent=2), encoding="utf-8")
    except OSError:
        pass
    _apply_windows_autostart(autostart)
    return data


def _apply_windows_autostart(enabled: bool) -> None:
    if sys.platform != "win32" or not getattr(sys, "frozen", False):
        return
    try:
        import winreg

        key_path = r"Software\Microsoft\Windows\CurrentVersion\Run"
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, key_path, 0, winreg.KEY_SET_VALUE) as key:
            if enabled:
                winreg.SetValueEx(key, "DeskDeck", 0, winreg.REG_SZ, f'"{sys.executable}"')
            else:
                try:
                    winreg.DeleteValue(key, "DeskDeck")
                except FileNotFoundError:
                    pass
    except OSError:
        pass


def focus_browser_window_win32(executor: Any) -> None:
    if sys.platform != "win32":
        return
    focus_fn = getattr(executor, "_focus_running_window", None)
    if callable(focus_fn):
        try:
            focus_fn(set(_BROWSER_EXES))
        except Exception:
            pass
