from __future__ import annotations

import io
from pathlib import Path

from aiohttp.test_utils import TestClient, TestServer
from PIL import Image

from host.adapters.ai_theme_director import AiThemeDirector
from host.adapters.config_repo import JsonConfigRepository
from host.adapters.http_ws_server import DeskDeckServer
from host.adapters.theme_catalog import LAYOUT_PRESETS
from host.adapters.wallpaper_provider import LocalWallpaperProvider
from host.tests.test_deck_service import FakeExecutor
from host.use_cases.deck_service import DeckService


def _webp_sample(left_rgb: tuple[int, int, int], right_rgb: tuple[int, int, int]) -> bytes:
    img = Image.new("RGB", (200, 100), left_rgb)
    for x in range(110, 200):
        for y in range(100):
            img.putpixel((x, y), right_rgb if (x // 12) % 2 == 0 else (250, 250, 250))
    buf = io.BytesIO()
    img.save(buf, format="WEBP")
    return buf.getvalue()


def test_local_analyzer_picks_calm_side_and_valid_theme(tmp_path: Path) -> None:
    director = AiThemeDirector(project_root=tmp_path, api_key="")
    webp = _webp_sample((18, 28, 60), (220, 180, 90))
    spec = director.analyze_local(webp)

    assert spec["source"] == "local"
    assert spec["layoutPreset"] == "cluster_left_clock_right"
    assert 0.20 <= spec["scrimOpacity"] <= 0.55
    assert spec["themeId"]
    assert spec["textPrimary"].startswith("#")


def test_validate_ai_json_sanitizes_invalid_values(tmp_path: Path) -> None:
    director = AiThemeDirector(project_root=tmp_path, api_key="")
    assert director.validate_ai_json({"themeId": "not_in_catalog"}) is None

    clean = director.validate_ai_json(
        {
            "themeId": "tokyo_night",
            "layoutPreset": "invalid_preset",
            "scrimOpacity": 9.9,
            "fontStyle": "comic_sans",
            "showPomodoro": False,
        }
    )
    assert clean is not None
    assert clean["themeId"] == "tokyo_night"
    assert clean["layoutPreset"] in LAYOUT_PRESETS
    assert clean["scrimOpacity"] == 0.55
    assert clean["fontStyle"] == "mono"
    assert clean["showPomodoro"] is False
    assert clean["source"] == "gemini"


async def test_wallpaper_and_idle_theme_endpoints(tmp_path: Path) -> None:
    wp_path = tmp_path / "wall.jpg"
    Image.new("RGB", (640, 360), (25, 45, 95)).save(wp_path)

    we_cfg = tmp_path / "we_config.json"
    we_dir = tmp_path / "we_wp"
    we_dir.mkdir()
    Image.new("RGB", (640, 360), (30, 80, 130)).save(we_dir / "preview.jpg")
    (we_dir / "project.json").write_text('{"preview": "preview.jpg"}', encoding="utf-8")
    we_cfg.write_text(
        f'{{"user": {{"general": {{"wallpaperconfig": {{"selectedwallpapers": {{"Monitor0": {{"file": "{(we_dir / "scene.pkg").as_posix()}"}}}}}}}}}}}}',
        encoding="utf-8",
    )

    cfg_path = tmp_path / "config.json"
    cfg_path.write_text(
        '{"port": 8765, "discoveryPort": 53841, "hostName": "HostAI", "gridColumns": 5, "buttons": []}',
        encoding="utf-8",
    )
    repo = JsonConfigRepository(project_root=tmp_path, config_path=cfg_path)
    wp_provider = LocalWallpaperProvider(we_config_paths=(we_cfg,))
    director = AiThemeDirector(project_root=tmp_path, api_key="")
    service = DeckService(
        repo,
        FakeExecutor(),
        wallpaper_provider=wp_provider,
        theme_director=director,
    )
    token = "secret-bearer-token-value-1234567890"
    srv = DeskDeckServer(service, pin="123456", token=token, host_name="HostAI", poll_interval_sec=60.0)

    async with TestClient(TestServer(srv.build_app())) as client:
        headers = {"Authorization": f"Bearer {token}"}
        wp_resp = await client.get("/api/v1/wallpaper", headers=headers)
        assert wp_resp.status == 200
        assert wp_resp.headers["Content-Type"] == "image/webp"

        theme_resp = await client.get("/api/v1/idle-theme", headers=headers)
        assert theme_resp.status == 200
        data = await theme_resp.json()
        assert data["source"] == "local"
        assert data["layoutPreset"] in LAYOUT_PRESETS
