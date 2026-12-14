from __future__ import annotations

import base64
import io
import json
import os
import time
from pathlib import Path

import aiohttp
from PIL import Image, ImageStat

from host.adapters.theme_catalog import (
    FONT_STYLES,
    LAYOUT_PRESETS,
    THEME_CATALOG,
    build_theme_payload,
    closest_theme_for_rgb,
)

GEMINI_MODELS: tuple[str, ...] = ("gemini-2.5-flash", "gemini-2.0-flash")
_GEMINI_ENDPOINT = (
    "https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent"
)


_API_KEY_NAMES: tuple[str, ...] = (
    "GEMINI_API_KEY",
    "GOOGLE_AI_API_KEY",
    "GOOGLE_API_KEY",
)


class AiThemeDirector:
    """Chooses NotionTheme palette & Idle layout via Gemini Vision + local Pillow fallback."""

    def __init__(
        self,
        project_root: Path,
        api_key: str | None = None,
    ) -> None:
        self._root = project_root
        self._explicit_key = api_key
        self._cached_etag: str | None = None
        self._cached_spec: dict | None = None
        self._last_debug: dict = {
            "timestamp": None,
            "hasApiKey": bool(self._read_api_key()),
            "source": "none",
            "selectedModel": None,
            "latencyMs": 0,
            "attempts": [],
            "rawAiResponse": None,
            "wallpaperEtag": "",
        }

    def get_debug_info(self) -> dict:
        return {
            **self._last_debug,
            "hasApiKey": bool(self._read_api_key()),
            "cachedSpec": self._cached_spec,
        }

    def apply_manual_override(self, override: dict) -> dict:
        base = self._cached_spec or build_theme_payload("notion_dark", source="manual")
        theme_id = str(override.get("themeId") or base.get("themeId", "notion_dark")).strip()
        layout_preset = str(
            override.get("layoutPreset") or base.get("layoutPreset", LAYOUT_PRESETS[0])
        ).strip()
        font_style = override.get("fontStyle") or base.get("fontStyle")
        scrim = override.get("scrimOpacity", base.get("scrimOpacity", 0.34))
        show_pomo = override.get("showPomodoro", base.get("showPomodoro", True))
        spec = build_theme_payload(
            theme_id,
            layout_preset=layout_preset,
            scrim_opacity=float(scrim),
            show_pomodoro=bool(show_pomo),
            font_style=str(font_style) if font_style else None,
            source="manual",
        )
        self._cached_spec = spec
        self._last_debug = {
            "timestamp": time.strftime("%H:%M:%S"),
            "hasApiKey": bool(self._read_api_key()),
            "source": "manual",
            "selectedModel": "Studio Override",
            "latencyMs": 0,
            "attempts": [],
            "rawAiResponse": spec,
            "wallpaperEtag": self._cached_etag or "",
        }
        return spec

    def _read_api_key(self) -> str:
        if self._explicit_key:
            return self._explicit_key.strip()
        for name in _API_KEY_NAMES:
            env_key = os.environ.get(name, "").strip()
            if env_key:
                return env_key
        dotenv_path = self._root / ".env"
        if dotenv_path.exists():
            try:
                for line in dotenv_path.read_text(encoding="utf-8-sig").splitlines():
                    stripped = line.strip()
                    if not stripped or stripped.startswith("#") or "=" not in stripped:
                        continue
                    k, v = stripped.split("=", 1)
                    if k.strip() in _API_KEY_NAMES:
                        cleaned = v.strip().strip('"').strip("'")
                        if cleaned:
                            return cleaned
            except OSError:
                pass
        return ""

    def save_api_key(self, raw_key: str) -> bool:
        cleaned = raw_key.strip()
        dotenv_path = self._root / ".env"
        lines: list[str] = []
        if dotenv_path.exists():
            try:
                for line in dotenv_path.read_text(encoding="utf-8-sig").splitlines():
                    key_part = line.split("=", 1)[0].strip() if "=" in line else ""
                    if key_part in _API_KEY_NAMES:
                        continue
                    lines.append(line)
            except OSError:
                pass
        if cleaned:
            lines.append(f"GOOGLE_AI_API_KEY={cleaned}")
        dotenv_path.write_text("\n".join(lines).strip() + ("\n" if lines else ""), encoding="utf-8")
        self._explicit_key = cleaned or None
        self._cached_etag = None
        self._cached_spec = None
        return bool(cleaned)

    def _read_design_rules(self) -> str:
        rules_path = self._root / "docs" / "DESIGN_RULES.md"
        if rules_path.exists():
            try:
                return rules_path.read_text(encoding="utf-8")[:2600]
            except OSError:
                pass
        return "Choose a balanced layoutPreset and legible NotionTheme palette."

    def analyze_local(self, webp_bytes: bytes | None) -> dict:
        """Deterministic Pillow-based theme & layout analysis without network calls."""
        if not webp_bytes:
            return build_theme_payload("notion_dark", source="local")
        try:
            with Image.open(io.BytesIO(webp_bytes)) as img:
                small = img.convert("RGB").resize((120, 68), Image.Resampling.BILINEAR)
                w, h = small.size
                left_half = small.crop((0, 0, w // 2, h))
                right_half = small.crop((w // 2, 0, w, h))

                left_std = sum(ImageStat.Stat(left_half).stddev) / 3.0
                right_std = sum(ImageStat.Stat(right_half).stddev) / 3.0

                mean_rgb = ImageStat.Stat(small).mean
                mean_luma = (
                    0.2126 * mean_rgb[0] + 0.7152 * mean_rgb[1] + 0.0722 * mean_rgb[2]
                ) / 255.0
                theme = closest_theme_for_rgb(mean_rgb[0], mean_rgb[1], mean_rgb[2])

                # Put the larger Button Cluster on the CALMER/EMPTIER half so the subject stays visible!
                preset = (
                    "cluster_left_clock_right"
                    if left_std <= right_std
                    else "cluster_right_clock_left"
                )
                scrim = 0.22 + (mean_luma * 0.30)
                return build_theme_payload(
                    theme["id"],
                    layout_preset=preset,
                    scrim_opacity=scrim,
                    show_pomodoro=True,
                    source="local",
                )
        except Exception:
            return build_theme_payload("notion_dark", source="local")

    def _make_gemini_thumbnail_b64(self, webp_bytes: bytes) -> str:
        with Image.open(io.BytesIO(webp_bytes)) as img:
            rgb = img.convert("RGB")
            rgb.thumbnail((384, 384), Image.Resampling.BILINEAR)
            buf = io.BytesIO()
            rgb.save(buf, format="JPEG", quality=78)
            return base64.b64encode(buf.getvalue()).decode("ascii")

    def validate_ai_json(self, raw: dict) -> dict | None:
        if not isinstance(raw, dict):
            return None
        theme_id = str(raw.get("themeId", "")).strip()
        if theme_id not in THEME_CATALOG:
            return None
        layout_preset = str(raw.get("layoutPreset", "")).strip()
        if layout_preset not in LAYOUT_PRESETS:
            layout_preset = LAYOUT_PRESETS[0]
        font_style = str(raw.get("fontStyle", "")).strip()
        if font_style not in FONT_STYLES:
            font_style = None
        try:
            scrim = float(raw.get("scrimOpacity", 0.34))
        except (TypeError, ValueError):
            scrim = 0.34
        show_pomo = raw.get("showPomodoro", True)
        if not isinstance(show_pomo, bool):
            show_pomo = True
        return build_theme_payload(
            theme_id,
            layout_preset=layout_preset,
            scrim_opacity=scrim,
            show_pomodoro=show_pomo,
            font_style=font_style,
            source="gemini",
        )

    async def analyze_wallpaper(
        self,
        webp_bytes: bytes | None,
        etag: str,
        *,
        force: bool = False,
    ) -> dict:
        if not force and etag and self._cached_etag == etag and self._cached_spec is not None:
            return self._cached_spec

        t0 = time.perf_counter()
        attempts: list[dict] = []
        raw_ai: dict | None = None
        selected_model: str | None = None
        spec = None

        if webp_bytes:
            spec, selected_model, raw_ai, attempts = await self._try_gemini_vision(
                webp_bytes
            )
        if spec is None:
            spec = self.analyze_local(webp_bytes)

        latency_ms = round((time.perf_counter() - t0) * 1000)
        self._cached_etag = etag
        self._cached_spec = spec
        self._last_debug = {
            "timestamp": time.strftime("%H:%M:%S"),
            "hasApiKey": bool(self._read_api_key()),
            "source": spec.get("source", "local"),
            "selectedModel": selected_model or "Local Pillow Analyzer",
            "latencyMs": latency_ms,
            "attempts": attempts,
            "rawAiResponse": raw_ai or spec,
            "wallpaperEtag": etag,
        }
        return spec

    async def _try_gemini_vision(
        self, webp_bytes: bytes
    ) -> tuple[dict | None, str | None, dict | None, list[dict]]:
        attempts: list[dict] = []
        api_key = self._read_api_key()
        if not api_key:
            attempts.append({"model": "gemini", "status": 0, "error": "GEMINI_API_KEY not set"})
            return None, None, None, attempts

        try:
            thumb_b64 = self._make_gemini_thumbnail_b64(webp_bytes)
        except Exception as exc:
            attempts.append({"model": "thumbnail", "status": 0, "error": str(exc)[:120]})
            return None, None, None, attempts

        rules = self._read_design_rules()
        themes_summary = ", ".join(THEME_CATALOG.keys())
        presets_summary = ", ".join(LAYOUT_PRESETS)
        prompt = (
            f"{rules}\n\n"
            f"Available themeId values: [{themes_summary}].\n"
            f"Available layoutPreset values: [{presets_summary}].\n"
            "Return ONLY strict JSON matching schema: "
            '{"themeId": str, "layoutPreset": str, "scrimOpacity": float, '
            '"fontStyle": "sans"|"serif"|"mono", "showPomodoro": bool}.'
        )
        payload = {
            "contents": [
                {
                    "parts": [
                        {"text": prompt},
                        {"inlineData": {"mimeType": "image/jpeg", "data": thumb_b64}},
                    ]
                }
            ],
            "generationConfig": {
                "responseMimeType": "application/json",
                "temperature": 0.25,
            },
        }
        timeout = aiohttp.ClientTimeout(total=10)
        async with aiohttp.ClientSession(timeout=timeout) as session:
            for model in GEMINI_MODELS:
                url = _GEMINI_ENDPOINT.format(model=model)
                try:
                    async with session.post(
                        url,
                        params={"key": api_key},
                        json=payload,
                    ) as resp:
                        if resp.status != 200:
                            err_body = (await resp.text())[:160].replace(api_key, "***")
                            attempts.append(
                                {"model": model, "status": resp.status, "error": err_body}
                            )
                            continue
                        data = await resp.json()
                        text = (
                            data.get("candidates", [{}])[0]
                            .get("content", {})
                            .get("parts", [{}])[0]
                            .get("text", "")
                        )
                        raw_parsed = json.loads(text)
                        parsed = self.validate_ai_json(raw_parsed)
                        if parsed is not None:
                            attempts.append({"model": model, "status": 200, "error": ""})
                            return parsed, model, raw_parsed, attempts
                        attempts.append(
                            {"model": model, "status": 200, "error": "Invalid JSON schema"}
                        )
                except Exception as exc:
                    safe_err = str(exc).replace(api_key, "***")[:160]
                    attempts.append({"model": model, "status": 0, "error": safe_err})
                    continue
        return None, None, None, attempts
