const DEFAULT_PORT = 8765;
let ws = null;
let connected = false;
let lastError = "";
let reconnectTimer = null;

function normalizeHost(rawUrl) {
  try {
    return new URL(rawUrl).hostname.toLowerCase().replace(/^www\./, "");
  } catch {
    return "";
  }
}

async function loadConfig() {
  const data = await chrome.storage.local.get(["hostPort", "token"]);
  return {
    port: Number(data.hostPort) || DEFAULT_PORT,
    token: (data.token || "").trim(),
  };
}

function updateBadge() {
  chrome.action.setBadgeText({ text: connected ? "ON" : "" });
  chrome.action.setBadgeBackgroundColor({
    color: connected ? "#2E7D32" : "#9CA3AF",
  });
}

async function handleFocusOrOpen(requestId, targetUrl) {
  const targetHost = normalizeHost(targetUrl);
  if (!targetHost) {
    return { type: "focus_result", requestId, ok: false, error: "Invalid URL" };
  }
  const tabs = await chrome.tabs.query({});
  let match = tabs.find(
    (t) => t.url && t.url.toLowerCase().startsWith(targetUrl.toLowerCase())
  );
  if (!match) {
    match = tabs.find((t) => t.url && normalizeHost(t.url) === targetHost);
  }
  if (match && match.id != null) {
    await chrome.tabs.update(match.id, { active: true });
    if (match.windowId != null) {
      await chrome.windows.update(match.windowId, { focused: true });
    }
    return { type: "focus_result", requestId, ok: true, action: "focused" };
  }
  const created = await chrome.tabs.create({ url: targetUrl, active: true });
  if (created.windowId != null) {
    await chrome.windows.update(created.windowId, { focused: true });
  }
  return { type: "focus_result", requestId, ok: true, action: "opened" };
}

async function connect() {
  if (ws && (ws.readyState === WebSocket.OPEN || ws.readyState === WebSocket.CONNECTING)) {
    return;
  }
  const { port, token } = await loadConfig();
  if (!token) {
    connected = false;
    lastError = "Chưa nhập Host Token";
    updateBadge();
    return;
  }

  try {
    ws = new WebSocket(`ws://127.0.0.1:${port}/ws/extension`);
  } catch (err) {
    connected = false;
    lastError = String(err);
    updateBadge();
    return;
  }

  ws.onopen = () => {
    lastError = "";
    ws.send(JSON.stringify({ type: "auth", token }));
  };

  ws.onmessage = async (event) => {
    try {
      const msg = JSON.parse(event.data);
      if (msg.type === "welcome") {
        connected = true;
        lastError = "";
        updateBadge();
      } else if (msg.type === "error") {
        connected = false;
        lastError = msg.code || "Auth error";
        updateBadge();
      } else if (msg.type === "focus_or_open" && msg.url) {
        const res = await handleFocusOrOpen(msg.requestId || "", msg.url);
        if (ws && ws.readyState === WebSocket.OPEN) {
          ws.send(JSON.stringify(res));
        }
      }
    } catch {
      // Ignore malformed payloads
    }
  };

  ws.onclose = () => {
    connected = false;
    ws = null;
    updateBadge();
    scheduleReconnect();
  };

  ws.onerror = () => {
    lastError = "Không kết nối được Host (127.0.0.1)";
    connected = false;
    updateBadge();
  };
}

function scheduleReconnect() {
  if (reconnectTimer) clearTimeout(reconnectTimer);
  reconnectTimer = setTimeout(() => {
    connect();
  }, 4000);
}

chrome.runtime.onInstalled.addListener(() => {
  chrome.alarms.create("deskdeck-keepalive", { periodInMinutes: 0.4 });
  connect();
});

chrome.runtime.onStartup.addListener(() => {
  chrome.alarms.create("deskdeck-keepalive", { periodInMinutes: 0.4 });
  connect();
});

chrome.alarms.onAlarm.addListener((alarm) => {
  if (alarm.name !== "deskdeck-keepalive") return;
  if (ws && ws.readyState === WebSocket.OPEN) {
    ws.send(JSON.stringify({ type: "ping" }));
  } else {
    connect();
  }
});

chrome.runtime.onMessage.addListener((msg, _sender, sendResponse) => {
  if (msg.type === "get_status") {
    sendResponse({ connected, lastError });
    return false;
  }
  if (msg.type === "reconnect") {
    if (ws) {
      try { ws.close(); } catch {}
      ws = null;
    }
    connect().then(() => sendResponse({ ok: true }));
    return true;
  }
  return false;
});

connect();
