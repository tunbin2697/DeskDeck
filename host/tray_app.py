from __future__ import annotations

import argparse
import asyncio
import os
import subprocess
import sys
import threading
import webbrowser
from pathlib import Path

from aiohttp import web
from PIL import Image
import pystray

from host.adapters.ai_theme_director import AiThemeDirector
from host.adapters.config_repo import JsonConfigRepository
from host.adapters.http_ws_server import DeskDeckServer
from host.adapters.icon_provider import LocalIconProvider
from host.adapters.lan_discovery import start_lan_discovery
from host.adapters.studio_bridge import load_app_settings
from host.adapters.system_controls import WindowsSystemControls
from host.adapters.wallpaper_provider import LocalWallpaperProvider
from host.adapters.windows_executor import WindowsActionExecutor
from host.features.auth.handler import AuthService
from host.features.wallpaper.handler import WallpaperService
from host.shared.event_bus import EventBus
from host.use_cases.deck_service import DeckService


def _resolve_roots() -> tuple[Path, Path]:
    """Return `(bundle_root, runtime_root)` for source and PyInstaller frozen builds."""
    if getattr(sys, "frozen", False):
        bundle_root = Path(getattr(sys, "_MEIPASS", Path(sys.executable).parent))
        runtime_root = Path(sys.executable).resolve().parent
        return bundle_root, runtime_root
    repo_root = Path(__file__).resolve().parent.parent
    return repo_root, repo_root


def _open_app_window(url: str) -> None:
    """Open URL in a clean frameless Edge/Chrome --app window, or default browser."""
    candidates = [
        Path(os.environ.get("ProgramFiles(x86)", r"C:\Program Files (x86)"))
        / "Microsoft" / "Edge" / "Application" / "msedge.exe",
        Path(os.environ.get("ProgramFiles", r"C:\Program Files"))
        / "Google" / "Chrome" / "Application" / "chrome.exe",
    ]
    for exe in candidates:
        if exe.is_file():
            subprocess.Popen([str(exe), f"--app={url}"], shell=False)
            return
    webbrowser.open(url)


class DeskDeckTrayApp:
    """Windows System Tray wrapper hosting DeskDeck Backend + on-demand Studio & HDMI Mini Deck."""

    def __init__(self, *, open_studio: bool = False, open_mini_deck: bool = False) -> None:
        self._bundle_root, self._runtime_root = _resolve_roots()
        self._open_studio_on_start = open_studio
        self._open_mini_on_start = open_mini_deck
        self._log_file = self._runtime_root / ".local" / "host.log"
        self._port = 8765
        self._loop: asyncio.AbstractEventLoop | None = None
        self._stop_event: asyncio.Event | None = None
        self._server_thread: threading.Thread | None = None
        self._tray_icon: pystray.Icon | None = None

    def _load_tray_image(self) -> Image.Image:
        png = self._bundle_root / "host" / "assets" / "deskdeck_icon.png"
        if png.is_file():
            return Image.open(png).convert("RGBA")
        return Image.new("RGBA", (64, 64), (45, 106, 79, 255))

    def _run_server_thread(self) -> None:
        loop = asyncio.new_event_loop()
        asyncio.set_event_loop(loop)
        self._loop = loop
        try:
            loop.run_until_complete(self._serve_forever())
        finally:
            loop.close()

    async def _serve_forever(self) -> None:
        self._stop_event = asyncio.Event()
        config_repo = JsonConfigRepository(
            project_root=self._runtime_root,
            example_path=self._bundle_root / "host" / "config.example.json",
        )
        config = config_repo.load_config()
        self._port = config.port
        pin, token = config_repo.get_or_create_pairing()

        executor = WindowsActionExecutor()
        icon_provider = LocalIconProvider(
            icons_dir=self._bundle_root / "host" / "assets" / "icons",
        )
        system_controls = WindowsSystemControls()
        event_bus = EventBus()
        wallpaper_provider = LocalWallpaperProvider()
        wallpaper_service = WallpaperService(
            project_root=self._runtime_root,
            event_bus=event_bus,
            local_provider=wallpaper_provider,
        )
        theme_director = AiThemeDirector(project_root=self._runtime_root)
        deck_service = DeckService(
            config_repo=config_repo,
            executor=executor,
            icon_provider=icon_provider,
            system_controls=system_controls,
            wallpaper_provider=wallpaper_provider,
            theme_director=theme_director,
            wallpaper_service=wallpaper_service,
            event_bus=event_bus,
        )
        auth_service = AuthService(
            legacy_token=token,
            initial_pin=pin,
            storage_path=self._runtime_root / "host" / ".trusted_devices.json",
            pin_ttl_seconds=300,
            rotate_pin_on_pair=True,
        )
        server = DeskDeckServer(
            deck_service=deck_service,
            pin=pin,
            token=token,
            host_name=config.host_name,
            auth_service=auth_service,
        )
        server._logs.set_log_file(self._log_file)
        server._logs.add("host", f"DeskDeck Backend started on :{config.port} (PIN {pin})")

        app = server.build_app()
        runner = web.AppRunner(app)
        await runner.setup()
        site = web.TCPSite(runner, host="0.0.0.0", port=config.port)
        await site.start()
        discovery_transport = await start_lan_discovery(
            host_name=config.host_name,
            http_port=config.port,
            discovery_port=config.discovery_port,
        )

        app_cfg = load_app_settings(self._runtime_root)
        mode = app_cfg.get("startupMode", "studio")
        if self._open_studio_on_start or mode == "studio":
            _open_app_window(f"http://127.0.0.1:{self._port}/studio")
        if self._open_mini_on_start or app_cfg.get("launchMiniDeckOnStart", False):
            _open_app_window(f"http://127.0.0.1:{self._port}/deck-display")

        try:
            await self._stop_event.wait()
        finally:
            discovery_transport.close()
            await runner.cleanup()

    def _on_open_studio(self, _icon: pystray.Icon, _item: pystray.MenuItem) -> None:
        _open_app_window(f"http://127.0.0.1:{self._port}/studio")

    def _on_open_mini_deck(self, _icon: pystray.Icon, _item: pystray.MenuItem) -> None:
        _open_app_window(f"http://127.0.0.1:{self._port}/deck-display")

    def _on_open_log(self, _icon: pystray.Icon, _item: pystray.MenuItem) -> None:
        self._log_file.parent.mkdir(parents=True, exist_ok=True)
        if not self._log_file.exists():
            self._log_file.write_text("DeskDeck Backend Log\n", encoding="utf-8")
        if sys.platform == "win32":
            os.startfile(str(self._log_file))  # noqa: S606

    def _on_open_folder(self, _icon: pystray.Icon, _item: pystray.MenuItem) -> None:
        if sys.platform == "win32":
            os.startfile(str(self._runtime_root))  # noqa: S606

    def _on_quit(self, icon: pystray.Icon, _item: pystray.MenuItem) -> None:
        if self._loop is not None and self._stop_event is not None:
            self._loop.call_soon_threadsafe(self._stop_event.set)
        icon.stop()

    def run(self) -> None:
        self._server_thread = threading.Thread(target=self._run_server_thread, daemon=True)
        self._server_thread.start()

        menu = pystray.Menu(
            pystray.MenuItem("Mở DeskDeck Studio", self._on_open_studio, default=True),
            pystray.MenuItem("Mở Mini Deck (Màn hình rời HDMI)", self._on_open_mini_deck),
            pystray.Menu.SEPARATOR,
            pystray.MenuItem("Xem Log Backend (.local/host.log)", self._on_open_log),
            pystray.MenuItem("Mở thư mục cấu hình", self._on_open_folder),
            pystray.Menu.SEPARATOR,
            pystray.MenuItem("Thoát DeskDeck", self._on_quit),
        )
        self._tray_icon = pystray.Icon(
            "DeskDeck",
            self._load_tray_image(),
            "DeskDeck Host (Backend đang chạy)",
            menu,
        )
        self._tray_icon.run()


def main() -> None:
    parser = argparse.ArgumentParser(description="DeskDeck Windows Host & System Tray App")
    parser.add_argument("--studio", action="store_true", help="Open Studio window on startup")
    parser.add_argument("--mini-deck", action="store_true", help="Open HDMI Mini Deck on startup")
    args = parser.parse_args()
    DeskDeckTrayApp(open_studio=args.studio, open_mini_deck=args.mini_deck).run()


if __name__ == "__main__":
    main()
