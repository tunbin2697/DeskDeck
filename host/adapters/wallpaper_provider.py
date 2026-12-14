from __future__ import annotations

import hashlib
import io
import json
import os
import sys
from pathlib import Path

import psutil
from PIL import Image

WE_CONFIG_CANDIDATES: tuple[Path, ...] = (
    Path(r"C:\Program Files (x86)\Steam\steamapps\common\wallpaper_engine\config.json"),
    Path(r"C:\Program Files\Steam\steamapps\common\wallpaper_engine\config.json"),
    Path(r"D:\SteamLibrary\steamapps\common\wallpaper_engine\config.json"),
    Path(r"E:\SteamLibrary\steamapps\common\wallpaper_engine\config.json"),
)


class LocalWallpaperProvider:
    """Reads the active Wallpaper Engine static preview/frame or Windows Desktop wallpaper."""

    def __init__(
        self,
        max_width: int = 1024,
        we_config_paths: tuple[Path, ...] = WE_CONFIG_CANDIDATES,
    ) -> None:
        self._max_width = max_width
        self._we_config_paths = we_config_paths
        self._cached_key: str | None = None
        self._cached_result: tuple[bytes, str, str] | None = None

    def _is_wallpaper_engine_running(self) -> bool:
        try:
            for proc in psutil.process_iter(["name"]):
                name = (proc.info.get("name") or "").lower()
                if name in ("wallpaper32.exe", "wallpaper64.exe"):
                    return True
        except Exception:
            pass
        return False

    def _find_wallpaper_engine_preview(self) -> tuple[Path, str] | None:
        for cfg_path in self._we_config_paths:
            if not cfg_path.exists():
                continue
            try:
                data = json.loads(cfg_path.read_text(encoding="utf-8"))
            except (OSError, json.JSONDecodeError):
                continue

            for val in data.values():
                if not isinstance(val, dict):
                    continue
                selected = (
                    val.get("general", {})
                    .get("wallpaperconfig", {})
                    .get("selectedwallpapers")
                )
                if not isinstance(selected, dict):
                    continue
                monitor0 = selected.get("Monitor0") or next(iter(selected.values()), None)
                if not isinstance(monitor0, dict):
                    continue
                wp_file = monitor0.get("file")
                if not wp_file:
                    continue
                preview = self._resolve_we_preview_image(Path(wp_file))
                if preview is not None:
                    return preview, "Wallpaper Engine"
        return None

    def _resolve_we_preview_image(self, wp_file: Path) -> Path | None:
        folder = wp_file if wp_file.is_dir() else wp_file.parent
        if not folder.exists():
            return None

        if wp_file.is_file() and wp_file.suffix.lower() in (".jpg", ".jpeg", ".png", ".webp", ".bmp"):
            return wp_file

        proj_json = folder / "project.json"
        if proj_json.exists():
            try:
                proj = json.loads(proj_json.read_text(encoding="utf-8"))
                prev_rel = proj.get("preview")
                if isinstance(prev_rel, str) and prev_rel:
                    cand = folder / prev_rel
                    if cand.is_file():
                        return cand
            except (OSError, json.JSONDecodeError):
                pass

        for name in ("preview.jpg", "preview.png", "preview.gif", "preview.webp"):
            cand = folder / name
            if cand.is_file():
                return cand
        return None

    def _find_windows_wallpaper(self) -> tuple[Path, str] | None:
        if sys.platform == "win32":
            try:
                import winreg

                with winreg.OpenKey(
                    winreg.HKEY_CURRENT_USER, r"Control Panel\Desktop"
                ) as key:
                    val, _ = winreg.QueryValueEx(key, "WallPaper")
                    if isinstance(val, str) and val.strip():
                        cand = Path(val.strip())
                        if cand.is_file():
                            return cand, "Windows Desktop"
            except OSError:
                pass

        appdata = os.environ.get("APPDATA", "")
        if appdata:
            transcoded = Path(appdata) / "Microsoft" / "Windows" / "Themes" / "TranscodedWallpaper"
            if transcoded.is_file():
                return transcoded, "Windows Desktop"
        return None

    def _resolve_source(self) -> tuple[Path, str] | None:
        if self._is_wallpaper_engine_running():
            we = self._find_wallpaper_engine_preview()
            if we is not None:
                return we
        win_wp = self._find_windows_wallpaper()
        if win_wp is not None:
            return win_wp
        return self._find_wallpaper_engine_preview()

    def get_wallpaper_webp(self) -> tuple[bytes, str, str] | None:
        """Return `(webp_bytes, etag, source_label)` or None if no wallpaper found."""
        resolved = self._resolve_source()
        if resolved is None:
            return None
        path, source_label = resolved
        try:
            stat = path.stat()
            cache_key = f"{path}|{stat.st_mtime_ns}|{stat.st_size}|{self._max_width}"
            if cache_key == self._cached_key and self._cached_result is not None:
                return self._cached_result

            with Image.open(path) as img:
                img.seek(0)
                rgb = img.convert("RGB")
                if rgb.width > self._max_width:
                    new_h = max(1, round(rgb.height * (self._max_width / rgb.width)))
                    rgb = rgb.resize((self._max_width, new_h), Image.Resampling.LANCZOS)
                buf = io.BytesIO()
                rgb.save(buf, format="WEBP", quality=82, method=4)
                raw_bytes = buf.getvalue()
        except Exception:
            return None

        etag = hashlib.sha256(raw_bytes).hexdigest()[:16]
        result = (raw_bytes, etag, source_label)
        self._cached_key = cache_key
        self._cached_result = result
        return result
