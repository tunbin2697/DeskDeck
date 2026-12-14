(function () {
  let draftButtons = [];
  let actionCatalog = [];
  let hostStickers = [];
  let activeIconTab = "material";
  let activeCategory = "Âm thanh";
  let selectedActionKey = "volume_up";
  let gridCols = 5;
  let gridRows = 5;
  let selectedId = null;
  let targetCol = 0;
  let targetRow = 0;
  let draggingId = null;

  const PRESET_COLORS = [
    "#3B82F6", "#10B981", "#F59E0B", "#EF4444",
    "#8B5CF6", "#EC4899", "#06B6D4", "#64748B",
  ];
  const ICON_ITEMS = [
    { key: "volume_up", glyph: "🔊", title: "Loa to" },
    { key: "volume_down", glyph: "🔉", title: "Loa nhỏ" },
    { key: "volume_off", glyph: "🔇", title: "Tắt tiếng" },
    { key: "play_arrow", glyph: "▶️", title: "Play/Pause" },
    { key: "skip_next", glyph: "⏭️", title: "Bài sau" },
    { key: "skip_previous", glyph: "⏮️", title: "Bài trước" },
    { key: "speed", glyph: "☀️", title: "Độ sáng" },
    { key: "music_note", glyph: "🎵", title: "Nhạc" },
    { key: "terminal", glyph: "💻", title: "Terminal" },
    { key: "code", glyph: "⌨️", title: "Code/Hotkey" },
    { key: "public", glyph: "🌐", title: "Web" },
    { key: "folder", glyph: "📁", title: "Files" },
    { key: "edit_note", glyph: "📝", title: "Notepad" },
    { key: "calculate", glyph: "🧮", title: "Máy tính" },
    { key: "lock", glyph: "🔒", title: "Khóa/Ngủ" },
    { key: "screenshot", glyph: "📷", title: "Chụp ảnh" },
    { key: "apps", glyph: "🎛️", title: "Hệ thống" },
  ];
  const SLIDER_SIZES = [
    { label: "2×1 Ngang", cs: 2, rs: 1 },
    { label: "3×1 Dài", cs: 3, rs: 1 },
    { label: "1×2 Dọc", cs: 1, rs: 2 },
    { label: "1×3 Dọc dài", cs: 1, rs: 3 },
  ];

  function el(id) {
    return document.getElementById(id);
  }

  function iconGlyph(key) {
    const found = ICON_ITEMS.find((i) => i.key === key);
    return found ? found.glyph : "🎛️";
  }

  function findCatalogEntry(key) {
    return actionCatalog.find((a) => a.action === key) || null;
  }

  function buttonToCatalogKey(btn) {
    if (!btn) return "volume_up";
    if (btn.kind === "slider") {
      if (btn.sliderKind === "monitor_brightness") return "slider_monitor_brightness";
      if (btn.sliderKind === "app_volume") return "slider_app_volume";
      return "slider_master_volume";
    }
    return btn.action || "launch_app";
  }

  function suggestShortLabel(entry) {
    if (!entry) return "";
    const map = {
      volume_up: "Tăng âm +5%",
      volume_down: "Giảm âm -5%",
      volume_set: "Âm lượng 70%",
      volume_mute: "Mute / Unmute",
      mic_mute: "Tắt / Bật Mic",
      slider_master_volume: "Âm lượng PC",
      slider_app_volume: "Âm lượng App",
      brightness_set: "Độ sáng 60%",
      slider_monitor_brightness: "Độ sáng PC",
      screenshot: "Chụp màn hình",
      lock_screen: "Khóa PC",
      sleep_pc: "Ngủ (Sleep)",
      media_play_pause: "Play / Pause",
      media_next: "Bài kế tiếp",
      media_prev: "Bài trước",
      show_desktop: "Hiện Desktop",
      window_switch: "Đổi cửa sổ",
      window_close: "Đóng cửa sổ",
      desktop_prev: "Desktop trái",
      desktop_next: "Desktop phải",
      hotkey: "Phím tắt",
      launch_app: "Mở ứng dụng",
      open_url: "Mở trang Web",
    };
    return map[entry.action] || entry.label;
  }

  function renderStaticPickers() {
    const sizeStrip = el("edGridSizeChips");
    if (sizeStrip && sizeStrip.childElementCount === 0) {
      for (const opt of [{ r: 3, label: "Khung 5×3 (Chuẩn)" }, { r: 5, label: "Khung 5×5 (Macro)" }]) {
        const b = document.createElement("button");
        b.type = "button";
        b.className = "preset-chip" + (gridRows === opt.r ? " active" : "");
        b.textContent = opt.label;
        b.dataset.rows = String(opt.r);
        b.addEventListener("click", () => {
          gridRows = opt.r;
          sizeStrip.querySelectorAll(".preset-chip").forEach((c) => {
            c.classList.toggle("active", Number(c.dataset.rows) === gridRows);
          });
          renderGrid();
        });
        sizeStrip.appendChild(b);
      }
    }

    const swatchRow = el("edColorSwatches");
    if (swatchRow && swatchRow.childElementCount === 0) {
      for (const hex of PRESET_COLORS) {
        const dot = document.createElement("button");
        dot.type = "button";
        dot.className = "color-swatch";
        dot.style.background = hex;
        dot.title = hex;
        dot.addEventListener("click", () => {
          el("edColor").value = hex;
        });
        swatchRow.appendChild(dot);
      }
    }

    const iconGrid = el("edIconGrid");
    if (iconGrid) {
      renderIconPicker();
    }

    const sliderSizes = el("edSliderSizeChips");
    if (sliderSizes && sliderSizes.childElementCount === 0) {
      for (const sz of SLIDER_SIZES) {
        const chip = document.createElement("button");
        chip.type = "button";
        chip.className = "preset-chip";
        chip.textContent = sz.label;
        chip.dataset.cs = String(sz.cs);
        chip.dataset.rs = String(sz.rs);
        chip.addEventListener("click", () => {
          el("edColSpan").value = String(sz.cs);
          el("edRowSpan").value = String(sz.rs);
          highlightSizeChip();
          renderGrid();
        });
        sliderSizes.appendChild(chip);
      }
    }

    const monChips = el("edMonitorChips");
    if (monChips && monChips.childElementCount === 0) {
      for (const idx of [0, 1, 2]) {
        const c = document.createElement("button");
        c.type = "button";
        c.className = "preset-chip";
        c.textContent = idx === 0 ? "Màn hình chính (0)" : `Màn hình ${idx}`;
        c.dataset.mon = String(idx);
        c.addEventListener("click", () => {
          el("edMonitor").value = String(idx);
          monChips.querySelectorAll(".preset-chip").forEach((x) => {
            x.classList.toggle("active", x.dataset.mon === String(idx));
          });
        });
        monChips.appendChild(c);
      }
    }
  }

  function renderIconPicker() {
    const tabRow = el("edIconSourceTabs");
    if (tabRow) {
      tabRow.textContent = "";
      const tabs = [
        { id: "material", label: "Material Icons" },
        { id: "host_asset", label: `Stickers (${hostStickers.length})` },
      ];
      for (const t of tabs) {
        const b = document.createElement("button");
        b.type = "button";
        b.className = "preset-chip" + (activeIconTab === t.id ? " active" : "");
        b.textContent = t.label;
        b.disabled = t.id === "host_asset" && hostStickers.length === 0;
        b.addEventListener("click", () => {
          activeIconTab = t.id;
          renderIconPicker();
        });
        tabRow.appendChild(b);
      }
    }

    const grid = el("edIconGrid");
    if (!grid) return;
    grid.textContent = "";
    const curIcon = el("edIcon").value;
    const curType = el("edIconType") ? el("edIconType").value : "material";

    if (activeIconTab === "host_asset" && hostStickers.length > 0) {
      for (const name of hostStickers) {
        const b = document.createElement("button");
        b.type = "button";
        b.className = "icon-btn" + (curType === "host_asset" && curIcon === name ? " active" : "");
        b.title = name;
        const img = document.createElement("img");
        img.src = `/api/v1/studio/icons/${encodeURIComponent(name)}`;
        img.alt = name;
        b.appendChild(img);
        b.addEventListener("click", () => {
          el("edIcon").value = name;
          if (el("edIconType")) el("edIconType").value = "host_asset";
          renderIconPicker();
        });
        grid.appendChild(b);
      }
      return;
    }

    for (const ic of ICON_ITEMS) {
      const b = document.createElement("button");
      b.type = "button";
      b.className = "icon-btn" + (curType !== "host_asset" && curIcon === ic.key ? " active" : "");
      b.dataset.icon = ic.key;
      b.title = ic.title;
      b.textContent = ic.glyph;
      b.addEventListener("click", () => {
        el("edIcon").value = ic.key;
        if (el("edIconType")) el("edIconType").value = "material";
        renderIconPicker();
      });
      grid.appendChild(b);
    }
  }

  function highlightSelectedIcon() {
    renderIconPicker();
  }

  function highlightSizeChip() {
    const cs = el("edColSpan").value;
    const rs = el("edRowSpan").value;
    document.querySelectorAll("#edSliderSizeChips .preset-chip").forEach((c) => {
      c.classList.toggle("active", c.dataset.cs === cs && c.dataset.rs === rs);
    });
  }

  function renderCategoryAndActions() {
    const categories = [];
    for (const a of actionCatalog) {
      const cat = a.category || "Khác";
      if (!categories.includes(cat)) categories.push(cat);
    }
    if (categories.length && !categories.includes(activeCategory)) {
      activeCategory = categories[0];
    }

    const tabRow = el("edCategoryTabs");
    tabRow.textContent = "";
    for (const cat of categories) {
      const b = document.createElement("button");
      b.type = "button";
      b.className = "preset-chip" + (cat === activeCategory ? " active" : "");
      b.textContent = cat;
      b.addEventListener("click", () => {
        activeCategory = cat;
        renderCategoryAndActions();
      });
      tabRow.appendChild(b);
    }

    const cardRow = el("edActionCards");
    cardRow.textContent = "";
    const filtered = actionCatalog.filter((a) => (a.category || "Khác") === activeCategory);
    for (const a of filtered) {
      const card = document.createElement("button");
      card.type = "button";
      card.className = "choice-card" + (a.action === selectedActionKey ? " active" : "");
      const ic = document.createElement("span");
      ic.className = "cc-icon";
      ic.textContent = iconGlyph(a.defaultIcon);
      const title = document.createElement("span");
      title.className = "cc-title";
      title.textContent = a.label;
      const sub = document.createElement("span");
      sub.className = "cc-sub";
      sub.textContent = a.kind === "slider" ? "Thanh trượt" : "Nút bấm";
      card.appendChild(ic);
      card.appendChild(title);
      card.appendChild(sub);
      card.addEventListener("click", () => {
        selectedActionKey = a.action;
        syncDynamicParams(true);
        renderCategoryAndActions();
        renderGrid();
      });
      cardRow.appendChild(card);
    }
  }

  function syncDynamicParams(applyDefaults) {
    const entry = findCatalogEntry(selectedActionKey);
    const isSlider = entry && entry.kind === "slider";
    const needsTarget = entry && entry.needsTarget;
    const hasStep = entry && entry.defaultStep !== null && entry.defaultStep !== undefined;
    const needsMonitor = entry && entry.needsMonitor;

    el("edTargetWrap").style.display = needsTarget ? "flex" : "none";
    if (needsTarget && entry.targetHint) el("edTarget").placeholder = entry.targetHint;

    el("edStepWrap").style.display = hasStep ? "flex" : "none";
    if (hasStep) {
      el("edStepLabel").textContent = entry.stepLabel || "Giá trị (%)";
      el("edStep").min = String(entry.stepMin ?? 0);
      el("edStep").max = String(entry.stepMax ?? 100);
      if (applyDefaults) el("edStep").value = String(entry.defaultStep);
      const quickSteps = entry.stepMax <= 50 ? [3, 5, 7, 10] : [25, 50, 70, 100];
      const qRow = el("edStepQuick");
      qRow.textContent = "";
      for (const v of quickSteps) {
        const b = document.createElement("button");
        b.type = "button";
        b.className = "preset-chip";
        b.textContent = `${v}%`;
        b.addEventListener("click", () => {
          el("edStep").value = String(v);
        });
        qRow.appendChild(b);
      }
    }

    el("edMonitorWrap").style.display = needsMonitor ? "flex" : "none";
    el("edSliderSizeWrap").style.display = isSlider ? "flex" : "none";

    if (applyDefaults && entry) {
      el("edLabel").value = suggestShortLabel(entry);
      if (entry.defaultIcon) el("edIcon").value = entry.defaultIcon;
      if (isSlider && Number(el("edColSpan").value) === 1 && Number(el("edRowSpan").value) === 1) {
        el("edColSpan").value = "2";
        el("edRowSpan").value = "1";
      }
    }
    highlightSelectedIcon();
    highlightSizeChip();
  }

  function loadFormForButton(btn) {
    selectedId = btn ? btn.id : null;
    targetCol = btn ? Math.max(0, btn.col) : targetCol;
    targetRow = btn ? Math.max(0, btn.row) : targetRow;
    selectedActionKey = buttonToCatalogKey(btn);
    const entry = findCatalogEntry(selectedActionKey);
    if (entry && entry.category) activeCategory = entry.category;

    el("edTitle").textContent = btn
      ? `Sửa: ${btn.label}`
      : `Thêm vào ô (Cột ${targetCol + 1}, Hàng ${targetRow + 1})`;
    el("edLabel").value = btn ? btn.label : "";
    el("edTarget").value = btn ? (btn.target || "") : "";
    el("edStep").value = String(btn && btn.step != null ? btn.step : 5);
    el("edMonitor").value = String(btn && btn.monitorIndex != null ? btn.monitorIndex : 0);
    el("edIcon").value = btn ? (btn.icon || "apps") : "apps";
    const iType = btn && btn.iconType === "host_asset" ? "host_asset" : "material";
    if (el("edIconType")) el("edIconType").value = iType;
    activeIconTab = iType;
    el("edColor").value = btn ? (btn.color || "#3B82F6") : "#3B82F6";
    el("edCol").value = String(targetCol);
    el("edRow").value = String(targetRow);
    el("edColSpan").value = String(btn ? (btn.colSpan || 1) : 1);
    el("edRowSpan").value = String(btn ? (btn.rowSpan || 1) : 1);
    el("btnDeleteItem").style.display = btn ? "inline-flex" : "none";
    renderCategoryAndActions();
    syncDynamicParams(!btn);
    renderGrid();
  }

  function reflowWithPinned(items, pinned) {
    const others = items.filter((x) => x.id !== pinned.id);
    const grid = Array.from({ length: gridRows }, () => Array(gridCols).fill(false));
    const pcs = pinned.kind === "slider" ? (pinned.colSpan || 1) : 1;
    const prs = pinned.kind === "slider" ? (pinned.rowSpan || 1) : 1;
    const pCol = Math.max(0, Math.min(gridCols - pcs, pinned.col));
    const pRow = Math.max(0, Math.min(gridRows - prs, pinned.row));
    const placedPinned = { ...pinned, col: pCol, row: pRow, colSpan: pcs, rowSpan: prs };

    for (let dr = 0; dr < prs; dr++) {
      for (let dc = 0; dc < pcs; dc++) grid[pRow + dr][pCol + dc] = true;
    }

    const canFit = (c, r, cs, rs) => {
      if (c < 0 || r < 0 || c + cs > gridCols || r + rs > gridRows) return false;
      for (let dr = 0; dr < rs; dr++) {
        for (let dc = 0; dc < cs; dc++) if (grid[r + dr][c + dc]) return false;
      }
      return true;
    };
    const mark = (c, r, cs, rs) => {
      for (let dr = 0; dr < rs; dr++) {
        for (let dc = 0; dc < cs; dc++) grid[r + dr][c + dc] = true;
      }
    };

    const result = [placedPinned];
    const displaced = [];
    for (const it of others) {
      const cs = it.kind === "slider" ? (it.colSpan || 1) : 1;
      const rs = it.kind === "slider" ? (it.rowSpan || 1) : 1;
      if (canFit(it.col, it.row, cs, rs)) {
        mark(it.col, it.row, cs, rs);
        result.push(it);
      } else {
        displaced.push(it);
      }
    }

    for (const it of displaced) {
      const cs = it.kind === "slider" ? (it.colSpan || 1) : 1;
      const rs = it.kind === "slider" ? (it.rowSpan || 1) : 1;
      let placed = false;
      for (let r = 0; r < gridRows && !placed; r++) {
        for (let c = 0; c < gridCols && !placed; c++) {
          if (canFit(c, r, cs, rs)) {
            mark(c, r, cs, rs);
            result.push({ ...it, col: c, row: r });
            placed = true;
          }
        }
      }
      if (!placed) result.push(it);
    }
    return result;
  }

  function activeFootprintSet() {
    const entry = findCatalogEntry(selectedActionKey);
    const isSlider = entry && entry.kind === "slider";
    const cs = isSlider ? Math.max(1, Number(el("edColSpan").value) || 2) : 1;
    const rs = isSlider ? Math.max(1, Number(el("edRowSpan").value) || 1) : 1;
    const c0 = Math.max(0, Math.min(gridCols - cs, targetCol));
    const r0 = Math.max(0, Math.min(gridRows - rs, targetRow));
    const set = new Set();
    for (let dr = 0; dr < rs; dr++) {
      for (let dc = 0; dc < cs; dc++) set.add(`${c0 + dc},${r0 + dr}`);
    }
    return set;
  }

  function renderGrid() {
    const grid = el("visualDeckGrid");
    if (!grid) return;
    grid.textContent = "";
    grid.style.gridTemplateColumns = `repeat(${gridCols}, minmax(0, 1fr))`;

    const footprint = activeFootprintSet();
    const occupied = Array.from({ length: gridRows }, () => Array(gridCols).fill(false));

    for (const b of draftButtons) {
      const c = Math.max(0, Math.min(gridCols - 1, Number(b.col) || 0));
      const r = Math.max(0, Math.min(gridRows - 1, Number(b.row) || 0));
      const cs = Math.max(1, Math.min(gridCols - c, Number(b.colSpan) || 1));
      const rs = Math.max(1, Math.min(gridRows - r, Number(b.rowSpan) || 1));
      for (let dr = 0; dr < rs; dr++) {
        for (let dc = 0; dc < cs; dc++) {
          if (r + dr < gridRows && c + dc < gridCols) occupied[r + dr][c + dc] = true;
        }
      }

      const tile = document.createElement("button");
      tile.type = "button";
      tile.draggable = true;
      tile.className = "deck-cell filled" + (b.id === selectedId ? " highlight-footprint" : "");
      tile.style.gridColumn = `${c + 1} / span ${cs}`;
      tile.style.gridRow = `${r + 1} / span ${rs}`;
      tile.style.borderColor = b.color || "#3B82F6";

      if (b.iconType === "host_asset" && b.icon) {
        const img = document.createElement("img");
        img.className = "cell-sticker-img";
        img.src = `/api/v1/studio/icons/${encodeURIComponent(b.icon)}`;
        img.alt = b.label || b.icon;
        tile.appendChild(img);
      } else {
        const ic = document.createElement("span");
        ic.style.fontSize = "17px";
        ic.textContent = iconGlyph(b.icon);
        tile.appendChild(ic);
      }
      const name = document.createElement("strong");
      name.textContent = b.label || b.id;
      const meta = document.createElement("span");
      meta.className = "cell-sub";
      meta.textContent = b.kind === "slider" ? `Slider ${cs}×${rs}` : (b.target || "");

      tile.appendChild(name);
      if (meta.textContent) tile.appendChild(meta);
      tile.addEventListener("click", () => loadFormForButton(b));
      tile.addEventListener("dragstart", (e) => {
        draggingId = b.id;
        e.dataTransfer.effectAllowed = "move";
      });
      tile.addEventListener("dragover", (e) => e.preventDefault());
      tile.addEventListener("drop", (e) => {
        e.preventDefault();
        if (draggingId && draggingId !== b.id) {
          const dragged = draftButtons.find((x) => x.id === draggingId);
          if (dragged) {
            draftButtons = reflowWithPinned(draftButtons, { ...dragged, col: c, row: r });
            renderGrid();
            saveToHost();
          }
        }
        draggingId = null;
      });
      grid.appendChild(tile);
    }

    for (let r = 0; r < gridRows; r++) {
      for (let c = 0; c < gridCols; c++) {
        if (occupied[r][c]) continue;
        const empty = document.createElement("button");
        empty.type = "button";
        const isHi = !selectedId && footprint.has(`${c},${r}`);
        empty.className = "deck-cell empty" + (isHi ? " highlight-footprint" : "");
        empty.style.gridColumn = String(c + 1);
        empty.style.gridRow = String(r + 1);
        empty.textContent = isHi ? "✦" : "+";
        empty.addEventListener("click", () => {
          targetCol = c;
          targetRow = r;
          loadFormForButton(null);
        });
        empty.addEventListener("dragover", (e) => e.preventDefault());
        empty.addEventListener("drop", (e) => {
          e.preventDefault();
          if (draggingId) {
            const dragged = draftButtons.find((x) => x.id === draggingId);
            if (dragged) {
              draftButtons = reflowWithPinned(draftButtons, { ...dragged, col: c, row: r });
              renderGrid();
              saveToHost();
            }
          }
          draggingId = null;
        });
        grid.appendChild(empty);
      }
    }
  }

  function applyFormChanges() {
    const label = el("edLabel").value.trim();
    if (!label) {
      window.StudioToast("Vui lòng nhập tên hiển thị của nút!");
      return;
    }
    const entry = findCatalogEntry(selectedActionKey);
    const isSlider = entry && entry.kind === "slider";
    const realAction = isSlider ? "volume_set" : (entry ? entry.action : selectedActionKey);
    const item = {
      id: selectedId || `btn_${Date.now().toString(36)}`,
      label,
      kind: isSlider ? "slider" : "button",
      action: realAction,
      target: el("edTarget").value.trim() || null,
      step: Math.max(0, Math.min(100, Number(el("edStep").value) || 5)),
      monitorIndex: Math.max(0, Number(el("edMonitor").value) || 0),
      icon: el("edIcon").value || "apps",
      iconType: el("edIconType") ? el("edIconType").value : "material",
      color: el("edColor").value || "#3B82F6",
      col: targetCol,
      row: targetRow,
      colSpan: isSlider ? Math.max(1, Math.min(3, Number(el("edColSpan").value) || 2)) : 1,
      rowSpan: isSlider ? Math.max(1, Math.min(3, Number(el("edRowSpan").value) || 1)) : 1,
      sliderKind: isSlider && entry ? entry.sliderKind : "master_volume",
    };

    draftButtons = reflowWithPinned(draftButtons, item);
    selectedId = item.id;
    renderGrid();
    saveToHost();
  }

  function deleteSelected() {
    if (!selectedId) return;
    draftButtons = draftButtons.filter((x) => x.id !== selectedId);
    selectedId = null;
    loadFormForButton(null);
    saveToHost();
  }

  async function saveToHost() {
    const res = await fetch("/api/v1/studio/deck/buttons", {
      method: "PUT",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ buttons: draftButtons }),
    });
    if (res.ok) {
      const data = await res.json();
      draftButtons = (data.deck && data.deck.buttons) || draftButtons;
      renderGrid();
      window.StudioToast("Đã tự động lưu & đồng bộ xuống Mobile!");
    } else {
      const err = await res.json().catch(() => ({}));
      window.StudioToast("Lỗi lưu: " + ((err.error && err.error.message) || res.status));
    }
  }

  window.DeckStudioEditor = {
    syncFromState(state) {
      actionCatalog = (state.catalog && state.catalog.actions) || actionCatalog;
      hostStickers = (state.catalog && state.catalog.icons) || hostStickers;
      renderStaticPickers();
      if (el("edCategoryTabs").childElementCount === 0 && actionCatalog.length) {
        renderCategoryAndActions();
        syncDynamicParams(true);
      }
      if (!draggingId) {
        draftButtons = JSON.parse(JSON.stringify((state.deck && state.deck.buttons) || []));
        renderGrid();
      }
    },
    init() {
      el("btnApplyItem").addEventListener("click", applyFormChanges);
      el("btnDeleteItem").addEventListener("click", deleteSelected);
    },
  };
})();
