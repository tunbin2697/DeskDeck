# DeskDeck Idle Layout & Theme Design Rules

These rules guide Gemini Vision (and the local fallback analyzer) when composing the **Idle Adaptive Deck** overlay on top of a background wallpaper.

## 1. Visual Hierarchy & Layout Composition
- **Rule of Thirds & Breathing Room:** Place the Clock + Date + Pomodoro block in the calmer, lower-contrast region of the wallpaper, and anchor the Square-Cell Deck Cluster on the opposite side or corner so the screen feels balanced rather than crowded.
- **Accept Tight Composition:** On small landscape screens (e.g., 800×400dp), mild overlap with secondary background details is acceptable if the main clock digits remain crisp and legible.
- **Allowed Layout Presets (strict enum — choose exactly one):**
  1. `cluster_right_clock_left`: Square Deck cluster centered on the right; Clock + Pomodoro on the left.
  2. `cluster_left_clock_right`: Square Deck cluster centered on the left; Clock + Pomodoro on the right.
  3. `cluster_bottom_right_clock_top_left`: Square Deck cluster anchored bottom-right; Clock + Pomodoro anchored top-left.
  4. `cluster_bottom_left_clock_top_right`: Square Deck cluster anchored bottom-left; Clock + Pomodoro anchored top-right.

## 2. Color Theory & Readability
- **Contrast First (WCAG >= 4.5:1):** Always pair `textPrimary` and `surface` from the chosen NotionTheme palette so numbers and labels read clearly over the backdrop.
- **Backdrop Scrim (`scrimOpacity` in `0.20 .. 0.55`):**
  - High-key / bright / busy wallpaper -> `0.42 .. 0.55`
  - Medium contrast / warm scene -> `0.30 .. 0.40`
  - Dark / moody minimalist wallpaper -> `0.20 .. 0.28`
- **Strict Hardware Invariant:** NEVER override or recolor individual Deck button borders or slider fill colors. Button & slider accents belong to the user and future physical macro hardware synchronization.

## 3. Typography & Component Styling
- Pick `fontStyle` (`sans`, `serif`, or `mono`) matching the wallpaper's mood:
  - `sans`: Clean modern minimalist, anime, crisp digital art, daylight photography.
  - `serif`: Editorial, Dark Academia, library, warm cozy paintings.
  - `mono`: Cyberpunk, Tokyo Night, rain/neon, terminal/synthwave scenes.
- Set `showPomodoro: true` by default; set `false` only if the wallpaper is extremely dense and keeping only Clock + Cluster gives noticeably better balance.
