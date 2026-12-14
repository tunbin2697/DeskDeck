from __future__ import annotations

import asyncio
import hmac
import json
import time
from collections import defaultdict
from typing import Any

from aiohttp import WSMsgType, web

from host.adapters.studio_bridge import (
    EventLogBuffer,
    ExtensionBridge,
    StudioController,
    focus_browser_window_win32,
)
from host.domain.models import ActionResult, PcContextState, VolumeState
from host.features.auth.handler import AuthService
from host.features.auth.schema import parse_pair_request
from host.use_cases.deck_service import DeckService

RATE_LIMIT_WINDOW_SEC = 900.0
RATE_LIMIT_MAX_FAILS = 10
WS_MAX_MSG_BYTES = 16384
WS_AUTH_TIMEOUT_SEC = 5.0


def _error_response(status: int, code: str, message: str) -> web.Response:
    return web.json_response(
        {"error": {"code": code, "message": message}},
        status=status,
    )


@web.middleware
async def _security_headers_middleware(
    request: web.Request, handler: web.Handler
) -> web.StreamResponse:
    resp = await handler(request)
    resp.headers["X-Content-Type-Options"] = "nosniff"
    return resp


class DeskDeckServer:
    """HTTP + WebSocket server for DeskDeck host."""

    def __init__(
        self,
        deck_service: DeckService,
        pin: str,
        token: str,
        host_name: str,
        poll_interval_sec: float = 1.5,
        auth_service: AuthService | None = None,
    ) -> None:
        self._deck_service = deck_service
        self._pin = pin
        self._token = token
        self._auth = auth_service or AuthService(
            legacy_token=token,
            initial_pin=pin,
            rotate_pin_on_pair=False,
        )
        self._host_name = host_name
        self._poll_interval_sec = poll_interval_sec
        self._clients: set[web.WebSocketResponse] = set()
        self._failed_pair_attempts: dict[str, list[float]] = defaultdict(list)
        self._last_volume: VolumeState | None = None
        self._last_context: PcContextState | None = None
        self._poller_task: asyncio.Task[None] | None = None
        self._logs = EventLogBuffer()
        self._ext_bridge = ExtensionBridge(self._logs)
        self._studio = StudioController(
            deck_service=deck_service,
            auth_service=self._auth,
            host_name=host_name,
            logs=self._logs,
            extension_bridge=self._ext_bridge,
            get_client_count=lambda: len(self._clients),
            broadcast_json=self._broadcast_json,
        )
        self._logs.add("host", f"DeskDeck Host initialized ({host_name})", level="info")

    def build_app(self) -> web.Application:
        app = web.Application(middlewares=[_security_headers_middleware])
        app.router.add_get("/api/v1/health", self.handle_health)
        app.router.add_post("/api/v1/pair", self.handle_pair)
        app.router.add_get("/api/v1/deck", self.handle_get_deck)
        app.router.add_put("/api/v1/deck/buttons", self.handle_put_buttons)
        app.router.add_get("/api/v1/catalog", self.handle_get_catalog)
        app.router.add_get("/api/v1/icons/{name}", self.handle_get_icon)
        app.router.add_get("/api/v1/mixer", self.handle_get_mixer)
        app.router.add_get("/api/v1/wallpaper", self.handle_get_wallpaper)
        app.router.add_put("/api/v1/wallpaper/source", self.handle_put_wallpaper_source)
        app.router.add_get("/api/v1/idle-theme", self.handle_get_idle_theme)
        app.router.add_get("/ws", self.handle_ws)
        self._studio.register_routes(app)
        app.on_startup.append(self._on_startup)
        app.on_cleanup.append(self._on_cleanup)
        return app

    async def _on_startup(self, app: web.Application) -> None:
        self._poller_task = asyncio.create_task(self._state_poller_loop())

    async def _on_cleanup(self, app: web.Application) -> None:
        if self._poller_task is not None:
            self._poller_task.cancel()
            try:
                await self._poller_task
            except asyncio.CancelledError:
                pass
        for ws in list(self._clients):
            await ws.close()
        self._clients.clear()
        await self._ext_bridge.close_all()

    def _is_authorized_header(self, request: web.Request) -> bool:
        auth = request.headers.get("Authorization", "")
        if not auth.startswith("Bearer "):
            return False
        candidate = auth[7:].strip()
        return self._auth.verify_bearer_token(candidate, request.remote or "")

    def _is_rate_limited(self, client_ip: str) -> bool:
        now = time.monotonic()
        recent = [
            ts for ts in self._failed_pair_attempts[client_ip]
            if now - ts < RATE_LIMIT_WINDOW_SEC
        ]
        self._failed_pair_attempts[client_ip] = recent
        return len(recent) >= RATE_LIMIT_MAX_FAILS

    async def handle_health(self, request: web.Request) -> web.Response:
        return web.json_response(
            {"status": "ok", "hostName": self._host_name, "version": "2.0"}
        )

    async def handle_pair(self, request: web.Request) -> web.Response:
        client_ip = request.remote or "unknown"
        if self._is_rate_limited(client_ip):
            return _error_response(
                429,
                "RATE_LIMITED",
                "Too many failed pairing attempts. Please wait and try again.",
            )

        try:
            body = await request.json()
        except Exception:
            return _error_response(400, "INVALID_JSON", "Expected JSON body")

        try:
            pair_req = parse_pair_request(body)
        except ValueError as exc:
            return _error_response(422, "VALIDATION_ERROR", str(exc))

        issued = self._auth.verify_pin_and_issue_device(
            pair_req.pin,
            pair_req.device_name,
            client_ip=client_ip,
            client_id=pair_req.client_id,
        )
        if issued is None:
            self._failed_pair_attempts[client_ip].append(time.monotonic())
            self._logs.add("auth", f"Failed PIN attempt from {client_ip}", level="warn")
            return _error_response(401, "INVALID_PIN", "Incorrect pairing PIN")

        raw_token, device = issued
        self._failed_pair_attempts.pop(client_ip, None)
        self._logs.add(
            "auth",
            f"Trusted device paired: {device.name} ({client_ip})",
            level="success",
        )
        return web.json_response(
            {
                "token": raw_token,
                "deviceId": device.device_id,
                "hostName": self._host_name,
            }
        )

    async def handle_get_deck(self, request: web.Request) -> web.Response:
        if not self._is_authorized_header(request):
            return _error_response(401, "UNAUTHORIZED", "Missing or invalid token")

        state = await asyncio.to_thread(self._deck_service.get_deck_state)
        return web.json_response(state, headers={"Cache-Control": "no-store"})

    async def handle_put_buttons(self, request: web.Request) -> web.Response:
        if not self._is_authorized_header(request):
            return _error_response(401, "UNAUTHORIZED", "Missing or invalid token")

        try:
            body = await request.json()
        except Exception:
            return _error_response(400, "INVALID_JSON", "Expected JSON body")

        raw_buttons = body.get("buttons") if isinstance(body, dict) else None
        if not isinstance(raw_buttons, list):
            return _error_response(422, "VALIDATION_ERROR", "Field 'buttons' must be a list")

        try:
            deck = await asyncio.to_thread(self._deck_service.update_buttons, raw_buttons)
        except ValueError as exc:
            return _error_response(422, "VALIDATION_ERROR", str(exc))

        await self._broadcast_json({"type": "deck_state", "deck": deck})
        return web.json_response(deck, headers={"Cache-Control": "no-store"})

    async def handle_get_catalog(self, request: web.Request) -> web.Response:
        if not self._is_authorized_header(request):
            return _error_response(401, "UNAUTHORIZED", "Missing or invalid token")
        catalog = await asyncio.to_thread(self._deck_service.get_catalog)
        return web.json_response(catalog, headers={"Cache-Control": "no-store"})

    async def handle_get_icon(self, request: web.Request) -> web.Response:
        if not self._is_authorized_header(request):
            return _error_response(401, "UNAUTHORIZED", "Missing or invalid token")
        name = request.match_info["name"]
        icon_bytes = await asyncio.to_thread(self._deck_service.get_icon_bytes, name)
        if icon_bytes is None:
            return _error_response(404, "NOT_FOUND", "Icon not found")
        return web.Response(
            body=icon_bytes,
            content_type="image/webp",
            headers={"Cache-Control": "private, max-age=604800"},
        )

    async def handle_get_mixer(self, request: web.Request) -> web.Response:
        if not self._is_authorized_header(request):
            return _error_response(401, "UNAUTHORIZED", "Missing or invalid token")
        mixer = await asyncio.to_thread(self._deck_service.get_mixer_state)
        return web.json_response(mixer, headers={"Cache-Control": "no-store"})

    async def handle_get_wallpaper(self, request: web.Request) -> web.Response:
        if not self._is_authorized_header(request):
            return _error_response(401, "UNAUTHORIZED", "Missing or invalid token")
        force = request.query.get("refresh") in ("1", "true")
        result = await self._deck_service.get_active_wallpaper(force=force)
        if result is None:
            return _error_response(404, "NOT_FOUND", "No PC wallpaper found")
        webp_bytes, etag, _ = result
        if not force and request.headers.get("If-None-Match") == etag:
            return web.Response(status=304, headers={"ETag": etag})
        return web.Response(
            body=webp_bytes,
            content_type="image/webp",
            headers={"ETag": etag, "Cache-Control": "no-store"},
        )

    async def handle_put_wallpaper_source(self, request: web.Request) -> web.Response:
        if not self._is_authorized_header(request):
            return _error_response(401, "UNAUTHORIZED", "Missing or invalid token")
        try:
            body = await request.json()
        except Exception:
            return _error_response(400, "INVALID_JSON", "Expected JSON body")
        try:
            wp_cfg, spec = await self._deck_service.set_wallpaper_source(
                body, refresh_ai=True
            )
        except ValueError as exc:
            return _error_response(422, "VALIDATION_ERROR", str(exc))
        self._logs.add(
            "wallpaper",
            f"Mobile changed wallpaper source -> {wp_cfg['source']} ({spec.get('wallpaperSource')})",
            level="info",
        )
        await self._broadcast_json({"type": "idle_theme", "spec": spec})
        return web.json_response(
            {"wallpaperConfig": wp_cfg, "spec": spec},
            headers={"Cache-Control": "no-store"},
        )

    async def handle_get_idle_theme(self, request: web.Request) -> web.Response:
        if not self._is_authorized_header(request):
            return _error_response(401, "UNAUTHORIZED", "Missing or invalid token")
        refresh = request.query.get("refresh") in ("1", "true")
        spec = await self._deck_service.get_idle_theme(refresh=refresh)
        debug = self._deck_service.get_ai_debug_info()
        self._logs.add(
            "ai",
            f"Mobile fetched idle-theme -> {spec.get('themeName')} ({debug.get('selectedModel')}, {debug.get('latencyMs')}ms)",
            level="success" if spec.get("source") == "gemini" else "info",
        )
        return web.json_response(spec, headers={"Cache-Control": "no-store"})

    async def handle_ws(self, request: web.Request) -> web.WebSocketResponse:
        ws = web.WebSocketResponse(max_msg_size=WS_MAX_MSG_BYTES, heartbeat=30.0)
        await ws.prepare(request)

        authed = self._is_authorized_header(request)
        if not authed:
            authed = await self._await_ws_auth(ws)
            if not authed:
                await ws.send_json(
                    {"type": "error", "code": "UNAUTHORIZED", "message": "Invalid token"}
                )
                await ws.close(code=4001, message=b"Unauthorized")
                return ws

        self._clients.add(ws)
        self._logs.add("mobile", f"Mobile client connected ({request.remote})", level="success")
        try:
            vol = await asyncio.to_thread(self._deck_service.get_volume)
            ctx = await asyncio.to_thread(self._deck_service.get_pc_context)
            self._last_volume = vol
            self._last_context = ctx
            await ws.send_json({
                "type": "welcome",
                "volume": vol.to_dict(),
                "context": ctx.to_dict(),
            })

            async for msg in ws:
                if msg.type == WSMsgType.TEXT:
                    await self._handle_ws_message(ws, msg.data)
                elif msg.type == WSMsgType.ERROR:
                    break
        finally:
            self._clients.discard(ws)
            self._logs.add("mobile", f"Mobile client disconnected ({request.remote})", level="warn")

        return ws

    async def _await_ws_auth(self, ws: web.WebSocketResponse) -> bool:
        try:
            msg = await asyncio.wait_for(ws.receive(), timeout=WS_AUTH_TIMEOUT_SEC)
        except asyncio.TimeoutError:
            return False
        if msg.type != WSMsgType.TEXT:
            return False
        try:
            payload = json.loads(msg.data)
        except json.JSONDecodeError:
            return False
        if not isinstance(payload, dict) or payload.get("type") != "auth":
            return False
        token = payload.get("token")
        return isinstance(token, str) and self._auth.verify_bearer_token(token)

    async def _handle_ws_message(self, ws: web.WebSocketResponse, raw: str) -> None:
        try:
            data: Any = json.loads(raw)
        except json.JSONDecodeError:
            await ws.send_json(
                {"type": "error", "code": "INVALID_JSON", "message": "Malformed JSON"}
            )
            return

        if not isinstance(data, dict):
            return
        msg_type = data.get("type")

        if msg_type == "ping":
            await ws.send_json({"type": "pong"})
            return

        if msg_type == "refresh_deck":
            deck = await asyncio.to_thread(self._deck_service.get_deck_state)
            await ws.send_json({"type": "deck_state", "deck": deck})
            return

        if msg_type == "trigger":
            button_id = data.get("buttonId")
            if not isinstance(button_id, str) or not button_id:
                await ws.send_json(
                    {"type": "error", "code": "VALIDATION_ERROR", "message": "buttonId required"}
                )
                return
            btn = await asyncio.to_thread(self._deck_service.get_button_by_id, button_id)
            if (
                btn is not None
                and btn.action == "open_url"
                and btn.target
                and self._ext_bridge.is_connected
            ):
                ext_res = await self._ext_bridge.focus_or_open(btn.target)
                if ext_res and ext_res.get("ok"):
                    await asyncio.to_thread(
                        focus_browser_window_win32,
                        getattr(self._deck_service, "_executor", None),
                    )
                    vol = await asyncio.to_thread(self._deck_service.get_volume)
                    result = ActionResult(
                        ok=True,
                        button_id=btn.id,
                        message=f"Extension {ext_res.get('action', 'focused')} {btn.target}",
                        volume=vol,
                    )
                    await ws.send_json({"type": "action_result", **result.to_dict()})
                    return

            result = await asyncio.to_thread(self._deck_service.trigger_button, button_id)
            self._logs.add(
                "deck",
                f"Button '{button_id}' -> {result.message}",
                level="success" if result.ok else "error",
            )
            await ws.send_json({"type": "action_result", **result.to_dict()})
            await self._broadcast_volume_if_changed(result.volume, force=True)
            return

        if msg_type == "volume_set":
            level = data.get("level")
            if not isinstance(level, (int, float)):
                return
            vol = await asyncio.to_thread(self._deck_service.set_volume, int(level))
            await self._broadcast_volume_if_changed(vol, force=True)
            return

        if msg_type == "app_volume_set":
            app_name = data.get("app")
            level = data.get("level")
            if isinstance(app_name, str) and isinstance(level, (int, float)):
                await asyncio.to_thread(
                    self._deck_service.set_app_volume, app_name, int(level)
                )
            return

        if msg_type == "monitor_brightness_set":
            monitor = data.get("monitor")
            level = data.get("level")
            if isinstance(monitor, int) and isinstance(level, (int, float)):
                await asyncio.to_thread(
                    self._deck_service.set_monitor_brightness, monitor, int(level)
                )

    async def _broadcast_json(self, payload: dict) -> None:
        for client in list(self._clients):
            if client.closed:
                self._clients.discard(client)
                continue
            try:
                await client.send_json(payload)
            except Exception:
                self._clients.discard(client)

    async def _broadcast_volume_if_changed(
        self, vol: VolumeState, force: bool = False
    ) -> None:
        if not force and self._last_volume == vol:
            return
        self._last_volume = vol
        await self._broadcast_json({"type": "volume_state", "volume": vol.to_dict()})

    async def _state_poller_loop(self) -> None:
        while True:
            await asyncio.sleep(self._poll_interval_sec)
            if not self._clients:
                continue
            try:
                vol = await asyncio.to_thread(self._deck_service.get_volume)
                await self._broadcast_volume_if_changed(vol, force=False)
                ctx = await asyncio.to_thread(self._deck_service.get_pc_context)
                if ctx != self._last_context:
                    self._last_context = ctx
                    await self._broadcast_json({"type": "pc_context", "context": ctx.to_dict()})
            except Exception:
                continue
