(function () {
  const GLYPHS = {
    volume_up: "🔊", volume_down: "🔉", volume_off: "🔇", play_arrow: "▶️",
    skip_next: "⏭️", skip_previous: "⏮️", speed: "☀️", music_note: "🎵",
    terminal: "💻", code: "⌨️", public: "🌐", folder: "📁",
    edit_note: "📝", calculate: "🧮", lock: "🔒", screenshot: "📷", apps: "🎛️",
  };

  let ws = null;
  let token = "";
  let buttons = [];
  let volumeLevel = 50;
  let fullDeck = false;
  let pomoSec = 25 * 60;
  let pomoRunning = false;

  function showToast(msg) {
    const t = document.getElementById("toast");
    t.textContent = msg;
    t.classList.add("show");
    setTimeout(() => t.classList.remove("show"), 1800);
  }

  function updateClock() {
    const now = new Date();
    const hh = String(now.getHours()).padStart(2, "0");
    const mm = String(now.getMinutes()).padStart(2, "0");
    document.getElementById("clockTime").textContent = `${hh}:${mm}`;
    const days = ["Chủ Nhật", "Thứ Hai", "Thứ Ba", "Thứ Tư", "Thứ Năm", "Thứ Sáu", "Thứ Bảy"];
    document.getElementById("clockDate").textContent =
      `${days[now.getDay()]}, ${now.getDate()}/${now.getMonth() + 1}/${now.getFullYear()}`;
  }

  function tickPomo() {
    if (!pomoRunning) return;
    if (pomoSec > 0) pomoSec--;
    else pomoRunning = false;
    renderPomo();
  }

  function renderPomo() {
    const m = String(Math.floor(pomoSec / 60)).padStart(2, "0");
    const s = String(pomoSec % 60).padStart(2, "0");
    document.getElementById("pomoTimer").textContent = `${m}:${s}`;
    document.getElementById("btnPomoToggle").textContent = pomoRunning ? "⏸" : "▶";
  }

  function applyThemeSpec(spec) {
    if (!spec) return;
    const root = document.documentElement.style;
    if (spec.surface) root.setProperty("--surface", `${spec.surface}D0`);
    if (spec.border) root.setProperty("--border", spec.border);
    if (spec.textPrimary) root.setProperty("--text", spec.textPrimary);
    if (spec.textSecondary) root.setProperty("--muted", spec.textSecondary);
    if (spec.accent) root.setProperty("--accent", spec.accent);

    const scrim = Number(spec.scrimOpacity || 0.36);
    document.getElementById("scrimLayer").style.background = `rgba(8,11,16,${scrim})`;

    const stage = document.getElementById("stage");
    const isLeft = String(spec.layoutPreset || "").includes("cluster_left");
    stage.classList.toggle("layout-left", isLeft);
    stage.classList.toggle("layout-right", !isLeft);

    const pomo = document.getElementById("pomoPill");
    pomo.style.display = spec.showPomodoro === false ? "none" : "inline-flex";

    const etag = spec.wallpaperEtag || Date.now();
    document.getElementById("bgLayer").style.backgroundImage =
      `url('/api/v1/studio/wallpaper?t=${encodeURIComponent(etag)}')`;
  }

  function renderDeck() {
    const grid = document.getElementById("deckGrid");
    grid.textContent = "";
    const maxRow = buttons.reduce((acc, b) => Math.max(acc, (b.row || 0) + (b.rowSpan || 1)), 3);
    const rows = Math.max(3, Math.min(5, maxRow));
    grid.style.gridTemplateRows = `repeat(${rows}, minmax(0, 1fr))`;

    for (const b of buttons) {
      const tile = document.createElement("div");
      tile.className = "tile";
      tile.style.borderColor = b.color || "#38bdf8";
      const c = Math.max(0, Math.min(4, Number(b.col) || 0));
      const r = Math.max(0, Math.min(rows - 1, Number(b.row) || 0));
      const cs = Math.max(1, Math.min(5 - c, Number(b.colSpan) || 1));
      const rs = Math.max(1, Math.min(rows - r, Number(b.rowSpan) || 1));
      tile.style.gridColumn = `${c + 1} / span ${cs}`;
      tile.style.gridRow = `${r + 1} / span ${rs}`;

      if (b.kind === "slider") {
        const fill = document.createElement("div");
        fill.className = "slider-fill";
        fill.style.width = `${volumeLevel}%`;
        fill.style.background = `${b.color || "#38bdf8"}44`;
        tile.appendChild(fill);

        const val = document.createElement("span");
        val.className = "slider-val";
        val.textContent = `${GLYPHS[b.icon] || "🔊"} ${volumeLevel}%`;
        tile.appendChild(val);

        tile.addEventListener("pointerdown", (ev) => {
          const rect = tile.getBoundingClientRect();
          const update = (clientX) => {
            const pct = Math.max(0, Math.min(100, Math.round(((clientX - rect.left) / rect.width) * 100)));
            volumeLevel = pct;
            fill.style.width = `${pct}%`;
            val.textContent = `${GLYPHS[b.icon] || "🔊"} ${pct}%`;
            if (ws && ws.readyState === WebSocket.OPEN) {
              if (b.sliderKind === "monitor_brightness") {
                ws.send(JSON.stringify({ type: "monitor_brightness_set", monitor: b.monitorIndex || 0, level: pct }));
              } else {
                ws.send(JSON.stringify({ type: "volume_set", level: pct }));
              }
            }
          };
          update(ev.clientX);
          const onMove = (m) => update(m.clientX);
          const onUp = () => {
            window.removeEventListener("pointermove", onMove);
            window.removeEventListener("pointerup", onUp);
          };
          window.addEventListener("pointermove", onMove);
          window.addEventListener("pointerup", onUp);
        });
      } else {
        if (b.iconType === "host_asset" && b.icon) {
          const img = document.createElement("img");
          img.className = "tile-sticker";
          img.src = `/api/v1/studio/icons/${encodeURIComponent(b.icon)}`;
          tile.appendChild(img);
        } else {
          const ic = document.createElement("span");
          ic.className = "tile-icon";
          ic.textContent = GLYPHS[b.icon] || "🎛️";
          tile.appendChild(ic);
        }
        const lbl = document.createElement("span");
        lbl.className = "tile-label";
        lbl.textContent = b.label || b.id;
        tile.appendChild(lbl);

        tile.addEventListener("click", () => {
          if (ws && ws.readyState === WebSocket.OPEN) {
            ws.send(JSON.stringify({ type: "trigger", buttonId: b.id }));
          }
        });
      }
      grid.appendChild(tile);
    }
  }

  function connectWs() {
    if (!token) return;
    const proto = location.protocol === "https:" ? "wss" : "ws";
    ws = new WebSocket(`${proto}://${location.host}/ws`);
    ws.onopen = () => {
      ws.send(JSON.stringify({ type: "auth", token }));
      document.getElementById("connBadge").textContent = "● Đã kết nối Host";
    };
    ws.onmessage = (ev) => {
      try {
        const msg = JSON.parse(ev.data);
        if (msg.type === "welcome" || msg.type === "volume_state") {
          if (msg.volume) {
            volumeLevel = msg.volume.level;
            renderDeck();
          }
        } else if (msg.type === "deck_state" && msg.deck) {
          buttons = msg.deck.buttons || [];
          renderDeck();
        } else if (msg.type === "idle_theme" && msg.spec) {
          applyThemeSpec(msg.spec);
        } else if (msg.type === "action_result" && msg.message) {
          showToast(msg.message);
        }
      } catch {}
    };
    ws.onclose = () => {
      document.getElementById("connBadge").textContent = "○ Đang kết nối lại...";
      setTimeout(connectWs, 2000);
    };
  }

  async function init() {
    updateClock();
    setInterval(updateClock, 1000);
    setInterval(tickPomo, 1000);

    const res = await fetch("/api/v1/studio/state", { cache: "no-store" });
    if (res.ok) {
      const state = await res.json();
      token = state.token || "";
      buttons = (state.deck && state.deck.buttons) || [];
      applyThemeSpec(state.aiDebug && state.aiDebug.cachedSpec);
      renderDeck();
      connectWs();
    }
  }

  document.getElementById("btnToggleMode").addEventListener("click", () => {
    fullDeck = !fullDeck;
    document.getElementById("stage").classList.toggle("full-deck", fullDeck);
    document.getElementById("btnToggleMode").textContent = fullDeck ? "⊟ Thu gọn về Deck" : "⊞ Mở Full Deck";
  });
  document.getElementById("btnFullscreen").addEventListener("click", () => {
    if (!document.fullscreenElement) document.documentElement.requestFullscreen().catch(() => {});
    else document.exitFullscreen().catch(() => {});
  });
  document.getElementById("btnPomoToggle").addEventListener("click", () => {
    pomoRunning = !pomoRunning;
    renderPomo();
  });
  document.getElementById("btnPomoReset").addEventListener("click", () => {
    pomoRunning = false;
    pomoSec = 25 * 60;
    renderPomo();
  });

  init();
})();
