let currentState = null;
let activeUiTheme = localStorage.getItem("deskdeck_studio_theme") || "forest_light";

const SECTION_META = {
  overview: { emoji: "🌲", title: "Forest", desc: "Trung tâm cấu hình hợp nhất — mọi thay đổi tự động đồng bộ 2 chiều với điện thoại." },
  deck: { emoji: "🎛️", title: "Custom Deck & Nút", desc: "Kéo-thả chen chúc trực tiếp • Bấm ô để thêm/sửa bằng Windows System API." },
  ai: { emoji: "✨", title: "Ảnh nền & AI Theme", desc: "Chạm thẻ để đổi nguồn ảnh nền, bố cục & bảng màu ngay lập tức." },
  themes: { emoji: "🎨", title: "Giao diện Studio", desc: "Đổi màu riêng cho Studio trên PC — giữ nguyên màu viền nút macro." },
  security: { emoji: "🔒", title: "Thiết bị & Bảo mật", desc: "Mã PIN xoay tua 5 phút và danh sách điện thoại đã tin tưởng (Trusted Devices)." },
  extension: { emoji: "🧩", title: "Browser Extension", desc: "Kết nối DeskDeck Tab Bridge để focus tab YouTube, Facebook, Zalo đang mở." },
};

const WP_SOURCES = [
  { id: "windows_pc", icon: "🖥️", title: "Windows / WE", sub: "Ảnh nền PC hiện tại" },
  { id: "bing_daily", icon: "🌄", title: "Ảnh Bing Daily", sub: "Ảnh đẹp mỗi ngày" },
  { id: "anime_online", icon: "🎌", title: "Ảnh Anime", sub: "Wallhaven 16:9 SFW" },
];
const ANIME_INTERVALS = [
  { m: 30, label: "30 phút" },
  { m: 60, label: "1 tiếng" },
  { m: 300, label: "5 tiếng" },
  { m: 600, label: "10 tiếng" },
  { m: 1440, label: "1 ngày" },
];
const LAYOUT_CARDS = [
  { id: "cluster_right_clock_left", icon: "◧", title: "Cụm Phải • Đồng hồ Trái" },
  { id: "cluster_left_clock_right", icon: "◨", title: "Cụm Trái • Đồng hồ Phải" },
  { id: "cluster_bottom_right_clock_top_left", icon: "◿", title: "Góc Dưới Phải" },
  { id: "cluster_bottom_left_clock_top_right", icon: "◺", title: "Góc Dưới Trái" },
];
const FONT_CHIPS = [
  { id: "sans", label: "Sans (Hiện đại)" },
  { id: "serif", label: "Serif (Editorial)" },
  { id: "mono", label: "Mono (Kỹ thuật)" },
];
const STARTUP_MODES = [
  { id: "studio", icon: "🌲", title: "Launch Studio", sub: "Mở giao diện khi bật app" },
  { id: "tray_only", icon: "🔕", title: "Launch System Tray", sub: "Chạy ngầm nhẹ máy" },
];

function showToast(msg) {
  const el = document.getElementById("toast");
  el.textContent = msg;
  el.classList.add("show");
  setTimeout(() => el.classList.remove("show"), 2400);
}
window.StudioToast = showToast;

function applyStudioTheme(themeId, themeObj) {
  activeUiTheme = themeId;
  localStorage.setItem("deskdeck_studio_theme", themeId);
  document.documentElement.setAttribute("data-theme", themeId);
  const root = document.documentElement.style;
  if (themeId === "forest_light") {
    ["--page-bg", "--sidebar-bg", "--surface", "--border", "--text", "--accent"].forEach((k) =>
      root.removeProperty(k)
    );
  } else if (themeObj) {
    root.setProperty("--page-bg", themeObj.bg);
    root.setProperty("--sidebar-bg", themeObj.surface);
    root.setProperty("--surface", themeObj.surface);
    root.setProperty("--border", themeObj.border);
    root.setProperty("--text", themeObj.textPrimary);
    root.setProperty("--accent", themeObj.accent);
  }
  document.querySelectorAll("#studioThemeGrid .choice-card").forEach((b) => {
    b.classList.toggle("active", b.dataset.themeId === themeId);
  });
}

function makeCell(text) {
  const td = document.createElement("td");
  td.textContent = text;
  return td;
}

function renderLogs() {}

function renderStudioThemeTab(themes) {
  const grid = document.getElementById("studioThemeGrid");
  if (!grid || grid.childElementCount > 0) return;
  const list = [{ id: "forest_light", name: "Forest (Light)", accent: "#2e7d32" }, ...(themes || [])];
  for (const t of list) {
    const card = document.createElement("button");
    card.type = "button";
    card.className = "choice-card" + (activeUiTheme === t.id ? " active" : "");
    card.dataset.themeId = t.id;
    const dot = document.createElement("span");
    dot.className = "theme-dot";
    dot.style.background = t.accent || "#52b788";
    const title = document.createElement("span");
    title.className = "cc-title";
    title.textContent = t.name;
    card.appendChild(dot);
    card.appendChild(title);
    card.addEventListener("click", () => applyStudioTheme(t.id, t));
    grid.appendChild(card);
  }
  const activeObj = list.find((x) => x.id === activeUiTheme);
  if (activeObj) applyStudioTheme(activeUiTheme, activeObj);
}

function renderWallpaperAndAiCards(state) {
  const wpCfg = state.wallpaperConfig || { source: "windows_pc", animeIntervalMinutes: 60, bingIndex: 0 };
  const wpRow = document.getElementById("wpSourceCards");
  wpRow.textContent = "";
  for (const s of WP_SOURCES) {
    const c = document.createElement("button");
    c.type = "button";
    c.className = "choice-card" + (wpCfg.source === s.id ? " active" : "");
    c.innerHTML = "";
    const ic = document.createElement("span");
    ic.className = "cc-icon";
    ic.textContent = s.icon;
    const t = document.createElement("span");
    t.className = "cc-title";
    t.textContent = s.title;
    const sub = document.createElement("span");
    sub.className = "cc-sub";
    sub.textContent = s.sub;
    c.appendChild(ic);
    c.appendChild(t);
    c.appendChild(sub);
    c.addEventListener("click", () => updateWallpaperSource({ source: s.id }));
    wpRow.appendChild(c);
  }

  document.getElementById("wpAnimeRow").style.display = wpCfg.source === "anime_online" ? "block" : "none";
  document.getElementById("wpBingRow").style.display = wpCfg.source === "bing_daily" ? "block" : "none";

  const animeRow = document.getElementById("wpAnimeChips");
  animeRow.textContent = "";
  for (const it of ANIME_INTERVALS) {
    const b = document.createElement("button");
    b.type = "button";
    b.className = "preset-chip" + (Number(wpCfg.animeIntervalMinutes) === it.m ? " active" : "");
    b.textContent = it.label;
    b.addEventListener("click", () => updateWallpaperSource({ source: "anime_online", animeIntervalMinutes: it.m }));
    animeRow.appendChild(b);
  }

  const spec = (state.aiDebug && state.aiDebug.cachedSpec) || {};
  const thRow = document.getElementById("ovThemeCards");
  thRow.textContent = "";
  for (const t of state.themes || []) {
    const c = document.createElement("button");
    c.type = "button";
    c.className = "choice-card" + (spec.themeId === t.id ? " active" : "");
    const dot = document.createElement("span");
    dot.className = "theme-dot";
    dot.style.background = t.accent || "#38bdf8";
    const title = document.createElement("span");
    title.className = "cc-title";
    title.textContent = t.name;
    c.appendChild(dot);
    c.appendChild(title);
    c.addEventListener("click", () => applyManualOverride({ themeId: t.id }));
    thRow.appendChild(c);
  }

  const layRow = document.getElementById("ovLayoutCards");
  layRow.textContent = "";
  for (const l of LAYOUT_CARDS) {
    const c = document.createElement("button");
    c.type = "button";
    c.className = "choice-card" + (spec.layoutPreset === l.id ? " active" : "");
    const ic = document.createElement("span");
    ic.className = "cc-icon";
    ic.textContent = l.icon;
    const title = document.createElement("span");
    title.className = "cc-title";
    title.textContent = l.title;
    c.appendChild(ic);
    c.appendChild(title);
    c.addEventListener("click", () => applyManualOverride({ layoutPreset: l.id }));
    layRow.appendChild(c);
  }

  const fontRow = document.getElementById("ovFontChips");
  fontRow.textContent = "";
  for (const f of FONT_CHIPS) {
    const b = document.createElement("button");
    b.type = "button";
    b.className = "preset-chip" + ((spec.fontStyle || "sans") === f.id ? " active" : "");
    b.textContent = f.label;
    b.addEventListener("click", () => applyManualOverride({ fontStyle: f.id }));
    fontRow.appendChild(b);
  }

  const scrimInp = document.getElementById("ovScrim");
  if (document.activeElement !== scrimInp && spec.scrimOpacity != null) {
    scrimInp.value = String(spec.scrimOpacity);
    document.getElementById("ovScrimLabel").textContent = Number(spec.scrimOpacity).toFixed(2);
  }
  const pomoChk = document.getElementById("ovPomo");
  if (spec.showPomodoro != null) pomoChk.checked = Boolean(spec.showPomodoro);
}

function renderTrustedDevices(devices) {
  const tbody = document.getElementById("trustedDevicesBody");
  if (!tbody) return;
  tbody.textContent = "";
  if (!devices.length) {
    const tr = document.createElement("tr");
    const td = makeCell("Chưa có thiết bị nào ghép đôi.");
    td.colSpan = 5;
    tr.appendChild(td);
    tbody.appendChild(tr);
    return;
  }
  for (const d of devices) {
    const tr = document.createElement("tr");
    tr.appendChild(makeCell(d.name || d.deviceId));
    tr.appendChild(makeCell(d.lastIp || "—"));
    tr.appendChild(makeCell(d.createdAt || "—"));
    tr.appendChild(makeCell(d.lastSeenAt || "—"));
    const actTd = document.createElement("td");
    const btn = document.createElement("button");
    btn.className = "btn-danger";
    btn.style.padding = "4px 10px";
    btn.style.fontSize = "11.5px";
    btn.textContent = "Thu hồi";
    btn.addEventListener("click", async () => {
      const res = await fetch(`/api/v1/studio/devices/${encodeURIComponent(d.deviceId)}`, { method: "DELETE" });
      if (res.ok) {
        showToast(`Đã thu hồi quyền của ${d.name}`);
        await fetchStudioState();
      }
    });
    actTd.appendChild(btn);
    tr.appendChild(actTd);
    tbody.appendChild(tr);
  }
}

function renderState(state) {
  currentState = state;
  document.getElementById("pollStatus").textContent = "● Auto-Sync 2 chiều";
  document.getElementById("hostSubtitle").textContent = `${state.hostName} • :8765`;
  document.getElementById("pillMobile").textContent = `Mobile: ${state.clientsCount}`;
  const pillExt = document.getElementById("pillExt");
  pillExt.textContent = state.extensionConnected ? "Extension: ON" : "Extension: OFF";
  pillExt.className = "pill " + (state.extensionConnected ? "pill-green" : "pill-gray");

  const pinInfo = state.pinInfo || { pin: state.pin, expiresInSeconds: 0 };
  document.getElementById("pillPin").textContent = `PIN: ${pinInfo.pin}`;
  document.getElementById("secPinVal").textContent = pinInfo.pin || "------";
  const mins = Math.floor((pinInfo.expiresInSeconds || 0) / 60);
  const secs = (pinInfo.expiresInSeconds || 0) % 60;
  document.getElementById("secPinCountdown").textContent = `${mins}p ${String(secs).padStart(2, "0")}s`;

  const devices = state.trustedDevices || [];
  document.getElementById("coDevices").textContent = `${devices.length} thiết bị`;
  document.getElementById("secDevCount").textContent = `${devices.length} thiết bị`;
  renderTrustedDevices(devices);
  renderStudioThemeTab(state.themes);
  renderWallpaperAndAiCards(state);
  renderAppSettings(state.appSettings || { startupMode: "studio", launchAtLogin: false });

  const ai = state.aiDebug || {};
  const spec = ai.cachedSpec || {};
  const wpCfg = state.wallpaperConfig || {};
  const srcLabel =
    ai.source === "gemini" ? "Gemini Vision AI" : ai.source === "manual" ? "Studio Override" : ai.source === "local" ? "Local Pillow" : "Chưa phân tích";

  document.getElementById("coHost").textContent = `${state.hostName} (${state.clientsCount} thiết bị)`;
  document.getElementById("coAi").textContent = `${spec.themeName || "—"} (${srcLabel})`;
  const buttons = (state.deck && state.deck.buttons) || [];
  document.getElementById("coButtons").textContent = `${buttons.length} mục`;

  document.getElementById("overviewAiSummary").textContent =
    `Nguồn: ${wpCfg.source || "windows_pc"} • Model: ${ai.selectedModel || "—"} • Bố cục: ${spec.layoutPreset || "—"} • ${ai.latencyMs || 0}ms`;
  document.getElementById("aiSourceVal").textContent = srcLabel;
  document.getElementById("aiModelVal").textContent = ai.selectedModel || "—";
  document.getElementById("aiLatencyVal").textContent = `${ai.latencyMs || 0}ms • Key: ${ai.hasApiKey ? "OK (.env)" : "Thiếu .env"}`;
  document.getElementById("aiTimeVal").textContent = ai.timestamp || "—";
  document.getElementById("aiRawJson").textContent = JSON.stringify(ai.rawAiResponse || spec || {}, null, 2);

  const attBody = document.getElementById("aiAttemptsBody");
  attBody.textContent = "";
  for (const a of ai.attempts || []) {
    const tr = document.createElement("tr");
    tr.appendChild(makeCell(a.model || ""));
    tr.appendChild(makeCell(String(a.status || 0)));
    tr.appendChild(makeCell(a.error || "OK"));
    attBody.appendChild(tr);
  }

  document.getElementById("extStatusText").textContent = state.extensionConnected
    ? `● Đã kết nối (${state.extensionCount} trình duyệt)`
    : "○ Chưa kết nối — hãy cài Extension và dán Token bên dưới";
  document.getElementById("tokenField").value = state.token || "";

  if (window.DeckStudioEditor) window.DeckStudioEditor.syncFromState(state);

  const etagKey = `${ai.wallpaperEtag || "0"}_${wpCfg.source || ""}_${wpCfg.bingIndex || 0}`;
  const coverImg = document.getElementById("coverImg");
  if (coverImg.dataset.etag !== etagKey) {
    coverImg.dataset.etag = etagKey;
    const wpUrl = `/api/v1/studio/wallpaper?t=${encodeURIComponent(etagKey)}`;
    coverImg.src = wpUrl;
    document.getElementById("overviewWpImg").src = wpUrl;
  }
}

function renderAppSettings(appCfg) {
  const row = document.getElementById("appStartupCards");
  if (!row) return;
  row.textContent = "";
  for (const m of STARTUP_MODES) {
    const c = document.createElement("button");
    c.type = "button";
    c.className = "choice-card" + (appCfg.startupMode === m.id ? " active" : "");
    const ic = document.createElement("span");
    ic.className = "cc-icon";
    ic.textContent = m.icon;
    const t = document.createElement("span");
    t.className = "cc-title";
    t.textContent = m.title;
    const sub = document.createElement("span");
    sub.className = "cc-sub";
    sub.textContent = m.sub;
    c.appendChild(ic);
    c.appendChild(t);
    c.appendChild(sub);
    c.addEventListener("click", () => saveAppSettings({ startupMode: m.id }));
    row.appendChild(c);
  }
  const chkMini = document.getElementById("chkLaunchMiniDeck");
  if (chkMini) chkMini.checked = Boolean(appCfg.launchMiniDeckOnStart);
  const chk = document.getElementById("chkLaunchAtLogin");
  if (chk) chk.checked = Boolean(appCfg.launchAtLogin);
}

async function saveAppSettings(patch) {
  const res = await fetch("/api/v1/studio/settings/app", {
    method: "PUT",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(patch),
  });
  if (res.ok) {
    showToast("Đã lưu chế độ ứng dụng Windows!");
    await fetchStudioState();
  }
}

async function saveGeminiKey() {
  const inp = document.getElementById("geminiKeyInput");
  const key = inp.value.trim();
  showToast("Đang lưu Gemini API Key & phân tích lại...");
  const res = await fetch("/api/v1/studio/settings/gemini-key", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ apiKey: key }),
  });
  if (res.ok) {
    inp.value = "";
    const data = await res.json();
    showToast(data.hasApiKey ? `Đã lưu Key & chạy ${data.aiDebug.selectedModel}!` : "Đã xóa API Key.");
    await fetchStudioState();
  }
}

async function fetchStudioState() {
  try {
    const res = await fetch("/api/v1/studio/state", { cache: "no-store" });
    if (res.ok) renderState(await res.json());
  } catch {
    document.getElementById("pollStatus").textContent = "○ Mất kết nối Host";
  }
}
window.StudioFetchState = fetchStudioState;

async function updateWallpaperSource(patch) {
  const cur = (currentState && currentState.wallpaperConfig) || {};
  const payload = {
    source: patch.source || cur.source || "windows_pc",
    animeIntervalMinutes: patch.animeIntervalMinutes || cur.animeIntervalMinutes || 60,
    bingIndex: patch.bingIndex != null ? patch.bingIndex : (cur.bingIndex || 0),
  };
  showToast("Đang tải ảnh nền & phân tích bằng Gemini...");
  const res = await fetch("/api/v1/studio/wallpaper/source", {
    method: "PUT",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(payload),
  });
  if (res.ok) {
    const data = await res.json();
    document.getElementById("coverImg").dataset.etag = "";
    await fetchStudioState();
    showToast(`Đã áp dụng: ${data.spec.wallpaperSource} (${data.spec.themeName})`);
  }
}

async function triggerGeminiRefresh() {
  showToast("Đang chạy Gemini Vision...");
  const res = await fetch("/api/v1/studio/ai/refresh", { method: "POST" });
  if (res.ok) {
    const data = await res.json();
    showToast(`Xong: ${data.spec.themeName} (${data.aiDebug.selectedModel})`);
    await fetchStudioState();
  }
}

async function applyManualOverride(patch) {
  const res = await fetch("/api/v1/studio/ai/override", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(patch),
  });
  if (res.ok) {
    showToast("Đã tự động áp dụng xuống Mobile!");
    await fetchStudioState();
  }
}

document.querySelectorAll(".nav-item").forEach((btn) => {
  btn.addEventListener("click", () => {
    const sec = btn.dataset.section;
    document.querySelectorAll(".nav-item").forEach((x) => x.classList.remove("active"));
    btn.classList.add("active");
    document.querySelectorAll(".section").forEach((s) => s.classList.remove("active"));
    document.getElementById(`sec-${sec}`).classList.add("active");
    const meta = SECTION_META[sec];
    document.getElementById("crumbSection").textContent = meta.title;
    document.getElementById("pageEmoji").textContent = meta.emoji;
    document.getElementById("pageTitle").textContent = meta.title;
    document.getElementById("pageDesc").textContent = meta.desc;
    const pane = document.querySelector(".main-pane");
    if (pane) pane.scrollTop = 0;
  });
});

document.getElementById("ovScrim").addEventListener("change", (e) => {
  const v = Number(e.target.value);
  document.getElementById("ovScrimLabel").textContent = v.toFixed(2);
  applyManualOverride({ scrimOpacity: v });
});
document.getElementById("ovPomo").addEventListener("change", (e) => {
  applyManualOverride({ showPomodoro: e.target.checked });
});
document.getElementById("btnRotatePin").addEventListener("click", async () => {
  const res = await fetch("/api/v1/studio/auth/rotate-pin", { method: "POST" });
  if (res.ok) {
    const data = await res.json();
    showToast(`Đã đổi mã PIN mới: ${data.pinInfo.pin}`);
    await fetchStudioState();
  }
});
document.getElementById("btnQuickGemini").addEventListener("click", triggerGeminiRefresh);
document.getElementById("btnRunGemini").addEventListener("click", triggerGeminiRefresh);
document.getElementById("btnSaveGeminiKey").addEventListener("click", saveGeminiKey);
document.getElementById("chkLaunchMiniDeck").addEventListener("change", (e) => {
  saveAppSettings({ launchMiniDeckOnStart: e.target.checked });
});
document.getElementById("chkLaunchAtLogin").addEventListener("change", (e) => {
  saveAppSettings({ launchAtLogin: e.target.checked });
});
document.getElementById("btnCycleBing").addEventListener("click", () => {
  const nextIdx = (((currentState && currentState.wallpaperConfig && currentState.wallpaperConfig.bingIndex) || 0) + 1) % 6;
  updateWallpaperSource({ source: "bing_daily", bingIndex: nextIdx });
});
document.getElementById("btnToggleToken").addEventListener("click", () => {
  const inp = document.getElementById("tokenField");
  inp.type = inp.type === "password" ? "text" : "password";
});
document.getElementById("btnCopyToken").addEventListener("click", async () => {
  const val = document.getElementById("tokenField").value;
  if (!val) return;
  await navigator.clipboard.writeText(val);
  showToast("Đã copy Host Token!");
});

if (window.DeckStudioEditor) window.DeckStudioEditor.init();
fetchStudioState();
setInterval(fetchStudioState, 3000);
