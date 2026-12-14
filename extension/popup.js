const statusBox = document.getElementById("statusBox");
const portInput = document.getElementById("portInput");
const tokenInput = document.getElementById("tokenInput");
const saveBtn = document.getElementById("saveBtn");

function renderStatus(resp) {
  if (resp && resp.connected) {
    statusBox.className = "status ok";
    statusBox.textContent = "● Đã kết nối DeskDeck Host";
  } else {
    statusBox.className = "status off";
    statusBox.textContent =
      "○ Chưa kết nối" + (resp && resp.lastError ? ` (${resp.lastError})` : "");
  }
}

async function init() {
  const data = await chrome.storage.local.get(["hostPort", "token"]);
  portInput.value = data.hostPort || 8765;
  tokenInput.value = data.token || "";
  chrome.runtime.sendMessage({ type: "get_status" }, renderStatus);
}

saveBtn.addEventListener("click", async () => {
  await chrome.storage.local.set({
    hostPort: Number(portInput.value) || 8765,
    token: tokenInput.value.trim(),
  });
  chrome.runtime.sendMessage({ type: "reconnect" }, () => {
    setTimeout(() => {
      chrome.runtime.sendMessage({ type: "get_status" }, renderStatus);
    }, 600);
  });
});

init();
