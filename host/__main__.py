from __future__ import annotations

import asyncio
import socket
from pathlib import Path

from aiohttp import web

from host.adapters.ai_theme_director import AiThemeDirector
from host.adapters.config_repo import JsonConfigRepository
from host.adapters.http_ws_server import DeskDeckServer
from host.adapters.icon_provider import LocalIconProvider
from host.adapters.lan_discovery import start_lan_discovery
from host.adapters.system_controls import WindowsSystemControls
from host.adapters.wallpaper_provider import LocalWallpaperProvider
from host.adapters.windows_executor import WindowsActionExecutor
from host.features.auth.handler import AuthService
from host.features.wallpaper.handler import WallpaperService
from host.shared.event_bus import EventBus
from host.use_cases.deck_service import DeckService


def _get_lan_ips() -> list[str]:
    ips: list[str] = []
    try:
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
            s.connect(("8.8.8.8", 80))
            primary = s.getsockname()[0]
            if primary and not primary.startswith("127."):
                ips.append(primary)
    except OSError:
        pass
    try:
        for info in socket.getaddrinfo(socket.gethostname(), None, socket.AF_INET):
            ip = info[4][0]
            if ip and not ip.startswith("127.") and ip not in ips:
                ips.append(ip)
    except OSError:
        pass
    return ips or ["127.0.0.1"]


async def _run_host() -> None:
    project_root = Path(__file__).resolve().parent.parent
    config_repo = JsonConfigRepository(project_root=project_root)
    config = config_repo.load_config()
    pin, token = config_repo.get_or_create_pairing()

    executor = WindowsActionExecutor()
    icon_provider = LocalIconProvider(
        icons_dir=project_root / "host" / "assets" / "icons",
    )
    system_controls = WindowsSystemControls()
    event_bus = EventBus()
    wallpaper_provider = LocalWallpaperProvider()
    wallpaper_service = WallpaperService(
        project_root=project_root,
        event_bus=event_bus,
        local_provider=wallpaper_provider,
    )
    theme_director = AiThemeDirector(project_root=project_root)

    icons = icon_provider.list_icons()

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
        storage_path=project_root / "host" / ".trusted_devices.json",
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

    lan_ips = _get_lan_ips()
    print("=" * 56)
    print(f"  DeskDeck Host v2 running: {config.host_name}")
    print(f"  LAN IP(s) : {', '.join(lan_ips)}")
    print(f"  HTTP/WS   : port {config.port}")
    print(f"  Discovery : UDP port {config.discovery_port}")
    print(f"  Pair PIN  : {pin}")
    print(f"  Stickers  : {len(icons)} WebP icons")
    print("  Press Ctrl+C to stop.")
    print("=" * 56)

    try:
        await asyncio.Event().wait()
    finally:
        discovery_transport.close()
        await runner.cleanup()


def main() -> None:
    try:
        asyncio.run(_run_host())
    except KeyboardInterrupt:
        print("\nDeskDeck Host stopped.")


if __name__ == "__main__":
    main()
