let currentPreview = null;
let activePreviewTab = "yeni";
let toastTimer = null;

let wordsState = {
  q: "",
  seviye: "",
  kategori: "",
  durum: "",
  page: 1,
  pageSize: 50,
  totalPages: 1,
  itemsById: {},
};
let searchDebounceTimer = null;
let modalMode = "edit";
let activeDrawerItem = null;

function escapeHtml(value) {
  return String(value ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;");
}

function formatBytes(bytes) {
  if (bytes < 1024) return `${bytes} B`;
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`;
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
}

function showToast(message, isError = false) {
  const el = document.getElementById("globalToast");
  el.textContent = message;
  el.className = `toast ${isError ? "toast-err" : "toast-ok"}`;
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => {
    el.className = "toast hidden";
  }, isError ? 6000 : 4200);
}

function hideToast() {
  clearTimeout(toastTimer);
  document.getElementById("globalToast").className = "toast hidden";
}

document.getElementById("globalToast").addEventListener("click", hideToast);

// Üst Menü Geçişleri
document.querySelectorAll(".nav-pills .nav-pill").forEach((btn) => {
  btn.addEventListener("click", () => {
    document.querySelectorAll(".nav-pills .nav-pill").forEach((b) => b.classList.remove("active"));
    btn.classList.add("active");

    const target = btn.dataset.screen;
    ["screen-words", "screen-csv", "screen-media", "screen-publish"].forEach((id) => {
      document.getElementById(id).classList.toggle("hidden", id !== target);
    });

    if (target === "screen-words") loadWordsList();
    else if (target === "screen-csv") loadValidationSummary();
    else if (target === "screen-media") loadMediaOverview();
    else if (target === "screen-publish") loadPublishPlan();
  });
});

// Klavye kısayolları: Esc ile çekmece/diyalog kapat, / ile aramaya odaklan
document.addEventListener("keydown", (e) => {
  if (e.key === "Escape") {
    closeWordModal();
    closePublishConfirmModal();
  } else if (
    e.key === "/" &&
    !["INPUT", "TEXTAREA", "SELECT"].includes(document.activeElement?.tagName)
  ) {
    const wordsVisible = !document.getElementById("screen-words").classList.contains("hidden");
    if (wordsVisible) {
      e.preventDefault();
      document.getElementById("filterSearchInput").focus();
    }
  }
});

// ============================================================================
// 1. KELİMELER EKRANI VE SAĞDAN AÇILAN DÜZENLEME ÇEKMECESİ
// ============================================================================

function renderVisualSlot(gorselTip, gorsel) {
  const tip = (gorselTip || "").trim();
  const val = (gorsel || "").trim();
  if (!tip || !val) {
    return `<div class="visual-slot visual-slot-empty">—</div>`;
  }
  if (tip === "renk") {
    const safeColor = /^#[0-9A-Fa-f]{6}$/.test(val) ? val : "#CBD5E1";
    return `<div class="visual-slot" title="${escapeHtml(val)}"><span class="color-dot" style="background:${safeColor}"></span></div>`;
  }
  if (tip === "yazi") {
    return `<div class="visual-slot"><span class="visual-num">${escapeHtml(val)}</span></div>`;
  }
  if (tip === "dosya") {
    const src = `/api/media/gorsel/${encodeURIComponent(val)}`;
    return `<div class="visual-slot"><img src="${src}" alt="" onerror="this.replaceWith(document.createTextNode('?'))" /></div>`;
  }
  return `<div class="visual-slot">${escapeHtml(val)}</div>`;
}

function updateSelectOptions(selectEl, values, defaultLabel, currentValue) {
  const prev = currentValue ?? selectEl.value;
  selectEl.innerHTML = `<option value="">${escapeHtml(defaultLabel)}</option>`;
  values.forEach((v) => {
    const opt = document.createElement("option");
    opt.value = v;
    opt.textContent = v;
    if (v === prev) opt.selected = true;
    selectEl.appendChild(opt);
  });
}

function syncResetButtonVisibility() {
  const hasFilter = Boolean(
    wordsState.q || wordsState.seviye || wordsState.kategori || wordsState.durum
  );
  document.getElementById("resetFiltersBtn").classList.toggle("hidden", !hasFilter);
}

async function loadWordsList() {
  syncResetButtonVisibility();
  const params = new URLSearchParams({
    q: wordsState.q,
    seviye: wordsState.seviye,
    kategori: wordsState.kategori,
    durum: wordsState.durum,
    page: String(wordsState.page),
    page_size: String(wordsState.pageSize),
  });

  try {
    const res = await fetch(`/api/words?${params.toString()}`);
    const data = await res.json();
    if (!res.ok) {
      showToast(data.detail || "Kelimeler yüklenemedi.", true);
      return;
    }

    const c = data.counts;
    document.getElementById("segCountAll").textContent = c.total;
    document.getElementById("segCountAudio").textContent = c.missing_audio;
    document.getElementById("segCountVisual").textContent = c.missing_visual;
    document.getElementById("segCountPassive").textContent = c.passive;

    const issueTotal = c.with_errors + c.with_warnings;
    document.getElementById("segCountIssues").textContent = issueTotal;
    document
      .getElementById("segIssuesBtn")
      .classList.toggle("hidden", issueTotal === 0 && wordsState.durum !== "sorunlu");

    document.querySelectorAll("#statusSegments .seg-btn").forEach((btn) => {
      btn.classList.toggle("active", btn.dataset.durum === wordsState.durum);
    });

    updateSelectOptions(
      document.getElementById("filterLevelSelect"),
      data.available_levels || [],
      "Seviye",
      wordsState.seviye
    );
    updateSelectOptions(
      document.getElementById("filterCategorySelect"),
      data.available_categories || [],
      "Kategori",
      wordsState.kategori
    );

    document.getElementById("categorySuggestions").innerHTML = (data.available_categories || [])
      .map((cat) => `<option value="${escapeHtml(cat)}"></option>`)
      .join("");

    wordsState.page = data.page;
    wordsState.totalPages = data.total_pages;
    wordsState.itemsById = {};

    const startIdx = data.total_filtered === 0 ? 0 : (data.page - 1) * data.page_size + 1;
    const endIdx = Math.min(data.page * data.page_size, data.total_filtered);
    document.getElementById("paginationInfo").textContent =
      data.total_filtered === c.total
        ? `${c.total} kelime (${startIdx}–${endIdx})`
        : `Filtrelenen ${data.total_filtered} kelime (${startIdx}–${endIdx})`;
    document.getElementById("pageIndicator").textContent = `${data.page} / ${data.total_pages}`;
    document.getElementById("prevPageBtn").disabled = data.page <= 1;
    document.getElementById("nextPageBtn").disabled = data.page >= data.total_pages;

    const tbody = document.getElementById("wordsTableBody");
    tbody.innerHTML = "";

    if (!data.items || data.items.length === 0) {
      tbody.innerHTML = `
        <tr>
          <td colspan="7" class="text-muted" style="text-align:center; padding:36px;">
            Aramanıza uyan kelime bulunamadı.
          </td>
        </tr>`;
      return;
    }

    data.items.forEach((item) => {
      const r = item.row;
      wordsState.itemsById[r.id] = item;

      const lockMark = item.is_published ? ` <span title="Yayınlanmış kelime">🔒</span>` : "";

      const exampleCell = r.ornek_en
        ? `<div class="example-en">${escapeHtml(r.ornek_en)}</div><div class="example-tr">${escapeHtml(r.ornek_tr)}</div>`
        : `<span class="text-muted text-sm">—</span>`;

      // Ses hücreleri
      const audioBtns = [];
      if (item.media.word_audio_ok) {
        audioBtns.push(
          `<button type="button" class="play-chip" data-play-audio="${escapeHtml(r.ses_kelime)}" title="${escapeHtml(r.ses_kelime)}">▶ Kelime</button>`
        );
      }
      if (item.media.example_audio_required && item.media.example_audio_ok) {
        audioBtns.push(
          `<button type="button" class="play-chip" data-play-audio="${escapeHtml(r.ses_ornek)}" title="${escapeHtml(r.ses_ornek)}">▶ Cümle</button>`
        );
      }
      const audioHtml =
        audioBtns.length > 0
          ? `<div class="audio-group">${audioBtns.join("")}${!item.media.audio_complete ? `<span class="text-muted text-sm" style="color:var(--amber)">eksik</span>` : ""}</div>`
          : `<span class="text-sm" style="color:var(--amber)">Ses eksik</span>`;

      // Durum göstergesi (sakin nokta + metin)
      let statusHtml = "";
      if (!item.is_active) {
        statusHtml = `<span class="status-line text-muted"><span class="dot dot-gray"></span>Pasif</span>`;
      } else if (item.errors.length > 0) {
        statusHtml = `<span class="status-line" style="color:var(--red)" title="${escapeHtml(item.errors.join(" "))}"><span class="dot dot-red"></span>Hatalı</span>`;
      } else if (!item.media.audio_complete) {
        statusHtml = `<span class="status-line" style="color:var(--amber)"><span class="dot dot-amber"></span>Ses eksik</span>`;
      } else if (item.warnings.length > 0) {
        statusHtml = `<span class="status-line" title="${escapeHtml(item.warnings.join(" "))}"><span class="dot dot-green"></span>Hazır · Not</span>`;
      } else {
        statusHtml = `<span class="status-line"><span class="dot dot-green"></span>Hazır</span>`;
      }

      const trEl = document.createElement("tr");
      trEl.dataset.rowId = r.id;
      if (!item.is_active) trEl.classList.add("row-passive");
      trEl.innerHTML = `
        <td class="id-cell">${escapeHtml(r.id)}${lockMark}</td>
        <td>${renderVisualSlot(r.gorsel_tip, r.gorsel)}</td>
        <td>
          <div><span class="word-primary">${escapeHtml(r.en)}</span><span class="word-pos">${escapeHtml(r.pos)}</span></div>
          <div class="word-tr">${escapeHtml(r.tr)}</div>
        </td>
        <td>${exampleCell}</td>
        <td class="meta-text">${escapeHtml(r.seviye)} · ${escapeHtml(r.kategori)}</td>
        <td>${audioHtml}</td>
        <td>${statusHtml}</td>
      `;
      tbody.appendChild(trEl);
    });
  } catch (err) {
    showToast("Sunucuya bağlanılamadı.", true);
  }
}

// Tablo satırı tıklaması -> Ses çal veya sağ çekmeceyi aç
document.getElementById("wordsTableBody").addEventListener("click", (e) => {
  const playBtn = e.target.closest("[data-play-audio]");
  if (playBtn) {
    e.stopPropagation();
    const file = playBtn.dataset.playAudio;
    const player = document.getElementById("sharedAudioPlayer");
    player.src = `/api/media/ses/${encodeURIComponent(file)}`;
    player.play().catch(() => showToast(`Ses çalınamadı: ${file}`, true));
    return;
  }

  const rowEl = e.target.closest("tr[data-row-id]");
  if (rowEl) {
    const item = wordsState.itemsById[rowEl.dataset.rowId];
    if (item) openWordModal("edit", item);
  }
});

// Durum segmentleri, arama ve açılır filtreler
document.querySelectorAll("#statusSegments .seg-btn").forEach((btn) => {
  btn.addEventListener("click", () => {
    wordsState.durum = btn.dataset.durum;
    wordsState.page = 1;
    loadWordsList();
  });
});

document.getElementById("filterSearchInput").addEventListener("input", (e) => {
  clearTimeout(searchDebounceTimer);
  searchDebounceTimer = setTimeout(() => {
    wordsState.q = e.target.value.trim();
    wordsState.page = 1;
    loadWordsList();
  }, 160);
});

document.getElementById("filterLevelSelect").addEventListener("change", (e) => {
  wordsState.seviye = e.target.value;
  wordsState.page = 1;
  loadWordsList();
});

document.getElementById("filterCategorySelect").addEventListener("change", (e) => {
  wordsState.kategori = e.target.value;
  wordsState.page = 1;
  loadWordsList();
});

document.getElementById("resetFiltersBtn").addEventListener("click", () => {
  wordsState.q = "";
  wordsState.seviye = "";
  wordsState.kategori = "";
  wordsState.durum = "";
  wordsState.page = 1;
  document.getElementById("filterSearchInput").value = "";
  document.getElementById("filterLevelSelect").value = "";
  document.getElementById("filterCategorySelect").value = "";
  loadWordsList();
});

document.getElementById("prevPageBtn").addEventListener("click", () => {
  if (wordsState.page > 1) {
    wordsState.page--;
    loadWordsList();
  }
});

document.getElementById("nextPageBtn").addEventListener("click", () => {
  if (wordsState.page < wordsState.totalPages) {
    wordsState.page++;
    loadWordsList();
  }
});

// Görsel Tipi Seçici (Çekmece içi)
function setVisualType(tip) {
  document.getElementById("editGorselTip").value = tip;
  document.querySelectorAll("#visualTypePills .vpill").forEach((b) => {
    b.classList.toggle("active", b.dataset.vtip === tip);
  });

  const inputRow = document.getElementById("visualInputRow");
  const gorselInput = document.getElementById("editGorsel");
  const colorPicker = document.getElementById("editColorPicker");

  if (!tip) {
    inputRow.classList.add("hidden");
    gorselInput.value = "";
    return;
  }

  inputRow.classList.remove("hidden");
  colorPicker.classList.toggle("hidden", tip !== "renk");

  const placeholders = {
    emoji: "☕",
    renk: "#3B82F6",
    yazi: "7",
    dosya: "coffee.webp",
  };
  gorselInput.placeholder = placeholders[tip] || "";

  if (tip === "renk") {
    if (!/^#[0-9A-Fa-f]{6}$/.test(gorselInput.value.trim())) {
      gorselInput.value = colorPicker.value.toUpperCase();
    } else {
      colorPicker.value = gorselInput.value.trim();
    }
  }
  refreshDrawerVisualPreview();
}

function refreshDrawerVisualPreview() {
  const tip = document.getElementById("editGorselTip").value;
  const val = document.getElementById("editGorsel").value.trim();
  const box = document.getElementById("editVisualPreview");
  if (!tip || !val) {
    box.innerHTML = "—";
    return;
  }
  if (tip === "renk") {
    const safe = /^#[0-9A-Fa-f]{6}$/.test(val) ? val : "#CBD5E1";
    box.innerHTML = `<span class="color-dot" style="background:${safe}"></span>`;
  } else if (tip === "yazi") {
    box.innerHTML = `<span class="visual-num">${escapeHtml(val)}</span>`;
  } else if (tip === "dosya") {
    box.innerHTML = `<img src="/api/media/gorsel/${encodeURIComponent(val)}" alt="" onerror="this.replaceWith(document.createTextNode('?'))" />`;
  } else {
    box.textContent = val;
  }
}

document.querySelectorAll("#visualTypePills .vpill").forEach((btn) => {
  btn.addEventListener("click", () => setVisualType(btn.dataset.vtip));
});

document.getElementById("editColorPicker").addEventListener("input", (e) => {
  document.getElementById("editGorsel").value = e.target.value.toUpperCase();
  refreshDrawerVisualPreview();
});

document.getElementById("editGorsel").addEventListener("input", (e) => {
  const tip = document.getElementById("editGorselTip").value;
  const val = e.target.value.trim();
  if (tip === "renk" && /^#[0-9A-Fa-f]{6}$/.test(val)) {
    document.getElementById("editColorPicker").value = val;
  }
  refreshDrawerVisualPreview();
});

document.getElementById("suggestAudioNamesBtn").addEventListener("click", () => {
  const enRaw = document.getElementById("editEn").value.trim().toLowerCase();
  const slug = enRaw.replace(/[^a-z0-9]+/g, "_").replace(/^_+|_+$/g, "");
  if (!slug) return;
  const sesKelimeEl = document.getElementById("editSesKelime");
  const sesOrnekEl = document.getElementById("editSesOrnek");
  if (!sesKelimeEl.value.trim()) sesKelimeEl.value = `${slug}.mp3`;
  if (document.getElementById("editOrnekEn").value.trim() && !sesOrnekEl.value.trim()) {
    sesOrnekEl.value = `${slug}_ex.mp3`;
  }
});

function openWordModal(mode, item = null) {
  modalMode = mode;
  activeDrawerItem = item;

  const backdrop = document.getElementById("wordModalBackdrop");
  const errBox = document.getElementById("modalErrorBox");
  const pubNotice = document.getElementById("modalPublishedNotice");
  const enInput = document.getElementById("editEn");
  const toggleActiveBtn = document.getElementById("drawerToggleActiveBtn");
  const advDetails = document.getElementById("advancedFieldsDetails");

  errBox.classList.add("hidden");
  backdrop.classList.remove("hidden");

  if (mode === "create") {
    document.getElementById("modalTitle").textContent = "Yeni Kelime";
    document.getElementById("modalSubtitle").textContent = "Kimlik (ID) otomatik atanır";
    pubNotice.classList.add("hidden");
    toggleActiveBtn.classList.add("hidden");
    enInput.readOnly = false;

    document.getElementById("editWordId").value = "";
    document.getElementById("editAktif").value = "1";
    enInput.value = "";
    document.getElementById("editTr").value = "";
    document.getElementById("editPos").value = "isim";
    document.getElementById("editSeviye").value = "A1";
    document.getElementById("editKategori").value = "";
    document.getElementById("editGorsel").value = "";
    setVisualType("");
    document.getElementById("editOrnekEn").value = "";
    document.getElementById("editOrnekTr").value = "";
    document.getElementById("editOrnekForm").value = "";
    document.getElementById("editAltSiralar").value = "";
    document.getElementById("editSesKelime").value = "";
    document.getElementById("editSesOrnek").value = "";
    advDetails.open = false;
    setTimeout(() => enInput.focus(), 40);
  } else {
    const r = item.row;
    document.getElementById("modalTitle").textContent = r.en;
    document.getElementById("modalSubtitle").textContent =
      `${r.id}` + (!item.is_active ? " · Pasif" : "");

    pubNotice.classList.toggle("hidden", !item.is_published);
    enInput.readOnly = Boolean(item.is_published);

    toggleActiveBtn.classList.remove("hidden");
    toggleActiveBtn.textContent = item.is_active ? "Pasife Al" : "Aktif Et";

    document.getElementById("editWordId").value = r.id;
    document.getElementById("editAktif").value = r.aktif === "0" ? "0" : "1";
    enInput.value = r.en || "";
    document.getElementById("editTr").value = r.tr || "";
    document.getElementById("editPos").value = r.pos || "";
    document.getElementById("editSeviye").value = r.seviye || "A1";
    document.getElementById("editKategori").value = r.kategori || "";
    document.getElementById("editGorsel").value = r.gorsel || "";
    setVisualType(r.gorsel_tip || "");
    document.getElementById("editOrnekEn").value = r.ornek_en || "";
    document.getElementById("editOrnekTr").value = r.ornek_tr || "";
    document.getElementById("editOrnekForm").value = r.ornek_form || "";
    document.getElementById("editAltSiralar").value = r.alt_siralar || "";
    document.getElementById("editSesKelime").value = r.ses_kelime || "";
    document.getElementById("editSesOrnek").value = r.ses_ornek || "";

    advDetails.open = Boolean(r.ornek_form || r.alt_siralar);
  }
}

function closeWordModal() {
  document.getElementById("wordModalBackdrop").classList.add("hidden");
  activeDrawerItem = null;
}

document.getElementById("wordModalBackdrop").addEventListener("click", (e) => {
  if (e.target.id === "wordModalBackdrop") closeWordModal();
});

document.getElementById("addNewWordBtn").addEventListener("click", () => openWordModal("create"));
document.getElementById("closeModalBtn").addEventListener("click", closeWordModal);
document.getElementById("cancelModalBtn").addEventListener("click", closeWordModal);

document.getElementById("drawerToggleActiveBtn").addEventListener("click", async () => {
  if (!activeDrawerItem) return;
  const wordId = activeDrawerItem.row.id;
  const nextActive = !activeDrawerItem.is_active;
  try {
    const res = await fetch(`/api/words/${encodeURIComponent(wordId)}/active`, {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ is_active: nextActive }),
    });
    const data = await res.json();
    if (!res.ok) {
      showToast(data.detail || "Güncellenemedi.", true);
      return;
    }
    closeWordModal();
    showToast(`${data.item.row.en} ${nextActive ? "aktif edildi" : "pasife alındı"}.`);
    await loadWordsList();
  } catch (err) {
    showToast("Bağlantı hatası.", true);
  }
});

document.getElementById("wordEditForm").addEventListener("submit", async (e) => {
  e.preventDefault();
  const errBox = document.getElementById("modalErrorBox");
  const saveBtn = document.getElementById("saveWordBtn");
  errBox.classList.add("hidden");

  const wordId = document.getElementById("editWordId").value;
  const tip = document.getElementById("editGorselTip").value;
  const payload = {
    id: wordId || null,
    en: document.getElementById("editEn").value.trim(),
    tr: document.getElementById("editTr").value.trim(),
    pos: document.getElementById("editPos").value.trim(),
    seviye: document.getElementById("editSeviye").value,
    kategori: document.getElementById("editKategori").value.trim(),
    aktif: document.getElementById("editAktif").value,
    gorsel_tip: tip,
    gorsel: tip ? document.getElementById("editGorsel").value.trim() : "",
    ornek_en: document.getElementById("editOrnekEn").value.trim(),
    ornek_tr: document.getElementById("editOrnekTr").value.trim(),
    ornek_form: document.getElementById("editOrnekForm").value.trim(),
    alt_siralar: document.getElementById("editAltSiralar").value.trim(),
    ses_kelime: document.getElementById("editSesKelime").value.trim(),
    ses_ornek: document.getElementById("editSesOrnek").value.trim(),
  };

  saveBtn.disabled = true;
  try {
    const url = modalMode === "create" ? "/api/words" : `/api/words/${encodeURIComponent(wordId)}`;
    const method = modalMode === "create" ? "POST" : "PUT";
    const res = await fetch(url, {
      method,
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(payload),
    });
    const data = await res.json();
    if (!res.ok) {
      errBox.textContent = data.detail || "Kaydedilemedi.";
      errBox.classList.remove("hidden");
      return;
    }

    closeWordModal();
    const saved = data.item.row;
    const warnNote =
      data.item.warnings && data.item.warnings.length > 0
        ? ` (${data.item.warnings[0]})`
        : "";
    showToast(`${saved.en} kaydedildi${warnNote}`);
    await loadWordsList();
  } catch (err) {
    errBox.textContent = "Sunucu bağlantı hatası.";
    errBox.classList.remove("hidden");
  } finally {
    saveBtn.disabled = false;
  }
});

// ============================================================================
// 2. CSV İÇE AKTARMA EKRANI
// ============================================================================

async function loadValidationSummary() {
  try {
    const res = await fetch("/api/validation-summary");
    const data = await res.json();
    if (!res.ok) return;

    const vBadge = document.getElementById("versionBadge");
    vBadge.textContent = data.current_version > 0 ? `v${data.current_version} yayında` : "Taslak";

    const flaggedDisc = document.getElementById("flaggedDisclosure");
    const tbody = document.getElementById("flaggedTableBody");
    tbody.innerHTML = "";

    if (data.flagged_items && data.flagged_items.length > 0) {
      flaggedDisc.classList.remove("hidden");
      document.getElementById("flaggedSummaryTitle").textContent =
        `Mevcut listede dikkat gerektiren kelimeler (${data.flagged_items.length})`;

      data.flagged_items.forEach((item) => {
        const notes = [
          ...(!item.is_active ? ["Pasif"] : []),
          ...item.errors,
          ...item.missing_audio,
          ...item.warnings,
        ];
        const statusDot = item.errors.length
          ? "dot-red"
          : item.missing_audio.length
          ? "dot-amber"
          : "dot-gray";
        const tr = document.createElement("tr");
        tr.innerHTML = `
          <td class="id-cell">${escapeHtml(item.id)}</td>
          <td><strong>${escapeHtml(item.en)}</strong> <span class="text-muted">(${escapeHtml(item.pos)})</span></td>
          <td><span class="status-line"><span class="dot ${statusDot}"></span>${escapeHtml(item.tr)}</span></td>
          <td class="text-muted text-sm">${notes.map(escapeHtml).join(" · ")}</td>
        `;
        tbody.appendChild(tr);
      });
    } else {
      flaggedDisc.classList.add("hidden");
    }

    const bList = document.getElementById("backupsList");
    bList.innerHTML = "";
    if (!data.recent_backups || data.recent_backups.length === 0) {
      bList.innerHTML = `<li><span>Henüz yedek alınmadı (ilk kayıtta otomatik oluşturulur).</span></li>`;
    } else {
      data.recent_backups.forEach((b) => {
        const li = document.createElement("li");
        li.innerHTML = `<span>${escapeHtml(b.name)}</span><span>${escapeHtml(b.created_at)} · ${b.size_kb} KB</span>`;
        bList.appendChild(li);
      });
    }
  } catch (_) {}
}

const csvDropZone = document.getElementById("csvDropZone");
const csvFileInput = document.getElementById("csvFileInput");

csvDropZone.addEventListener("click", () => csvFileInput.click());
csvDropZone.addEventListener("dragover", (e) => {
  e.preventDefault();
  csvDropZone.classList.add("dragover");
});
csvDropZone.addEventListener("dragleave", () => csvDropZone.classList.remove("dragover"));
csvDropZone.addEventListener("drop", (e) => {
  e.preventDefault();
  csvDropZone.classList.remove("dragover");
  if (e.dataTransfer.files?.length) uploadCsvForPreview(e.dataTransfer.files[0]);
});
csvFileInput.addEventListener("change", () => {
  if (csvFileInput.files?.length) {
    uploadCsvForPreview(csvFileInput.files[0]);
    csvFileInput.value = "";
  }
});

async function uploadCsvForPreview(file) {
  const formData = new FormData();
  formData.append("file", file);

  try {
    const res = await fetch("/api/csv/preview", { method: "POST", body: formData });
    const data = await res.json();
    if (!res.ok) {
      showToast(data.detail || "CSV okunamadı.", true);
      return;
    }
    currentPreview = data;
    renderCsvPreview(data);
  } catch (err) {
    showToast("CSV yüklenemedi.", true);
  }
}

function renderCsvPreview(data) {
  document.getElementById("previewContainer").classList.remove("hidden");
  document.getElementById("previewFileTitle").textContent = data.filename;

  const s = data.summary;
  document.getElementById("previewExtraSummary").textContent =
    `${s.degismeyen} satır aynı · Bu dosyada yer almayan mevcut ${s.korunan_mevcut} kelime korunacak`;

  const notesList = document.getElementById("previewNotesList");
  notesList.innerHTML = (data.notes || []).map((n) => `<li>${escapeHtml(n)}</li>`).join("");

  document.getElementById("pCountYeni").textContent = s.yeni;
  document.getElementById("pCountDegisecek").textContent = s.degisecek;
  document.getElementById("pCountTekrar").textContent = s.tekrar;
  document.getElementById("pCountHatali").textContent = s.hatali;

  if (s.hatali > 0) activePreviewTab = "hatali";
  else if (s.yeni > 0) activePreviewTab = "yeni";
  else if (s.degisecek > 0) activePreviewTab = "degisecek";
  else if (s.tekrar > 0) activePreviewTab = "tekrar";
  else activePreviewTab = "yeni";

  updateCsvPreviewTabs();
  renderCsvPreviewTable();
  updateCsvSaveButton();
}

function updateCsvPreviewTabs() {
  document.querySelectorAll("#previewTabs .subtab").forEach((btn) => {
    btn.classList.toggle("active", btn.dataset.ptab === activePreviewTab);
  });
}

document.querySelectorAll("#previewTabs .subtab").forEach((btn) => {
  btn.addEventListener("click", () => {
    activePreviewTab = btn.dataset.ptab;
    updateCsvPreviewTabs();
    renderCsvPreviewTable();
  });
});

function renderCsvPreviewTable() {
  const wrap = document.getElementById("previewTabContent");
  if (!currentPreview) return;

  if (activePreviewTab === "yeni") {
    const list = currentPreview.yeni;
    if (!list.length) {
      wrap.innerHTML = `<div style="padding:22px 18px" class="text-muted">Yeni eklenecek kelime yok.</div>`;
      return;
    }
    wrap.innerHTML = `
      <table>
        <thead><tr><th>Satır</th><th>ID</th><th>Kelime</th><th>Türkçe</th><th>Not</th></tr></thead>
        <tbody>
          ${list
            .map(
              (i) => `
            <tr>
              <td class="id-cell">${i.line_no}</td>
              <td class="id-cell">${escapeHtml(i.id)}</td>
              <td><strong>${escapeHtml(i.en)}</strong> <span class="text-muted">(${escapeHtml(i.pos)})</span></td>
              <td>${escapeHtml(i.tr)}</td>
              <td class="text-sm text-muted">${(i.warnings || []).map(escapeHtml).join(" · ") || "Hazır"}</td>
            </tr>`
            )
            .join("")}
        </tbody>
      </table>`;
  } else if (activePreviewTab === "degisecek") {
    const list = currentPreview.degisecek;
    if (!list.length) {
      wrap.innerHTML = `<div style="padding:22px 18px" class="text-muted">Değişecek kelime yok.</div>`;
      return;
    }
    wrap.innerHTML = `
      <table>
        <thead><tr><th>ID</th><th>Kelime</th><th>Değişiklikler</th></tr></thead>
        <tbody>
          ${list
            .map((i) => {
              const diffs = i.changes
                .map(
                  (c) =>
                    `<span class="diff-tag"><strong>${escapeHtml(c.field)}:</strong> ` +
                    `<span class="diff-old">${escapeHtml(c.old || "boş")}</span> → ` +
                    `<span class="diff-new">${escapeHtml(c.new || "boş")}</span></span>`
                )
                .join("");
              return `
                <tr>
                  <td class="id-cell">${escapeHtml(i.id)}</td>
                  <td><strong>${escapeHtml(i.en)}</strong></td>
                  <td>${diffs}</td>
                </tr>`;
            })
            .join("")}
        </tbody>
      </table>`;
  } else if (activePreviewTab === "tekrar") {
    const list = currentPreview.tekrar;
    if (!list.length) {
      wrap.innerHTML = `<div style="padding:22px 18px" class="text-muted">Tekrar eden satır yok.</div>`;
      return;
    }
    wrap.innerHTML = `
      <table>
        <thead><tr><th>Satır</th><th>Kelime</th><th>Açıklama</th></tr></thead>
        <tbody>
          ${list
            .map(
              (i) => `
            <tr>
              <td class="id-cell">${i.line_no}</td>
              <td><strong>${escapeHtml(i.en)}</strong> (${escapeHtml(i.pos)})</td>
              <td class="text-sm" style="color:var(--amber)">${escapeHtml(i.reason)}</td>
            </tr>`
            )
            .join("")}
        </tbody>
      </table>`;
  } else if (activePreviewTab === "hatali") {
    const list = currentPreview.hatali;
    if (!list.length) {
      wrap.innerHTML = `<div style="padding:22px 18px" class="text-muted">Hatalı satır yok.</div>`;
      return;
    }
    wrap.innerHTML = `
      <table>
        <thead><tr><th>Satır</th><th>Kelime</th><th>Düzeltilmesi Gereken</th></tr></thead>
        <tbody>
          ${list
            .map(
              (i) => `
            <tr>
              <td class="id-cell">${i.line_no}</td>
              <td><strong>${escapeHtml(i.en || "—")}</strong></td>
              <td class="text-sm" style="color:var(--red)">${i.errors.map(escapeHtml).join("<br/>")}</td>
            </tr>`
            )
            .join("")}
        </tbody>
      </table>`;
  }
}

const skipCheckbox = document.getElementById("allowSkipInvalidCheckbox");
skipCheckbox.addEventListener("change", updateCsvSaveButton);

function updateCsvSaveButton() {
  const saveBtn = document.getElementById("confirmSaveCsvBtn");
  const skipBox = document.getElementById("skipInvalidBox");
  if (!currentPreview) {
    saveBtn.disabled = true;
    skipBox.classList.add("hidden");
    return;
  }
  const s = currentPreview.summary;
  const hasValid = s.kaydedilecek_toplam > 0;
  const hasInvalid = s.hatali > 0 || s.tekrar > 0;

  document.getElementById("validSaveCountText").textContent = s.kaydedilecek_toplam;

  if (hasValid && hasInvalid) {
    skipBox.classList.remove("hidden");
    saveBtn.disabled = !skipCheckbox.checked;
  } else {
    skipBox.classList.add("hidden");
    skipCheckbox.checked = false;
    saveBtn.disabled = !hasValid;
  }
}

document.getElementById("cancelPreviewBtn").addEventListener("click", () => {
  currentPreview = null;
  skipCheckbox.checked = false;
  document.getElementById("previewContainer").classList.add("hidden");
});

document.getElementById("confirmSaveCsvBtn").addEventListener("click", async () => {
  if (!currentPreview) return;
  const btn = document.getElementById("confirmSaveCsvBtn");
  btn.disabled = true;

  try {
    const res = await fetch("/api/csv/apply", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        preview_token: currentPreview.preview_token,
        allow_skip_invalid: skipCheckbox.checked,
      }),
    });
    const data = await res.json();
    if (!res.ok) {
      showToast(data.detail || "Kaydedilemedi.", true);
      updateCsvSaveButton();
      return;
    }
    currentPreview = null;
    skipCheckbox.checked = false;
    document.getElementById("previewContainer").classList.add("hidden");
    showToast(`${data.saved_new} yeni, ${data.saved_updated} güncellenen kelime kaydedildi.`);
    await loadValidationSummary();
    await loadWordsList();
  } catch (err) {
    showToast("Bağlantı hatası.", true);
    updateCsvSaveButton();
  }
});

// ============================================================================
// 3. MEDYA EKRANI
// ============================================================================

let currentMediaPreview = null;
let activeMediaTab = "eslesen";
let mediaSelections = {};
let mediaWordOptions = [];

async function loadMediaOverview() {
  try {
    const res = await fetch("/api/media/overview");
    const data = await res.json();
    if (!res.ok) return;

    mediaWordOptions = data.word_options || [];
    const missing = data.missing_media_words || [];
    const healthEl = document.getElementById("mediaHealthLine");

    if (missing.length === 0) {
      healthEl.textContent = `Tüm kelimelerin ses dosyaları tam (${data.disk_audio_count} ses, ${data.disk_image_count} görsel mevcut).`;
    } else {
      healthEl.textContent = `${missing.length} kelimenin ses veya görsel dosyası eksik (${data.disk_audio_count} ses, ${data.disk_image_count} görsel mevcut).`;
    }

    const missingCard = document.getElementById("missingMediaCard");
    const tbody = document.getElementById("missingMediaTableBody");
    tbody.innerHTML = "";

    if (missing.length > 0) {
      missingCard.classList.remove("hidden");
      missing.forEach((w) => {
        const tr = document.createElement("tr");
        tr.innerHTML = `
          <td class="id-cell">${escapeHtml(w.id)}</td>
          <td><strong>${escapeHtml(w.en)}</strong> <span class="text-muted">(${escapeHtml(w.pos)})</span></td>
          <td>${(w.expected_files || []).map(escapeHtml).join(", ")}</td>
          <td class="text-muted text-sm">${(w.details || []).map(escapeHtml).join(" · ")}</td>
        `;
        tbody.appendChild(tr);
      });
    } else {
      missingCard.classList.add("hidden");
    }

    const allOrphans = [
      ...(data.orphan_audio || []).map((f) => `ses/${f}`),
      ...(data.orphan_images || []).map((f) => `gorsel/${f}`),
    ];
    const orphanDisc = document.getElementById("orphanDisclosure");
    if (allOrphans.length > 0) {
      orphanDisc.classList.remove("hidden");
      document.getElementById("orphanSummaryTitle").textContent =
        `Hiçbir kelimeye bağlı olmayan dosyalar (${allOrphans.length})`;
      document.getElementById("orphanFilesList").textContent = allOrphans.join(", ");
    } else {
      orphanDisc.classList.add("hidden");
    }
  } catch (_) {}
}

const mediaDropZone = document.getElementById("mediaDropZone");
const mediaFileInput = document.getElementById("mediaFileInput");

mediaDropZone.addEventListener("click", () => mediaFileInput.click());
mediaDropZone.addEventListener("dragover", (e) => {
  e.preventDefault();
  mediaDropZone.classList.add("dragover");
});
mediaDropZone.addEventListener("dragleave", () => mediaDropZone.classList.remove("dragover"));
mediaDropZone.addEventListener("drop", (e) => {
  e.preventDefault();
  mediaDropZone.classList.remove("dragover");
  if (e.dataTransfer.files?.length) uploadMediaForPreview(e.dataTransfer.files);
});
mediaFileInput.addEventListener("change", () => {
  if (mediaFileInput.files?.length) {
    uploadMediaForPreview(mediaFileInput.files);
    mediaFileInput.value = "";
  }
});

async function uploadMediaForPreview(fileList) {
  if (currentMediaPreview?.batch_id) {
    fetch("/api/media/cancel", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ batch_id: currentMediaPreview.batch_id }),
    }).catch(() => {});
  }

  const formData = new FormData();
  Array.from(fileList).forEach((f) => formData.append("files", f));

  try {
    const res = await fetch("/api/media/preview", { method: "POST", body: formData });
    const data = await res.json();
    if (!res.ok) {
      showToast(data.detail || "Dosyalar incelenemedi.", true);
      return;
    }
    currentMediaPreview = data;
    mediaSelections = {};
    (data.eslesen || []).forEach((i) => (mediaSelections[i.file_id] = new Set([i.word.id])));
    (data.secim_bekleyen || []).forEach((i) => (mediaSelections[i.file_id] = new Set()));
    (data.eslesmeyen || []).forEach((i) => (mediaSelections[i.file_id] = new Set()));
    renderMediaPreview(data);
  } catch (err) {
    showToast("Medya yükleme hatası.", true);
  }
}

function renderMediaPreview(data) {
  document.getElementById("mediaPreviewContainer").classList.remove("hidden");
  const s = data.summary;
  document.getElementById("mCountEslesen").textContent = s.eslesen;
  document.getElementById("mCountSecim").textContent = s.secim_bekleyen;
  document.getElementById("mCountEslesmeyen").textContent = s.eslesmeyen;
  document.getElementById("mediaPreviewSummaryText").textContent =
    `${s.toplam} dosya incelendi`;

  if (s.secim_bekleyen > 0) activeMediaTab = "secim_bekleyen";
  else if (s.eslesen > 0) activeMediaTab = "eslesen";
  else activeMediaTab = "eslesmeyen";

  updateMediaTabButtons();
  renderMediaTabTable();
  updateMediaSaveButton();
}

function updateMediaTabButtons() {
  document.querySelectorAll("#mediaPreviewTabs .subtab").forEach((btn) => {
    btn.classList.toggle("active", btn.dataset.mptab === activeMediaTab);
  });
}

document.querySelectorAll("#mediaPreviewTabs .subtab").forEach((btn) => {
  btn.addEventListener("click", () => {
    activeMediaTab = btn.dataset.mptab;
    updateMediaTabButtons();
    renderMediaTabTable();
  });
});

function renderMediaTabTable() {
  const wrap = document.getElementById("mediaPreviewTabContent");
  if (!currentMediaPreview) return;

  if (activeMediaTab === "eslesen") {
    const list = currentMediaPreview.eslesen || [];
    if (!list.length) {
      wrap.innerHTML = `<div style="padding:22px 18px" class="text-muted">Eşleşen dosya yok.</div>`;
      return;
    }
    wrap.innerHTML = `
      <table>
        <thead><tr><th style="width:40px"></th><th>Dosya</th><th>Kelime</th><th>Alan</th><th>Not</th></tr></thead>
        <tbody>
          ${list
            .map((i) => {
              const checked = mediaSelections[i.file_id]?.has(i.word.id) ? "checked" : "";
              return `
                <tr>
                  <td><input type="checkbox" data-mfile="${escapeHtml(i.file_id)}" data-mword="${escapeHtml(i.word.id)}" ${checked} /></td>
                  <td><strong>${escapeHtml(i.filename)}</strong></td>
                  <td>${escapeHtml(i.word.en)} <span class="text-muted">(${escapeHtml(i.word.pos)} · ${escapeHtml(i.word.id)})</span></td>
                  <td class="text-muted text-sm">${escapeHtml(i.target_label)}</td>
                  <td class="text-muted text-sm">${(i.warnings || []).map(escapeHtml).join(" · ") || "Yeni"}</td>
                </tr>`;
            })
            .join("")}
        </tbody>
      </table>`;
  } else if (activeMediaTab === "secim_bekleyen") {
    const list = currentMediaPreview.secim_bekleyen || [];
    if (!list.length) {
      wrap.innerHTML = `<div style="padding:22px 18px" class="text-muted">Tür seçimi gerektiren dosya yok.</div>`;
      return;
    }
    wrap.innerHTML = `
      <table>
        <thead><tr><th>Dosya</th><th>Atanacak Türü Seçin</th></tr></thead>
        <tbody>
          ${list
            .map((i) => {
              const sel = mediaSelections[i.file_id] || new Set();
              const cands = i.candidates
                .map(
                  (c) => `
                  <label class="candidate-option">
                    <input type="checkbox" data-mfile="${escapeHtml(i.file_id)}" data-mword="${escapeHtml(c.id)}" ${sel.has(c.id) ? "checked" : ""} />
                    <span><strong>${escapeHtml(c.en)}</strong> (${escapeHtml(c.pos)} — ${escapeHtml(c.tr)}) · <span class="text-muted">${escapeHtml(c.id)}</span></span>
                  </label>`
                )
                .join("");
              return `
                <tr>
                  <td>
                    <strong>${escapeHtml(i.filename)}</strong>
                    <div class="text-muted text-sm">${escapeHtml(i.target_label)}</div>
                    <button type="button" class="text-btn mt-4" data-select-all-cands="${escapeHtml(i.file_id)}">Tümünü seç</button>
                  </td>
                  <td><div class="candidate-list">${cands}</div></td>
                </tr>`;
            })
            .join("")}
        </tbody>
      </table>`;
  } else if (activeMediaTab === "eslesmeyen") {
    const list = currentMediaPreview.eslesmeyen || [];
    if (!list.length) {
      wrap.innerHTML = `<div style="padding:22px 18px" class="text-muted">Eşleşmeyen dosya yok.</div>`;
      return;
    }
    const opts = mediaWordOptions
      .map((o) => `<option value="${escapeHtml(o.id)}">${escapeHtml(o.label)}</option>`)
      .join("");
    wrap.innerHTML = `
      <table>
        <thead><tr><th>Dosya</th><th>Neden</th><th>İsteğe Bağlı Elle Bağla</th></tr></thead>
        <tbody>
          ${list
            .map(
              (i) => `
              <tr>
                <td><strong>${escapeHtml(i.filename)}</strong></td>
                <td class="text-sm" style="color:var(--red)">${escapeHtml(i.reason)}</td>
                <td style="width:240px">
                  ${
                    i.can_manual_assign
                      ? `<select class="compact-select" style="width:100%" data-manual-file="${escapeHtml(i.file_id)}"><option value="">Atla</option>${opts}</select>`
                      : `<span class="text-muted text-sm">Desteklenmiyor</span>`
                  }
                </td>
              </tr>`
            )
            .join("")}
        </tbody>
      </table>`;
    wrap.querySelectorAll("[data-manual-file]").forEach((sel) => {
      sel.value = Array.from(mediaSelections[sel.dataset.manualFile] || [])[0] || "";
    });
  }
}

document.getElementById("mediaPreviewTabContent").addEventListener("change", (e) => {
  const cb = e.target.closest("input[data-mfile]");
  if (cb) {
    const fid = cb.dataset.mfile;
    const wid = cb.dataset.mword;
    if (!mediaSelections[fid]) mediaSelections[fid] = new Set();
    if (cb.checked) mediaSelections[fid].add(wid);
    else mediaSelections[fid].delete(wid);
    updateMediaSaveButton();
    return;
  }
  const sel = e.target.closest("select[data-manual-file]");
  if (sel) {
    mediaSelections[sel.dataset.manualFile] = sel.value ? new Set([sel.value]) : new Set();
    updateMediaSaveButton();
  }
});

document.getElementById("mediaPreviewTabContent").addEventListener("click", (e) => {
  const allBtn = e.target.closest("[data-select-all-cands]");
  if (allBtn && currentMediaPreview) {
    const fid = allBtn.dataset.selectAllCands;
    const item = (currentMediaPreview.secim_bekleyen || []).find((x) => x.file_id === fid);
    if (item) {
      mediaSelections[fid] = new Set(item.candidates.map((c) => c.id));
      renderMediaTabTable();
      updateMediaSaveButton();
    }
  }
});

function updateMediaSaveButton() {
  const btn = document.getElementById("confirmSaveMediaBtn");
  let count = 0;
  Object.values(mediaSelections).forEach((s) => {
    if (s?.size > 0) count++;
  });
  btn.disabled = count === 0;
  btn.textContent = count > 0 ? `Seçilenleri Kaydet (${count})` : "Seçilenleri Kaydet";
}

document.getElementById("cancelMediaPreviewBtn").addEventListener("click", () => {
  if (currentMediaPreview?.batch_id) {
    fetch("/api/media/cancel", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ batch_id: currentMediaPreview.batch_id }),
    }).catch(() => {});
  }
  currentMediaPreview = null;
  mediaSelections = {};
  document.getElementById("mediaPreviewContainer").classList.add("hidden");
});

document.getElementById("confirmSaveMediaBtn").addEventListener("click", async () => {
  if (!currentMediaPreview) return;
  const btn = document.getElementById("confirmSaveMediaBtn");
  btn.disabled = true;

  const assignments = [];
  Object.entries(mediaSelections).forEach(([file_id, setObj]) => {
    if (setObj?.size > 0) assignments.push({ file_id, word_ids: Array.from(setObj) });
  });

  try {
    const res = await fetch("/api/media/apply", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ batch_id: currentMediaPreview.batch_id, assignments }),
    });
    const data = await res.json();
    if (!res.ok) {
      showToast(data.detail || "Kaydedilemedi.", true);
      updateMediaSaveButton();
      return;
    }
    currentMediaPreview = null;
    mediaSelections = {};
    document.getElementById("mediaPreviewContainer").classList.add("hidden");
    showToast(`${data.saved_audio_files} ses, ${data.saved_image_files} görsel kaydedildi.`);
    await loadMediaOverview();
    await loadWordsList();
  } catch (err) {
    showToast("Bağlantı hatası.", true);
    updateMediaSaveButton();
  }
});

// ============================================================================
// 4. YAYINLA EKRANI
// ============================================================================

let currentPublishPlan = null;
let pendingConfirmAction = null;

async function loadPublishPlan() {
  try {
    const res = await fetch("/api/publish/plan");
    const data = await res.json();
    if (!res.ok) return;
    currentPublishPlan = data;

    document.getElementById("versionBadge").textContent =
      data.current_version > 0 ? `v${data.current_version} yayında` : "Taslak";

    const r2 = data.r2_status;
    const dotEl = document.getElementById("r2StatusDot");
    const r2TextEl = document.getElementById("r2ConfigSummaryText");
    const r2HelpEl = document.getElementById("r2SetupHelp");

    if (r2.configured) {
      dotEl.className = "dot dot-green";
      r2TextEl.textContent = `Cloudflare R2 bağlı (${r2.bucket_name})`;
      r2HelpEl.classList.add("hidden");
    } else {
      dotEl.className = "dot dot-amber";
      r2TextEl.textContent = "Cloudflare R2 anahtarları henüz girilmedi";
      r2HelpEl.classList.remove("hidden");
      r2HelpEl.textContent =
        `R2'ye göndermek için admin/.env.example dosyasını admin/.env olarak kopyalayıp anahtarlarınızı girin. (Şimdilik "Yerel Paket Testi" ile üretimi deneyebilirsiniz.)`;
    }

    const c = data.counts;
    document.getElementById("pStatNextVersion").textContent = `v${data.next_version}`;
    document.getElementById("pReadySummary").textContent = `${c.publish_ready} kelime yayına hazır`;

    const d = data.diff_summary;
    document.getElementById("publishDiffText").textContent = d.is_first_release
      ? "İlk içerik paketi oluşturulacak."
      : `v${data.current_version} sürümüne göre +${d.added_words} yeni, -${d.removed_words} çıkarılan kelime.`;

    const totalPkgSize = (data.planned_packages || []).reduce((acc, p) => acc + p.size, 0);
    document.getElementById("pMetaPackages").textContent =
      `${c.package_count} paket (${formatBytes(totalPkgSize)})`;

    const excludedTotal = c.excluded_missing_audio + c.excluded_passive;
    document.getElementById("pMetaExcluded").textContent =
      excludedTotal === 0
        ? "Yok"
        : `${c.excluded_missing_audio} ses eksik, ${c.excluded_passive} pasif`;
    document.getElementById("pMetaLocked").textContent = `${c.newly_locked_ids_count} kelime`;

    const blockBanner = document.getElementById("publishBlockBanner");
    if (!data.can_publish_data && data.block_reasons.length > 0) {
      blockBanner.classList.remove("hidden");
      blockBanner.textContent = data.block_reasons.join(" ");
    } else {
      blockBanner.classList.add("hidden");
    }

    // Yayın dışı kalanlar
    const exclSec = document.getElementById("publishExcludedSection");
    const exclBody = document.getElementById("publishExcludedTableBody");
    exclBody.innerHTML = "";
    const allExcl = [
      ...(data.excluded_missing_audio || []).map((x) => ({
        ...x,
        why: `Ses eksik (${(x.reasons || []).join(", ")})`,
      })),
      ...(data.excluded_passive || []).map((x) => ({ ...x, why: "Pasif" })),
    ];
    if (allExcl.length > 0) {
      exclSec.classList.remove("hidden");
      document.getElementById("publishExcludedSummary").textContent =
        `Bu sürüme dahil edilmeyecek kelimeler (${allExcl.length})`;
      allExcl.forEach((x) => {
        const tr = document.createElement("tr");
        tr.innerHTML = `
          <td class="id-cell">${escapeHtml(x.id)}</td>
          <td><strong>${escapeHtml(x.en)}</strong> <span class="text-muted">(${escapeHtml(x.tr)})</span></td>
          <td class="text-muted text-sm">${escapeHtml(x.why)}</td>
        `;
        exclBody.appendChild(tr);
      });
    } else {
      exclSec.classList.add("hidden");
    }

    const pubBtn = document.getElementById("openPublishConfirmBtn");
    pubBtn.disabled = !(data.can_publish_data && r2.configured);
    pubBtn.textContent = `v${data.next_version} Sürümünü Yayınla`;
    document.getElementById("dryRunBuildBtn").disabled = !data.can_publish_data;

    // Sürüm geçmişi
    const histBody = document.getElementById("releasesHistoryTableBody");
    histBody.innerHTML = "";
    if (!data.releases || data.releases.length === 0) {
      histBody.innerHTML = `<tr><td colspan="5" class="text-muted" style="padding:20px 14px">Henüz yayınlanmış bir sürüm yok.</td></tr>`;
    } else {
      data.releases.forEach((rel) => {
        const actionCell = rel.is_active
          ? `<span class="status-line"><span class="dot dot-green"></span>Yayında</span>`
          : `<button type="button" class="btn btn-secondary btn-sm" data-rollback-ver="${rel.version}" ${r2.configured ? "" : "disabled"}>Bu Sürüme Dön</button>`;
        const tr = document.createElement("tr");
        tr.innerHTML = `
          <td><strong>v${rel.version}</strong></td>
          <td class="text-muted text-sm">${escapeHtml(rel.published_at.replace("T", " ").replace("Z", ""))}</td>
          <td>${rel.word_count} kelime · ${rel.package_count} paket</td>
          <td class="text-muted">${escapeHtml(rel.note)}</td>
          <td style="text-align:right">${actionCell}</td>
        `;
        histBody.appendChild(tr);
      });
    }
  } catch (_) {}
}

document.getElementById("refreshPublishPlanBtn").addEventListener("click", loadPublishPlan);

document.getElementById("testR2Btn").addEventListener("click", async () => {
  const btn = document.getElementById("testR2Btn");
  btn.disabled = true;
  try {
    const res = await fetch("/api/publish/test-r2", { method: "POST" });
    const data = await res.json();
    showToast(data.message || data.detail || "Test tamamlandı", !res.ok);
  } catch (_) {
    showToast("Bağlantı testi başarısız.", true);
  } finally {
    btn.disabled = false;
  }
});

document.getElementById("dryRunBuildBtn").addEventListener("click", async () => {
  const btn = document.getElementById("dryRunBuildBtn");
  btn.disabled = true;
  try {
    const res = await fetch("/api/publish/dry-run", { method: "POST" });
    const data = await res.json();
    if (!res.ok) {
      showToast(data.detail || "Paket testi başarısız.", true);
      return;
    }
    showToast(
      `Paket testi başarılı: ${data.word_count} kelime ve ${data.archived_media_files} medya dosyası doğrulandı.`
    );
  } catch (_) {
    showToast("Paket testi sırasında hata oluştu.", true);
  } finally {
    btn.disabled = false;
  }
});

function openPublishConfirmModal(action) {
  pendingConfirmAction = action;
  const backdrop = document.getElementById("publishConfirmBackdrop");
  const titleEl = document.getElementById("publishConfirmTitle");
  const bodyEl = document.getElementById("publishConfirmBody");
  const execBtn = document.getElementById("executeConfirmedPublishBtn");

  if (action.type === "publish" && currentPublishPlan) {
    const c = currentPublishPlan.counts;
    const nextV = currentPublishPlan.next_version;
    titleEl.textContent = `v${nextV} sürümü yayınlansın mı?`;
    bodyEl.innerHTML =
      `<p><strong>${c.publish_ready} kelime</strong> ve <strong>${c.package_count} medya paketi</strong> Cloudflare R2'ye gönderilecek. Değişmeyen paketler tekrar yüklenmeyecek.</p>` +
      (c.newly_locked_ids_count > 0
        ? `<p class="mt-8 text-sm">İlk kez yayınlanan ${c.newly_locked_ids_count} kelimenin kimliği kalıcı olarak kilitlenecek.</p>`
        : "");
    execBtn.textContent = `v${nextV} Yayınla`;
  } else if (action.type === "rollback" && currentPublishPlan) {
    const targetV = action.targetVersion;
    const nextV = currentPublishPlan.next_version;
    titleEl.textContent = `v${targetV} sürümüne geri dönülsün mü?`;
    bodyEl.innerHTML = `<p>Uygulama içeriği <strong>v${targetV}</strong> sürümündeki haline döndürülecek (telefonların alabilmesi için R2'de <strong>v${nextV}</strong> numarasıyla yayınlanır).</p>`;
    execBtn.textContent = `v${targetV} Sürümüne Dön`;
  }
  backdrop.classList.remove("hidden");
}

function closePublishConfirmModal() {
  pendingConfirmAction = null;
  document.getElementById("publishConfirmBackdrop").classList.add("hidden");
}

document.getElementById("openPublishConfirmBtn").addEventListener("click", () => {
  openPublishConfirmModal({ type: "publish" });
});

document.getElementById("releasesHistoryTableBody").addEventListener("click", (e) => {
  const rbBtn = e.target.closest("[data-rollback-ver]");
  if (rbBtn) {
    openPublishConfirmModal({ type: "rollback", targetVersion: parseInt(rbBtn.dataset.rollbackVer, 10) });
  }
});

document.getElementById("cancelPublishConfirmBtn").addEventListener("click", closePublishConfirmModal);
document.getElementById("publishConfirmBackdrop").addEventListener("click", (e) => {
  if (e.target.id === "publishConfirmBackdrop") closePublishConfirmModal();
});

document.getElementById("executeConfirmedPublishBtn").addEventListener("click", async () => {
  if (!pendingConfirmAction) return;
  const action = pendingConfirmAction;
  const execBtn = document.getElementById("executeConfirmedPublishBtn");
  execBtn.disabled = true;

  try {
    if (action.type === "publish") {
      const note = document.getElementById("publishNoteInput").value.trim();
      const res = await fetch("/api/publish/execute", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ confirmed: true, note }),
      });
      const data = await res.json();
      closePublishConfirmModal();
      if (!res.ok) {
        showToast(data.detail || "Yayınlama başarısız.", true);
        return;
      }
      document.getElementById("publishNoteInput").value = "";
      showToast(`v${data.version} yayınlandı (${data.word_count} kelime).`);
    } else if (action.type === "rollback") {
      const res = await fetch("/api/publish/rollback", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ confirmed: true, target_version: action.targetVersion }),
      });
      const data = await res.json();
      closePublishConfirmModal();
      if (!res.ok) {
        showToast(data.detail || "Geri dönüş başarısız.", true);
        return;
      }
      showToast(`v${data.restored_from_version} içeriğine geri dönüldü (v${data.new_version}).`);
    }
    await loadPublishPlan();
    await loadWordsList();
  } catch (_) {
    closePublishConfirmModal();
    showToast("Bağlantı hatası.", true);
  } finally {
    execBtn.disabled = false;
  }
});

// İlk açılış
loadValidationSummary();
loadWordsList();
