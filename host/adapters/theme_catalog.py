from __future__ import annotations

import math

LAYOUT_PRESETS: tuple[str, ...] = (
    "cluster_right_clock_left",
    "cluster_left_clock_right",
    "cluster_bottom_right_clock_top_left",
    "cluster_bottom_left_clock_top_right",
)

FONT_STYLES: tuple[str, ...] = ("sans", "serif", "mono")

THEME_CATALOG: dict[str, dict] = {
    "notion_dark": {
        "id": "notion_dark",
        "name": "Notion Warm Dark",
        "bg": "#191919",
        "surface": "#232323",
        "border": "#373737",
        "textPrimary": "#EBEBEB",
        "textSecondary": "#A6A6A6",
        "accent": "#38BDF8",
        "fontStyle": "sans",
        "hueRgb": (45, 50, 62),
    },
    "dark_academia": {
        "id": "dark_academia",
        "name": "Dark Academia",
        "bg": "#160D09",
        "surface": "#1F1711",
        "border": "#343129",
        "textPrimary": "#D8DEE9",
        "textSecondary": "#C19A5C",
        "accent": "#EDA033",
        "fontStyle": "serif",
        "hueRgb": (165, 110, 60),
    },
    "tokyo_night": {
        "id": "tokyo_night",
        "name": "Tokyo Night",
        "bg": "#1A1B26",
        "surface": "#24283B",
        "border": "#414868",
        "textPrimary": "#C0CAF5",
        "textSecondary": "#9AA5CE",
        "accent": "#7AA2F7",
        "fontStyle": "mono",
        "hueRgb": (70, 100, 210),
    },
    "nord": {
        "id": "nord",
        "name": "Nord Arctic",
        "bg": "#2E3440",
        "surface": "#3B4252",
        "border": "#4C566A",
        "textPrimary": "#ECEFF4",
        "textSecondary": "#88C0D0",
        "accent": "#88C0D0",
        "fontStyle": "sans",
        "hueRgb": (110, 165, 195),
    },
    "dracula": {
        "id": "dracula",
        "name": "Dracula Dusk",
        "bg": "#282A36",
        "surface": "#343746",
        "border": "#44475A",
        "textPrimary": "#F8F8F2",
        "textSecondary": "#BD93F9",
        "accent": "#FF79C6",
        "fontStyle": "mono",
        "hueRgb": (175, 110, 215),
    },
    "moonlight": {
        "id": "moonlight",
        "name": "Moonlight",
        "bg": "#1E2030",
        "surface": "#222436",
        "border": "#3B3F5C",
        "textPrimary": "#C8D3F5",
        "textSecondary": "#828BB8",
        "accent": "#82AAFF",
        "fontStyle": "sans",
        "hueRgb": (90, 120, 200),
    },
    "github_dark": {
        "id": "github_dark",
        "name": "GitHub Dark",
        "bg": "#0D1117",
        "surface": "#161B22",
        "border": "#30363D",
        "textPrimary": "#E6EDF3",
        "textSecondary": "#8B949E",
        "accent": "#58A6FF",
        "fontStyle": "sans",
        "hueRgb": (30, 55, 95),
    },
    "deep_dark": {
        "id": "deep_dark",
        "name": "Deep Obsidian",
        "bg": "#090B10",
        "surface": "#111622",
        "border": "#263044",
        "textPrimary": "#F1F5F9",
        "textSecondary": "#94A3B8",
        "accent": "#38BDF8",
        "fontStyle": "sans",
        "hueRgb": (15, 25, 45),
    },
    "dark_green": {
        "id": "dark_green",
        "name": "Dark Emerald",
        "bg": "#0B1612",
        "surface": "#12241D",
        "border": "#244337",
        "textPrimary": "#E2F1EA",
        "textSecondary": "#74C69D",
        "accent": "#52B788",
        "fontStyle": "serif",
        "hueRgb": (45, 130, 85),
    },
    "forest_night": {
        "id": "forest_night",
        "name": "Forest Mist",
        "bg": "#1B231D",
        "surface": "#242E27",
        "border": "#38473D",
        "textPrimary": "#E6EAE3",
        "textSecondary": "#A7C080",
        "accent": "#A7C080",
        "fontStyle": "serif",
        "hueRgb": (95, 135, 75),
    },
}


def closest_theme_for_rgb(r: float, g: float, b: float) -> dict:
    best_theme = THEME_CATALOG["notion_dark"]
    best_dist = float("inf")
    for theme in THEME_CATALOG.values():
        tr, tg, tb = theme["hueRgb"]
        dist = math.sqrt((r - tr) ** 2 + (g - tg) ** 2 + (b - tb) ** 2)
        if dist < best_dist:
            best_dist = dist
            best_theme = theme
    return best_theme


def build_theme_payload(
    theme_id: str,
    *,
    layout_preset: str = "cluster_right_clock_left",
    scrim_opacity: float = 0.34,
    show_pomodoro: bool = True,
    font_style: str | None = None,
    source: str = "local",
) -> dict:
    theme = THEME_CATALOG.get(theme_id, THEME_CATALOG["notion_dark"])
    preset = layout_preset if layout_preset in LAYOUT_PRESETS else LAYOUT_PRESETS[0]
    chosen_font = font_style if font_style in FONT_STYLES else theme["fontStyle"]
    scrim = max(0.20, min(0.55, float(scrim_opacity)))
    return {
        "themeId": theme["id"],
        "themeName": theme["name"],
        "source": source,
        "layoutPreset": preset,
        "scrimOpacity": round(scrim, 2),
        "showPomodoro": bool(show_pomodoro),
        "fontStyle": chosen_font,
        "bg": theme["bg"],
        "surface": theme["surface"],
        "border": theme["border"],
        "textPrimary": theme["textPrimary"],
        "textSecondary": theme["textSecondary"],
        "accent": theme["accent"],
    }
