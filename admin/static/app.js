let currentPreview = null;
let activePreviewTab = "yeni";

// Aşama 2: Kelimeler ekranı durumu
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
let modalMode = "edit"; // "edit" veya "create"

function escapeHtml(value) {
  const s = String(value ?? "");
  return s
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;");
}

function showToast(message, isError = false) {
  const el = document.getElementById("globalToast");
  el.textContent = message;
  el.className = `toast ${isError ? "toast-err" : "toast-ok"}`;
}

function hideToast() {
  document.getElementById("globalToast").className = "toast hidden";
}

// Üst sekme geçişleri
document.querySelectorAll(".tabs .tab").forEach((btn) => {
  btn.addEventListener("click", () => {
    document.querySelectorAll(".tabs .tab").forEach((b) => b.classList.remove("active"));
    btn.classList.add("active");
    const target = btn.dataset.screen;
    const wordsScreen = document.getElementById("screen-words");
    const csvScreen = document.getElementById("screen-csv");
    const mediaScreen = document.getElementById("screen-media");
    const publishScreen = document.getElementById("screen-publish");

    wordsScreen.classList.add("hidden");
    csvScreen.classList.add("hidden");
    mediaScreen.classList.add("hidden");
    publishScreen.classList.add("hidden");

    if (target === "screen-words") {
      wordsScreen.classList.remove("hidden");
      loadWordsList();
    } else if (target === "screen-csv") {
      csvScreen.classList.remove("hidden");
      loadValidationSummary();
    } else if (target === "screen-media") {
      mediaScreen.classList.remove("hidden");
      loadMediaOverview();
    } else if (target === "screen-publish") {
      publishScreen.classList.remove("hidden");
      loadPublishPlan();
    }
  });
});

// ============================================================================
// AŞAMA 2: KELİMELER LİSTESİ, FİLTRELER VE TEK KELİME DÜZENLEME
// ============================================================================

function renderVisualHtml(gorselTip, gorsel) {
  const tip = (gorselTip || "").trim();
  const val = (gorsel || "").trim();
  if (!tip || !val) {
    return `<span class="muted" title="Görselsiz / Soyut">—</span>`;
  }
  if (tip === "renk") {
    const safeColor = /^#[0-9A-Fa-f]{6}$/.test(val) ? val : "#364143";
    return `<span class="visual-color-swatch" style="background:${safeColor}" title="${escapeHtml(val)}"></span>`;
  }
  if (tip === "yazi") {
    return `<span class="visual-text-num">${escapeHtml(val)}</span>`;
  }
  if (tip === "dosya") {
    const src = `/api/media/gorsel/${encodeURIComponent(val)}`;
    return `<img src="${src}" alt="${escapeHtml(val)}" onerror="this.replaceWith(document.createTextNode('🖼️?'))" />`;
  }
  return `<span>${escapeHtml(val)}</span>`;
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

async function loadWordsList() {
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
      showToast(data.detail || "Kelime listesi yüklenemedi.", true);
      return;
    }

    const c = data.counts;
    document.getElementById("wStatTotal").textContent = c.total;
    document.getElementById("wStatReady").textContent = c.publish_ready;
    document.getElementById("wStatMissingAudio").textContent = c.missing_audio;
    document.getElementById("wStatMissingVisual").textContent = c.missing_visual;
    document.getElementById("wStatPassive").textContent = c.passive;
    document.getElementById("wStatIssues").textContent = c.with_errors + c.with_warnings;

    // Seçili hızlı filtre kartını vurgula
    document.querySelectorAll("#wordsQuickStats .mini-stat").forEach((chip) => {
      chip.classList.toggle("active-chip", chip.dataset.quickDurum === wordsState.durum);
    });

    // Seviye ve kategori filtre menülerini güncelle
    updateSelectOptions(
      document.getElementById("filterLevelSelect"),
      data.available_levels || [],
      "Tüm Seviyeler",
      wordsState.seviye
    );
    updateSelectOptions(
      document.getElementById("filterCategorySelect"),
      data.available_categories || [],
      "Tüm Kategoriler",
      wordsState.kategori
    );

    // Düzenleme modalı kategori önerilerini güncelle
    const catList = document.getElementById("categorySuggestions");
    catList.innerHTML = (data.available_categories || [])
      .map((cat) => `<option value="${escapeHtml(cat)}"></option>`)
      .join("");

    wordsState.page = data.page;
    wordsState.totalPages = data.total_pages;
    wordsState.itemsById = {};

    document.getElementById("wordsResultSummary").textContent =
      `Filtreye uyan: ${data.total_filtered} kelime (Toplam: ${c.total})`;

    const startIdx = data.total_filtered === 0 ? 0 : (data.page - 1) * data.page_size + 1;
    const endIdx = Math.min(data.page * data.page_size, data.total_filtered);
    document.getElementById("paginationInfo").textContent =
      `Gösterilen: ${startIdx}–${endIdx} / ${data.total_filtered}`;
    document.getElementById("pageIndicator").textContent = `${data.page} / ${data.total_pages}`;
    document.getElementById("prevPageBtn").disabled = data.page <= 1;
    document.getElementById("nextPageBtn").disabled = data.page >= data.total_pages;

    const tbody = document.getElementById("wordsTableBody");
    tbody.innerHTML = "";

    if (!data.items || data.items.length === 0) {
      tbody.innerHTML = `
        <tr>
          <td colspan="7" class="muted" style="text-align:center; padding:26px;">
            Arama veya filtre kriterlerine uyan kelime bulunamadı.
          </td>
        </tr>`;
      return;
    }

    data.items.forEach((item) => {
      const r = item.row;
      wordsState.itemsById[r.id] = item;

      const lockIcon = item.is_published
        ? ` <span title="Yayınlanmış kilitli ID">🔒</span>`
        : "";

      const formBadge = r.ornek_form
        ? ` <span class="badge badge-muted" title="Örnek cümledeki çekimli biçim">biçim: ${escapeHtml(r.ornek_form)}</span>`
        : "";

      const exampleLine = r.ornek_en
        ? `<div class="word-example-line">${escapeHtml(r.ornek_en)} — <em>${escapeHtml(r.ornek_tr)}</em>${formBadge}</div>`
        : `<div class="word-example-line"><em>Örnek cümle yok</em></div>`;

      // Ses düğmeleri / uyarıları
      const audioParts = [];
      if (item.media.word_audio_ok) {
        audioParts.push(
          `<button type="button" class="audio-pill-btn" data-play-audio="${escapeHtml(r.ses_kelime)}" title="${escapeHtml(r.ses_kelime)}">▶ Kelime</button>`
        );
      } else {
        audioParts.push(`<span class="badge badge-warn">Kelime sesi yok</span>`);
      }

      if (item.media.example_audio_required) {
        if (item.media.example_audio_ok) {
          audioParts.push(
            `<button type="button" class="audio-pill-btn" data-play-audio="${escapeHtml(r.ses_ornek)}" title="${escapeHtml(r.ses_ornek)}">▶ Cümle</button>`
          );
        } else {
          audioParts.push(`<span class="badge badge-warn">Cümle sesi yok</span>`);
        }
      }

      // Durum rozetleri
      const statusParts = [];
      if (!item.is_active) {
        statusParts.push(`<span class="badge badge-muted">Pasif</span>`);
      } else if (item.publish_ready) {
        statusParts.push(`<span class="badge badge-ok">Yayına Hazır</span>`);
      } else {
        statusParts.push(`<span class="badge badge-warn">Yayınlanmaz</span>`);
      }

      if (item.errors.length > 0) {
        statusParts.push(
          `<div style="color:#FCA5A5; font-size:0.78rem; margin-top:3px;">${item.errors.map(escapeHtml).join("<br/>")}</div>`
        );
      }
      if (item.warnings.length > 0) {
        statusParts.push(
          `<div style="color:#7DD3FC; font-size:0.78rem; margin-top:3px;">${item.warnings.map(escapeHtml).join("<br/>")}</div>`
        );
      }

      const toggleLabel = item.is_active ? "Pasife Al" : "Aktif Et";

      const trEl = document.createElement("tr");
      if (!item.is_active) trEl.classList.add("row-passive");
      trEl.innerHTML = `
        <td><code>${escapeHtml(r.id)}</code>${lockIcon}</td>
        <td><div class="visual-cell">${renderVisualHtml(r.gorsel_tip, r.gorsel)}</div></td>
        <td>
          <div><strong>${escapeHtml(r.en)}</strong> <span class="muted">(${escapeHtml(r.pos)})</span> — ${escapeHtml(r.tr)}</div>
          ${exampleLine}
        </td>
        <td><span class="badge badge-info">${escapeHtml(r.seviye)}</span> · ${escapeHtml(r.kategori)}</td>
        <td>${audioParts.join(" ")}</td>
        <td>${statusParts.join(" ")}</td>
        <td>
          <div class="action-btns">
            <button type="button" class="btn btn-secondary btn-sm" data-edit-id="${escapeHtml(r.id)}">Düzenle</button>
            <button type="button" class="btn btn-passive-toggle btn-sm" data-toggle-id="${escapeHtml(r.id)}" data-next-active="${item.is_active ? "0" : "1"}">${toggleLabel}</button>
          </div>
        </td>
      `;
      tbody.appendChild(trEl);
    });
  } catch (err) {
    showToast("Sunucu bağlantı hatası: " + err.message, true);
  }
}

// Tablo üstü tıklamalar (Ses çal / Düzenle / Pasife Al)
document.getElementById("wordsTableBody").addEventListener("click", async (e) => {
  const playBtn = e.target.closest("[data-play-audio]");
  if (playBtn) {
    const file = playBtn.dataset.playAudio;
    const player = document.getElementById("sharedAudioPlayer");
    player.src = `/api/media/ses/${encodeURIComponent(file)}`;
    player.play().catch(() => {
      showToast(`Ses dosyası çalınamadı: ${file}`, true);
    });
    return;
  }

  const editBtn = e.target.closest("[data-edit-id]");
  if (editBtn) {
    const id = editBtn.dataset.editId;
    const item = wordsState.itemsById[id];
    if (item) openWordModal("edit", item);
    return;
  }

  const toggleBtn = e.target.closest("[data-toggle-id]");
  if (toggleBtn) {
    const id = toggleBtn.dataset.toggleId;
    const nextActive = toggleBtn.dataset.nextActive === "1";
    await toggleWordActive(id, nextActive);
  }
});

async function toggleWordActive(wordId, isActive) {
  hideToast();
  try {
    const res = await fetch(`/api/words/${encodeURIComponent(wordId)}/active`, {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ is_active: isActive }),
    });
    const data = await res.json();
    if (!res.ok) {
      showToast(data.detail || "Durum güncellenemedi.", true);
      return;
    }
    const label = isActive ? "aktif edildi" : "pasife alındı (silinmedi, yayına girmeyecek)";
    showToast(`${wordId} (${data.item.row.en}) ${label}. Yedek: ${data.backup_file || "-"}`);
    await loadWordsList();
  } catch (err) {
    showToast("Bağlantı hatası: " + err.message, true);
  }
}

// Arama & Filtre olayları
document.getElementById("filterSearchInput").addEventListener("input", (e) => {
  clearTimeout(searchDebounceTimer);
  searchDebounceTimer = setTimeout(() => {
    wordsState.q = e.target.value.trim();
    wordsState.page = 1;
    loadWordsList();
  }, 180);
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

document.getElementById("filterStatusSelect").addEventListener("change", (e) => {
  wordsState.durum = e.target.value;
  wordsState.page = 1;
  loadWordsList();
});

document.querySelectorAll("#wordsQuickStats .mini-stat").forEach((chip) => {
  chip.addEventListener("click", () => {
    const d = chip.dataset.quickDurum;
    wordsState.durum = d;
    document.getElementById("filterStatusSelect").value = d;
    wordsState.page = 1;
    loadWordsList();
  });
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
  document.getElementById("filterStatusSelect").value = "";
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

// Tekil Kelime Düzenleme / Ekleme Modalı
function updateModalVisualPreview() {
  const tip = document.getElementById("editGorselTip").value;
  const val = document.getElementById("editGorsel").value;
  const gorselInput = document.getElementById("editGorsel");
  gorselInput.disabled = tip === "";
  if (tip === "") {
    gorselInput.value = "";
  }
  document.getElementById("editVisualPreview").innerHTML = renderVisualHtml(
    tip,
    gorselInput.value
  );
}

document.getElementById("editGorselTip").addEventListener("change", updateModalVisualPreview);
document.getElementById("editGorsel").addEventListener("input", updateModalVisualPreview);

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
  const backdrop = document.getElementById("wordModalBackdrop");
  const errBox = document.getElementById("modalErrorBox");
  const pubNotice = document.getElementById("modalPublishedNotice");
  const enInput = document.getElementById("editEn");

  errBox.classList.add("hidden");
  backdrop.classList.remove("hidden");

  if (mode === "create") {
    document.getElementById("modalTitle").textContent = "Yeni Kelime Ekle";
    document.getElementById("modalSubtitle").textContent =
      "Yeni kelime için sıradaki boş ID otomatik atanır.";
    pubNotice.classList.add("hidden");
    enInput.readOnly = false;

    document.getElementById("editWordId").value = "";
    enInput.value = "";
    document.getElementById("editTr").value = "";
    document.getElementById("editPos").value = "isim";
    document.getElementById("editSeviye").value = "A1";
    document.getElementById("editKategori").value = "";
    document.getElementById("editAktif").value = "1";
    document.getElementById("editGorselTip").value = "";
    document.getElementById("editGorsel").value = "";
    document.getElementById("editOrnekEn").value = "";
    document.getElementById("editOrnekTr").value = "";
    document.getElementById("editOrnekForm").value = "";
    document.getElementById("editAltSiralar").value = "";
    document.getElementById("editSesKelime").value = "";
    document.getElementById("editSesOrnek").value = "";
  } else {
    const r = item.row;
    document.getElementById("modalTitle").textContent = `Kelime Düzenle: ${r.id}`;
    document.getElementById("modalSubtitle").textContent = `Satır ${item.line_no} · ID değiştirilemez`;

    if (item.is_published) {
      pubNotice.classList.remove("hidden");
      enInput.readOnly = true;
    } else {
      pubNotice.classList.add("hidden");
      enInput.readOnly = false;
    }

    document.getElementById("editWordId").value = r.id;
    enInput.value = r.en || "";
    document.getElementById("editTr").value = r.tr || "";
    document.getElementById("editPos").value = r.pos || "";
    document.getElementById("editSeviye").value = r.seviye || "A1";
    document.getElementById("editKategori").value = r.kategori || "";
    document.getElementById("editAktif").value = r.aktif === "0" ? "0" : "1";
    document.getElementById("editGorselTip").value = r.gorsel_tip || "";
    document.getElementById("editGorsel").value = r.gorsel || "";
    document.getElementById("editOrnekEn").value = r.ornek_en || "";
    document.getElementById("editOrnekTr").value = r.ornek_tr || "";
    document.getElementById("editOrnekForm").value = r.ornek_form || "";
    document.getElementById("editAltSiralar").value = r.alt_siralar || "";
    document.getElementById("editSesKelime").value = r.ses_kelime || "";
    document.getElementById("editSesOrnek").value = r.ses_ornek || "";
  }

  updateModalVisualPreview();
}

function closeWordModal() {
  document.getElementById("wordModalBackdrop").classList.add("hidden");
}

document.getElementById("addNewWordBtn").addEventListener("click", () => openWordModal("create"));
document.getElementById("closeModalBtn").addEventListener("click", closeWordModal);
document.getElementById("cancelModalBtn").addEventListener("click", closeWordModal);

document.getElementById("wordEditForm").addEventListener("submit", async (e) => {
  e.preventDefault();
  const errBox = document.getElementById("modalErrorBox");
  const saveBtn = document.getElementById("saveWordBtn");
  errBox.classList.add("hidden");

  const wordId = document.getElementById("editWordId").value;
  const payload = {
    id: wordId || null,
    en: document.getElementById("editEn").value.trim(),
    tr: document.getElementById("editTr").value.trim(),
    pos: document.getElementById("editPos").value.trim(),
    seviye: document.getElementById("editSeviye").value,
    kategori: document.getElementById("editKategori").value.trim(),
    aktif: document.getElementById("editAktif").value,
    gorsel_tip: document.getElementById("editGorselTip").value,
    gorsel: document.getElementById("editGorsel").value.trim(),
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
    const savedRow = data.item.row;
    const warnSuffix =
      data.item.warnings && data.item.warnings.length > 0
        ? ` · Not: ${data.item.warnings.join(" ")}`
        : "";
    showToast(
      `Kaydedildi: ${savedRow.id} (${savedRow.en} - ${savedRow.tr}). Yedek: ${data.backup_file || "-"}${warnSuffix}`
    );
    await loadWordsList();
  } catch (err) {
    errBox.textContent = "Sunucu bağlantı hatası: " + err.message;
    errBox.classList.remove("hidden");
  } finally {
    saveBtn.disabled = false;
  }
});

// ============================================================================
// AŞAMA 1: CSV DOĞRULAMA ÖZETİ VE ÖNİZLEMELİ YÜKLEME
// ============================================================================

async function loadValidationSummary() {
  try {
    const res = await fetch("/api/validation-summary");
    const data = await res.json();
    if (!res.ok) {
      showToast(data.detail || "Doğrulama özeti alınamadı.", true);
      return;
    }

    const vBadge = document.getElementById("versionBadge");
    vBadge.textContent =
      data.current_version > 0
        ? `Yayın Sürümü: v${data.current_version} (${data.published_id_count} kilitli ID)`
        : "Yayın Sürümü: Henüz yayınlanmadı";

    document.getElementById("csvPathText").textContent = data.csv_exists
      ? `Kaynak dosya: ${data.csv_path}`
      : `Kaynak dosya henüz bulunamadı (${data.csv_path})`;

    const c = data.counts;
    document.getElementById("statTotal").textContent = c.total;
    document.getElementById("statReady").textContent = c.publish_ready;
    document.getElementById("statActivePassive").textContent = `${c.active} / ${c.passive}`;
    document.getElementById("statMissingAudio").textContent = c.missing_audio;
    document.getElementById("statMissingVisual").textContent = c.missing_visual;
    document.getElementById("statErrors").textContent = c.with_errors;
    document.getElementById("statWarnings").textContent = c.with_warnings;

    const flaggedSection = document.getElementById("flaggedSection");
    const allCleanBanner = document.getElementById("allCleanBanner");
    const tbody = document.getElementById("flaggedTableBody");
    tbody.innerHTML = "";

    if (data.flagged_items && data.flagged_items.length > 0) {
      flaggedSection.classList.remove("hidden");
      allCleanBanner.classList.add("hidden");

      data.flagged_items.forEach((item) => {
        const badges = [];
        const details = [];

        if (!item.is_active) {
          badges.push(`<span class="badge badge-muted">Pasif</span>`);
          details.push("Pasife alınmış (yayına girmez).");
        }
        if (item.errors.length > 0) {
          badges.push(`<span class="badge badge-err">Hatalı</span>`);
          item.errors.forEach((e) => details.push(`Hata: ${escapeHtml(e)}`));
        }
        if (item.missing_audio.length > 0) {
          badges.push(`<span class="badge badge-warn">Eksik Ses</span>`);
          item.missing_audio.forEach((m) => details.push(`${escapeHtml(m)} (yayınlanmaz)`));
        }
        if (item.warnings.length > 0) {
          badges.push(`<span class="badge badge-info">Uyarı</span>`);
          item.warnings.forEach((w) => details.push(`Uyarı: ${escapeHtml(w)}`));
        }

        const tr = document.createElement("tr");
        tr.innerHTML = `
          <td>${item.line_no}</td>
          <td><code>${escapeHtml(item.id)}</code></td>
          <td><strong>${escapeHtml(item.en)}</strong> <span class="muted">(${escapeHtml(item.pos)})</span></td>
          <td>${escapeHtml(item.tr)}</td>
          <td>${badges.join(" ")}</td>
          <td>${details.join("<br/>")}</td>
        `;
        tbody.appendChild(tr);
      });
    } else {
      flaggedSection.classList.add("hidden");
      if (c.total > 0) {
        allCleanBanner.classList.remove("hidden");
      } else {
        allCleanBanner.classList.add("hidden");
      }
    }

    const bList = document.getElementById("backupsList");
    bList.innerHTML = "";
    if (!data.recent_backups || data.recent_backups.length === 0) {
      bList.innerHTML = `<li><span>Henüz kayıt yedeği alınmadı (ilk kayıtta otomatik oluşturulur).</span></li>`;
    } else {
      data.recent_backups.forEach((b) => {
        const li = document.createElement("li");
        li.innerHTML = `<span><code>${escapeHtml(b.name)}</code></span><span>${escapeHtml(b.created_at)} · ${b.size_kb} KB</span>`;
        bList.appendChild(li);
      });
    }
  } catch (err) {
    showToast("Sunucuya bağlanılamadı: " + err.message, true);
  }
}

document.getElementById("refreshSummaryBtn").addEventListener("click", () => {
  hideToast();
  loadValidationSummary();
});

const dropZone = document.getElementById("csvDropZone");
const fileInput = document.getElementById("csvFileInput");
const pickCsvBtn = document.getElementById("pickCsvBtn");

pickCsvBtn.addEventListener("click", (e) => {
  e.stopPropagation();
  fileInput.click();
});

dropZone.addEventListener("click", () => fileInput.click());

dropZone.addEventListener("dragover", (e) => {
  e.preventDefault();
  dropZone.classList.add("dragover");
});

dropZone.addEventListener("dragleave", () => {
  dropZone.classList.remove("dragover");
});

dropZone.addEventListener("drop", (e) => {
  e.preventDefault();
  dropZone.classList.remove("dragover");
  if (e.dataTransfer.files && e.dataTransfer.files.length > 0) {
    uploadCsvForPreview(e.dataTransfer.files[0]);
  }
});

fileInput.addEventListener("change", () => {
  if (fileInput.files && fileInput.files.length > 0) {
    uploadCsvForPreview(fileInput.files[0]);
    fileInput.value = "";
  }
});

async function uploadCsvForPreview(file) {
  hideToast();
  const formData = new FormData();
  formData.append("file", file);

  try {
    const res = await fetch("/api/csv/preview", {
      method: "POST",
      body: formData,
    });
    const data = await res.json();
    if (!res.ok) {
      showToast(data.detail || "CSV okunamadı.", true);
      return;
    }
    currentPreview = data;
    renderPreview(data);
  } catch (err) {
    showToast("CSV yükleme hatası: " + err.message, true);
  }
}

function renderPreview(data) {
  const container = document.getElementById("previewContainer");
  container.classList.remove("hidden");

  document.getElementById("previewFileTitle").textContent = `Önizleme: ${data.filename}`;

  const notesList = document.getElementById("previewNotesList");
  notesList.innerHTML = "";
  (data.notes || []).forEach((note) => {
    const li = document.createElement("li");
    li.textContent = note;
    notesList.appendChild(li);
  });

  const s = data.summary;
  document.getElementById("pCountYeni").textContent = s.yeni;
  document.getElementById("pCountDegisecek").textContent = s.degisecek;
  document.getElementById("pCountTekrar").textContent = s.tekrar;
  document.getElementById("pCountHatali").textContent = s.hatali;

  document.getElementById("previewExtraSummary").textContent =
    `Birebir aynı (değişmeyen): ${s.degismeyen} satır · ` +
    `Bu CSV'de yer almayan mevcut ${s.korunan_mevcut} kelime olduğu gibi korunacak (silme yapılmaz).`;

  if (s.hatali > 0) activePreviewTab = "hatali";
  else if (s.yeni > 0) activePreviewTab = "yeni";
  else if (s.degisecek > 0) activePreviewTab = "degisecek";
  else if (s.tekrar > 0) activePreviewTab = "tekrar";
  else activePreviewTab = "yeni";

  updatePreviewTabButtons();
  renderPreviewTabTable();
  updateSaveButtonState();
}

function updatePreviewTabButtons() {
  document.querySelectorAll("#previewTabs .ptab").forEach((btn) => {
    btn.classList.toggle("active", btn.dataset.ptab === activePreviewTab);
  });
}

document.querySelectorAll("#previewTabs .ptab").forEach((btn) => {
  btn.addEventListener("click", () => {
    activePreviewTab = btn.dataset.ptab;
    updatePreviewTabButtons();
    renderPreviewTabTable();
  });
});

function renderPreviewTabTable() {
  const wrap = document.getElementById("previewTabContent");
  if (!currentPreview) {
    wrap.innerHTML = "";
    return;
  }

  if (activePreviewTab === "yeni") {
    const list = currentPreview.yeni;
    if (list.length === 0) {
      wrap.innerHTML = `<div style="padding:16px" class="muted">Yeni eklenecek kelime yok.</div>`;
      return;
    }
    const rowsHtml = list
      .map((item) => {
        const warnHtml =
          item.warnings && item.warnings.length
            ? item.warnings.map((w) => `<span class="badge badge-warn">${escapeHtml(w)}</span>`).join("<br/>")
            : `<span class="badge badge-ok">Tam</span>`;
        const idBadge = item.auto_id ? ` <span class="badge badge-info">otomatik</span>` : "";
        return `
          <tr>
            <td>${item.line_no}</td>
            <td><code>${escapeHtml(item.id)}</code>${idBadge}</td>
            <td><strong>${escapeHtml(item.en)}</strong> (${escapeHtml(item.pos)})</td>
            <td>${escapeHtml(item.tr)}</td>
            <td>${escapeHtml(item.seviye)} · ${escapeHtml(item.kategori)}</td>
            <td>${warnHtml}</td>
          </tr>`;
      })
      .join("");
    wrap.innerHTML = `
      <table>
        <thead>
          <tr><th>Satır</th><th>ID</th><th>İngilizce (Tür)</th><th>Türkçe</th><th>Seviye / Kategori</th><th>Not / Uyarı</th></tr>
        </thead>
        <tbody>${rowsHtml}</tbody>
      </table>`;
  } else if (activePreviewTab === "degisecek") {
    const list = currentPreview.degisecek;
    if (list.length === 0) {
      wrap.innerHTML = `<div style="padding:16px" class="muted">Güncellenecek mevcut kelime yok.</div>`;
      return;
    }
    const rowsHtml = list
      .map((item) => {
        const diffs = item.changes
          .map(
            (ch) =>
              `<span class="diff-chip"><strong>${escapeHtml(ch.field)}:</strong> ` +
              `<span class="diff-old">${escapeHtml(ch.old || "(boş)")}</span> → ` +
              `<span class="diff-new">${escapeHtml(ch.new || "(boş)")}</span></span>`
          )
          .join(" ");
        return `
          <tr>
            <td>${item.line_no}</td>
            <td><code>${escapeHtml(item.id)}</code></td>
            <td><strong>${escapeHtml(item.en)}</strong> (${escapeHtml(item.pos)})</td>
            <td>${diffs}</td>
          </tr>`;
      })
      .join("");
    wrap.innerHTML = `
      <table>
        <thead>
          <tr><th>Satır</th><th>ID</th><th>Kelime</th><th>Değişecek Alanlar (Eski → Yeni)</th></tr>
        </thead>
        <tbody>${rowsHtml}</tbody>
      </table>`;
  } else if (activePreviewTab === "tekrar") {
    const list = currentPreview.tekrar;
    if (list.length === 0) {
      wrap.innerHTML = `<div style="padding:16px" class="muted">Tekrar eden (aynı en + pos) satır yok.</div>`;
      return;
    }
    const rowsHtml = list
      .map(
        (item) => `
          <tr>
            <td>${item.line_no}</td>
            <td><code>${escapeHtml(item.id)}</code></td>
            <td><strong>${escapeHtml(item.en)}</strong> (${escapeHtml(item.pos)})</td>
            <td>${escapeHtml(item.tr)}</td>
            <td><span class="badge badge-warn">${escapeHtml(item.reason)}</span></td>
          </tr>`
      )
      .join("");
    wrap.innerHTML = `
      <table>
        <thead>
          <tr><th>Satır</th><th>ID</th><th>İngilizce (Tür)</th><th>Türkçe</th><th>Tekrar Nedeni</th></tr>
        </thead>
        <tbody>${rowsHtml}</tbody>
      </table>`;
  } else if (activePreviewTab === "hatali") {
    const list = currentPreview.hatali;
    if (list.length === 0) {
      wrap.innerHTML = `<div style="padding:16px" class="muted">Hatalı satır bulunmadı.</div>`;
      return;
    }
    const rowsHtml = list
      .map(
        (item) => `
          <tr>
            <td>${item.line_no}</td>
            <td><code>${escapeHtml(item.id || "-")}</code></td>
            <td><strong>${escapeHtml(item.en || "-")}</strong></td>
            <td>${escapeHtml(item.tr || "-")}</td>
            <td>${item.errors.map((e) => `<div style="color:#FCA5A5">• ${escapeHtml(e)}</div>`).join("")}</td>
          </tr>`
      )
      .join("");
    wrap.innerHTML = `
      <table>
        <thead>
          <tr><th>Satır</th><th>ID</th><th>İngilizce</th><th>Türkçe</th><th>Hata Açıklaması</th></tr>
        </thead>
        <tbody>${rowsHtml}</tbody>
      </table>`;
  }
}

const skipCheckbox = document.getElementById("allowSkipInvalidCheckbox");
skipCheckbox.addEventListener("change", updateSaveButtonState);

function updateSaveButtonState() {
  const saveBtn = document.getElementById("confirmSaveCsvBtn");
  const skipBox = document.getElementById("skipInvalidBox");

  if (!currentPreview) {
    saveBtn.disabled = true;
    skipBox.classList.add("hidden");
    return;
  }

  const s = currentPreview.summary;
  const hasValidChanges = s.kaydedilecek_toplam > 0;
  const hasSkippedIssues = s.hatali > 0 || s.tekrar > 0;

  document.getElementById("validSaveCountText").textContent = s.kaydedilecek_toplam;

  if (hasValidChanges && hasSkippedIssues) {
    skipBox.classList.remove("hidden");
    saveBtn.disabled = !skipCheckbox.checked;
  } else {
    skipBox.classList.add("hidden");
    skipCheckbox.checked = false;
    saveBtn.disabled = !hasValidChanges;
  }

  saveBtn.textContent = hasValidChanges
    ? `Onayla ve Kaydet (${s.yeni} yeni, ${s.degisecek} değişecek · Yedek Alınır)`
    : "Kaydedilecek Yeni veya Değişen Kelime Yok";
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
  btn.textContent = "Yedek alınıyor ve kaydediliyor...";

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
      showToast(data.detail || "Kaydetme başarısız.", true);
      updateSaveButtonState();
      return;
    }

    currentPreview = null;
    skipCheckbox.checked = false;
    document.getElementById("previewContainer").classList.add("hidden");

    const backupNote = data.backup_file ? ` (Yedek: ${data.backup_file})` : "";
    showToast(
      `Başarıyla kaydedildi: ${data.saved_new} yeni eklendi, ${data.saved_updated} kelime güncellendi. Toplam: ${data.total_words} kelime.${backupNote}`,
      false
    );
    await loadValidationSummary();
    await loadWordsList();
  } catch (err) {
    showToast("Kaydetme sırasında bağlantı hatası: " + err.message, true);
    updateSaveButtonState();
  }
});

// ============================================================================
// AŞAMA 3: MEDYA TOPLU SÜRÜKLE-BIRAK VE KELİME EŞLEŞTİRME
// ============================================================================

let currentMediaPreview = null;
let activeMediaTab = "eslesen";
let mediaSelections = {}; // file_id -> Set(word_id)
let mediaWordOptions = [];

async function loadMediaOverview() {
  try {
    const res = await fetch("/api/media/overview");
    const data = await res.json();
    if (!res.ok) {
      showToast(data.detail || "Medya özeti alınamadı.", true);
      return;
    }

    mediaWordOptions = data.word_options || [];

    document.getElementById("mStatAudioFiles").textContent = data.disk_audio_count;
    document.getElementById("mStatImageFiles").textContent = data.disk_image_count;
    document.getElementById("mStatMissingWords").textContent = (data.missing_media_words || []).length;
    const totalOrphans = (data.orphan_audio || []).length + (data.orphan_images || []).length;
    document.getElementById("mStatOrphans").textContent = totalOrphans;

    const emptyBanner = document.getElementById("missingMediaEmptyBanner");
    const tableWrap = document.getElementById("missingMediaTableWrap");
    const tbody = document.getElementById("missingMediaTableBody");
    tbody.innerHTML = "";

    if (!data.missing_media_words || data.missing_media_words.length === 0) {
      emptyBanner.classList.remove("hidden");
      tableWrap.classList.add("hidden");
    } else {
      emptyBanner.classList.add("hidden");
      tableWrap.classList.remove("hidden");
      data.missing_media_words.forEach((w) => {
        const passiveTag = w.is_active ? "" : ` <span class="badge badge-muted">Pasif</span>`;
        const expectedHtml = (w.expected_files || [])
          .map((f) => `<code>${escapeHtml(f)}</code>`)
          .join(" ");
        const tr = document.createElement("tr");
        tr.innerHTML = `
          <td><code>${escapeHtml(w.id)}</code>${passiveTag}</td>
          <td><strong>${escapeHtml(w.en)}</strong> <span class="muted">(${escapeHtml(w.pos)})</span></td>
          <td>${escapeHtml(w.tr)}</td>
          <td>${expectedHtml}</td>
          <td>${(w.details || []).map(escapeHtml).join("<br/>")}</td>
        `;
        tbody.appendChild(tr);
      });
    }

    const orphanSec = document.getElementById("orphanFilesSection");
    const orphanListEl = document.getElementById("orphanFilesList");
    const allOrphans = [
      ...(data.orphan_audio || []).map((f) => `ses/${f}`),
      ...(data.orphan_images || []).map((f) => `gorsel/${f}`),
    ];
    if (allOrphans.length > 0) {
      orphanSec.classList.remove("hidden");
      orphanListEl.innerHTML = allOrphans.map((f) => `<code>${escapeHtml(f)}</code>`).join(" · ");
    } else {
      orphanSec.classList.add("hidden");
    }
  } catch (err) {
    showToast("Medya özeti yüklenemedi: " + err.message, true);
  }
}

document.getElementById("refreshMediaOverviewBtn").addEventListener("click", () => {
  hideToast();
  loadMediaOverview();
});

const mediaDropZone = document.getElementById("mediaDropZone");
const mediaFileInput = document.getElementById("mediaFileInput");
const pickMediaBtn = document.getElementById("pickMediaBtn");

pickMediaBtn.addEventListener("click", (e) => {
  e.stopPropagation();
  mediaFileInput.click();
});

mediaDropZone.addEventListener("click", () => mediaFileInput.click());

mediaDropZone.addEventListener("dragover", (e) => {
  e.preventDefault();
  mediaDropZone.classList.add("dragover");
});

mediaDropZone.addEventListener("dragleave", () => {
  mediaDropZone.classList.remove("dragover");
});

mediaDropZone.addEventListener("drop", (e) => {
  e.preventDefault();
  mediaDropZone.classList.remove("dragover");
  if (e.dataTransfer.files && e.dataTransfer.files.length > 0) {
    uploadMediaForPreview(e.dataTransfer.files);
  }
});

mediaFileInput.addEventListener("change", () => {
  if (mediaFileInput.files && mediaFileInput.files.length > 0) {
    uploadMediaForPreview(mediaFileInput.files);
    mediaFileInput.value = "";
  }
});

async function uploadMediaForPreview(fileList) {
  hideToast();
  if (currentMediaPreview && currentMediaPreview.batch_id) {
    fetch("/api/media/cancel", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ batch_id: currentMediaPreview.batch_id }),
    }).catch(() => {});
  }

  const formData = new FormData();
  Array.from(fileList).forEach((f) => formData.append("files", f));

  try {
    const res = await fetch("/api/media/preview", {
      method: "POST",
      body: formData,
    });
    const data = await res.json();
    if (!res.ok) {
      showToast(data.detail || "Medya dosyaları incelenemedi.", true);
      return;
    }

    currentMediaPreview = data;
    mediaSelections = {};

    // Tekil eşleşenleri varsayılan olarak seç
    (data.eslesen || []).forEach((item) => {
      mediaSelections[item.file_id] = new Set([item.word.id]);
    });
    // Tür seçimi bekleyenlerde (ör. book isim/fiil) kullanıcının bilinçli seçmesi için boş başlat
    (data.secim_bekleyen || []).forEach((item) => {
      mediaSelections[item.file_id] = new Set();
    });
    // Eşleşmeyenlerde varsayılan "Atla" (boş)
    (data.eslesmeyen || []).forEach((item) => {
      mediaSelections[item.file_id] = new Set();
    });

    renderMediaPreview(data);
  } catch (err) {
    showToast("Medya yükleme hatası: " + err.message, true);
  }
}

function renderMediaPreview(data) {
  document.getElementById("mediaPreviewContainer").classList.remove("hidden");
  const s = data.summary;

  document.getElementById("mCountEslesen").textContent = s.eslesen;
  document.getElementById("mCountSecim").textContent = s.secim_bekleyen;
  document.getElementById("mCountEslesmeyen").textContent = s.eslesmeyen;

  document.getElementById("mediaPreviewSummaryText").textContent =
    `Toplam ${s.toplam} dosya incelendi: ${s.eslesen} doğrudan eşleşti, ` +
    `${s.secim_bekleyen} dosyada tür seçimi gerekiyor, ${s.eslesmeyen} dosya eşleşmedi.`;

  if (s.secim_bekleyen > 0) activeMediaTab = "secim_bekleyen";
  else if (s.eslesen > 0) activeMediaTab = "eslesen";
  else activeMediaTab = "eslesmeyen";

  updateMediaTabButtons();
  renderMediaTabTable();
  updateMediaSaveButton();
}

function updateMediaTabButtons() {
  document.querySelectorAll("#mediaPreviewTabs .ptab").forEach((btn) => {
    btn.classList.toggle("active", btn.dataset.mptab === activeMediaTab);
  });
}

document.querySelectorAll("#mediaPreviewTabs .ptab").forEach((btn) => {
  btn.addEventListener("click", () => {
    activeMediaTab = btn.dataset.mptab;
    updateMediaTabButtons();
    renderMediaTabTable();
  });
});

function formatBytes(bytes) {
  if (bytes < 1024) return `${bytes} B`;
  return `${(bytes / 1024).toFixed(1)} KB`;
}

function renderMediaTabTable() {
  const wrap = document.getElementById("mediaPreviewTabContent");
  if (!currentMediaPreview) {
    wrap.innerHTML = "";
    return;
  }

  if (activeMediaTab === "eslesen") {
    const list = currentMediaPreview.eslesen || [];
    if (list.length === 0) {
      wrap.innerHTML = `<div style="padding:16px" class="muted">Doğrudan eşleşen dosya yok.</div>`;
      return;
    }
    const rowsHtml = list
      .map((item) => {
        const checked = mediaSelections[item.file_id]?.has(item.word.id) ? "checked" : "";
        const warnHtml =
          item.warnings && item.warnings.length
            ? item.warnings.map((w) => `<div class="muted" style="color:#FCD34D">• ${escapeHtml(w)}</div>`).join("")
            : `<span class="badge badge-ok">Yeni Eşleşme</span>`;
        return `
          <tr>
            <td>
              <input type="checkbox" data-mfile="${escapeHtml(item.file_id)}" data-mword="${escapeHtml(item.word.id)}" ${checked} />
            </td>
            <td><code>${escapeHtml(item.filename)}</code> <span class="muted">(${formatBytes(item.size_bytes)})</span></td>
            <td><strong>${escapeHtml(item.word.id)}</strong> — ${escapeHtml(item.word.en)} (${escapeHtml(item.word.pos)}: ${escapeHtml(item.word.tr)})</td>
            <td><span class="badge badge-info">${escapeHtml(item.target_label)}</span></td>
            <td>${warnHtml}</td>
          </tr>`;
      })
      .join("");
    wrap.innerHTML = `
      <table>
        <thead>
          <tr><th>Seç</th><th>Dosya</th><th>Eşleşen Kelime</th><th>Atanacak Alan</th><th>Bilgi</th></tr>
        </thead>
        <tbody>${rowsHtml}</tbody>
      </table>`;
  } else if (activeMediaTab === "secim_bekleyen") {
    const list = currentMediaPreview.secim_bekleyen || [];
    if (list.length === 0) {
      wrap.innerHTML = `<div style="padding:16px" class="muted">Tür seçimi bekleyen çakışmalı dosya yok.</div>`;
      return;
    }
    const rowsHtml = list
      .map((item) => {
        const selSet = mediaSelections[item.file_id] || new Set();
        const candsHtml = item.candidates
          .map((c) => {
            const isChecked = selSet.has(c.id) ? "checked" : "";
            const needBadge = c.needs_file
              ? `<span class="badge badge-warn">eksik</span>`
              : `<span class="badge badge-muted">mevcut: ${escapeHtml(c.current_desc)}</span>`;
            return `
              <label class="candidate-option">
                <input type="checkbox" data-mfile="${escapeHtml(item.file_id)}" data-mword="${escapeHtml(c.id)}" ${isChecked} />
                <span><code>${escapeHtml(c.id)}</code> — <strong>${escapeHtml(c.en)}</strong> (${escapeHtml(c.pos)}: ${escapeHtml(c.tr)}) ${needBadge}</span>
              </label>`;
          })
          .join("");

        return `
          <tr>
            <td>
              <code>${escapeHtml(item.filename)}</code>
              <div class="muted">${escapeHtml(item.target_label)}</div>
              <button type="button" class="link-btn mt-8" data-select-all-cands="${escapeHtml(item.file_id)}">Tüm türleri seç</button>
            </td>
            <td>
              <div style="color:#FCD34D; font-size:0.83rem; margin-bottom:6px;">
                ⚠ ${(item.warnings || []).map(escapeHtml).join(" ")}
              </div>
              <div class="candidate-list">${candsHtml}</div>
            </td>
          </tr>`;
      })
      .join("");
    wrap.innerHTML = `
      <table>
        <thead>
          <tr><th>Dosya</th><th>Hangi Kelimeye (veya Kelimelere) Atansın?</th></tr>
        </thead>
        <tbody>${rowsHtml}</tbody>
      </table>`;
  } else if (activeMediaTab === "eslesmeyen") {
    const list = currentMediaPreview.eslesmeyen || [];
    if (list.length === 0) {
      wrap.innerHTML = `<div style="padding:16px" class="muted">Eşleşmeyen dosya yok!</div>`;
      return;
    }
    const optionsHtml = mediaWordOptions
      .map((o) => `<option value="${escapeHtml(o.id)}">${escapeHtml(o.label)}</option>`)
      .join("");

    const rowsHtml = list
      .map((item) => {
        const currentSelected = Array.from(mediaSelections[item.file_id] || [])[0] || "";
        const manualBox = item.can_manual_assign
          ? `<select data-manual-file="${escapeHtml(item.file_id)}">
               <option value="">Atla (Yükleme)</option>
               ${optionsHtml}
             </select>`
          : `<span class="muted">Yüklenemez</span>`;
        return `
          <tr>
            <td><code>${escapeHtml(item.filename)}</code> <span class="muted">(${formatBytes(item.size_bytes)})</span></td>
            <td><span class="badge badge-err">${escapeHtml(item.reason)}</span></td>
            <td style="min-width:250px">${manualBox}</td>
          </tr>`;
      })
      .join("");
    wrap.innerHTML = `
      <table>
        <thead>
          <tr><th>Eşleşmeyen Dosya</th><th>Neden Eşleşmedi?</th><th>İsteğe Bağlı Elle Eşleştir</th></tr>
        </thead>
        <tbody>${rowsHtml}</tbody>
      </table>`;

    // Elle daha önce seçilmiş değerleri geri yükle
    wrap.querySelectorAll("[data-manual-file]").forEach((sel) => {
      const fid = sel.dataset.manualFile;
      const val = Array.from(mediaSelections[fid] || [])[0] || "";
      sel.value = val;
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
    const fid = sel.dataset.manualFile;
    mediaSelections[fid] = sel.value ? new Set([sel.value]) : new Set();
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

function countSelectedMediaFiles() {
  let fileCount = 0;
  let linkCount = 0;
  Object.values(mediaSelections).forEach((setObj) => {
    if (setObj && setObj.size > 0) {
      fileCount++;
      linkCount += setObj.size;
    }
  });
  return { fileCount, linkCount };
}

function updateMediaSaveButton() {
  const btn = document.getElementById("confirmSaveMediaBtn");
  const { fileCount, linkCount } = countSelectedMediaFiles();
  btn.disabled = fileCount === 0;
  btn.textContent =
    fileCount > 0
      ? `Onayla ve Kaydet (${fileCount} dosya → ${linkCount} kelime bağlantısı)`
      : "Kaydedilecek Eşleşme Seçilmedi";
}

document.getElementById("cancelMediaPreviewBtn").addEventListener("click", async () => {
  if (currentMediaPreview && currentMediaPreview.batch_id) {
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
  btn.textContent = "Dosyalar kaydediliyor...";

  const assignments = [];
  Object.entries(mediaSelections).forEach(([file_id, setObj]) => {
    if (setObj && setObj.size > 0) {
      assignments.push({
        file_id,
        word_ids: Array.from(setObj),
      });
    }
  });

  try {
    const res = await fetch("/api/media/apply", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        batch_id: currentMediaPreview.batch_id,
        assignments,
      }),
    });
    const data = await res.json();
    if (!res.ok) {
      showToast(data.detail || "Medya kaydedilemedi.", true);
      updateMediaSaveButton();
      return;
    }

    currentMediaPreview = null;
    mediaSelections = {};
    document.getElementById("mediaPreviewContainer").classList.add("hidden");

    const backupNote = data.backup_file ? ` · CSV Yedeği: ${data.backup_file}` : "";
    showToast(
      `Tamamlandı: ${data.saved_audio_files} ses ve ${data.saved_image_files} görsel kaydedildi (${data.updated_words_count} kelime güncellendi)${backupNote}.`
    );
    await loadMediaOverview();
    await loadWordsList();
    await loadValidationSummary();
  } catch (err) {
    showToast("Medya kaydı sırasında bağlantı hatası: " + err.message, true);
    updateMediaSaveButton();
  }
});

// ============================================================================
// AŞAMA 4: R2 YAYINLAMA, ÖZET, ONAY VE ÖNCEKİ SÜRÜME DÖNME
// ============================================================================

let currentPublishPlan = null;
let pendingConfirmAction = null; // { type: "publish" } veya { type: "rollback", targetVersion: 1 }

async function loadPublishPlan() {
  try {
    const res = await fetch("/api/publish/plan");
    const data = await res.json();
    if (!res.ok) {
      showToast(data.detail || "Yayın özeti alınamadı.", true);
      return;
    }
    currentPublishPlan = data;

    // Üst çubuktaki sürüm rozetini de tazele
    const vBadge = document.getElementById("versionBadge");
    vBadge.textContent =
      data.current_version > 0
        ? `Yayın Sürümü: v${data.current_version} (${data.counts.already_locked_ids_count} kilitli ID)`
        : "Yayın Sürümü: Henüz yayınlanmadı";

    // R2 .env durumu
    const r2 = data.r2_status;
    const r2TextEl = document.getElementById("r2ConfigSummaryText");
    const r2WarnBanner = document.getElementById("r2MissingEnvBanner");
    if (r2.configured) {
      const prefixNote = r2.key_prefix ? ` · Klasör öneki: ${r2.key_prefix}` : "";
      r2TextEl.innerHTML = `<span class="badge badge-ok">Hazır</span> Bucket: <code>${escapeHtml(r2.bucket_name)}</code>${escapeHtml(prefixNote)} · Anahtarlar <code>.env</code> dosyasından okundu.`;
      r2WarnBanner.classList.add("hidden");
    } else {
      r2TextEl.innerHTML = `<span class="badge badge-warn">Henüz Ayarlanmadı</span> R2 anahtarları eksik olduğu için şu an sadece yerel paket kontrolü yapılabilir.`;
      r2WarnBanner.classList.remove("hidden");
      r2WarnBanner.innerHTML =
        `<strong>Cloudflare R2 bağlantısı için:</strong> Proje klasöründeki <code>.env.example</code> dosyasını kopyalayıp adını <code>.env</code> yapın ve eksik alanları doldurun: ` +
        `<code>${escapeHtml((r2.missing_keys || []).join(", "))}</code>. (<code>.env</code> dosyası Git'e yüklenmez.)`;
    }

    // Yayın özeti kutuları
    const c = data.counts;
    document.getElementById("publishPlanTitle").textContent = `Yeni Sürüm Yayın Özeti (v${data.next_version})`;
    document.getElementById("pStatNextVersion").textContent = `v${data.next_version}`;
    document.getElementById("pStatReadyWords").textContent = c.publish_ready;
    document.getElementById("pStatExcludedAudio").textContent = c.excluded_missing_audio;
    document.getElementById("pStatExcludedPassive").textContent = c.excluded_passive;
    document.getElementById("pStatPackages").textContent = c.package_count;
    document.getElementById("pStatNewlyLocked").textContent = c.newly_locked_ids_count;

    const d = data.diff_summary;
    const diffText = d.is_first_release
      ? `İlk sürüm yayını: ${c.publish_ready} aktif ve sesi tam kelime yayına girecek.`
      : `Önceki sürüme (v${data.current_version}) göre: +${d.added_words} yeni yayına giren, -${d.removed_words} yayından çıkan kelime · ` +
        `${d.unchanged_packages_est} paket değişmedi (tekrar yüklenmeyecek), ${d.to_upload_packages_est} yeni/değişen paket.`;
    document.getElementById("publishDiffText").textContent = diffText;

    // Engelleyici hata varsa göster
    const blockBanner = document.getElementById("publishBlockBanner");
    if (!data.can_publish_data && data.block_reasons.length > 0) {
      blockBanner.classList.remove("hidden");
      blockBanner.innerHTML = data.block_reasons.map((b) => `• ${escapeHtml(b)}`).join("<br/>");
    } else {
      blockBanner.classList.add("hidden");
    }

    // Paket tablosu
    const pkgTbody = document.getElementById("plannedPackagesTableBody");
    pkgTbody.innerHTML = "";
    if (!data.planned_packages || data.planned_packages.length === 0) {
      pkgTbody.innerHTML = `<tr><td colspan="5" class="muted">Üretilecek paket yok.</td></tr>`;
    } else {
      data.planned_packages.forEach((p) => {
        const planBadge = p.unchanged_from_previous
          ? `<span class="badge badge-muted">Değişmedi (R2'de varsa atlanır)</span>`
          : `<span class="badge badge-info">Yeni / Değişti (Yüklenecek)</span>`;
        const tr = document.createElement("tr");
        tr.innerHTML = `
          <td><strong>${escapeHtml(p.id)}</strong></td>
          <td><code>${escapeHtml(p.name)}</code></td>
          <td><code>${escapeHtml(p.fromWordId)}</code> → <code>${escapeHtml(p.toWordId)}</code> (${p.word_count} kelime)</td>
          <td>${formatBytes(p.size)}</td>
          <td>${planBadge}</td>
        `;
        pkgTbody.appendChild(tr);
      });
    }

    // Yayın dışı kalan kelimeler tablosu
    const exclSec = document.getElementById("publishExcludedSection");
    const exclBody = document.getElementById("publishExcludedTableBody");
    exclBody.innerHTML = "";
    const allExcluded = [
      ...(data.excluded_missing_audio || []).map((x) => ({
        ...x,
        reasonHtml: `<span class="badge badge-warn">Eksik Ses</span> ${(x.reasons || []).map(escapeHtml).join(", ")}`,
      })),
      ...(data.excluded_passive || []).map((x) => ({
        ...x,
        reasonHtml: `<span class="badge badge-muted">Pasif</span> Pasife alındığı için yayınlanmaz`,
      })),
    ];
    if (allExcluded.length > 0) {
      exclSec.classList.remove("hidden");
      allExcluded.forEach((item) => {
        const tr = document.createElement("tr");
        tr.innerHTML = `
          <td><code>${escapeHtml(item.id)}</code></td>
          <td><strong>${escapeHtml(item.en)}</strong> <span class="muted">(${escapeHtml(item.pos)})</span></td>
          <td>${escapeHtml(item.tr)}</td>
          <td>${item.reasonHtml}</td>
        `;
        exclBody.appendChild(tr);
      });
    } else {
      exclSec.classList.add("hidden");
    }

    // Yayınla düğmesi: hem veri uygun hem R2 ayarlı olmalı
    const pubBtn = document.getElementById("openPublishConfirmBtn");
    pubBtn.disabled = !(data.can_publish_data && r2.configured);
    pubBtn.textContent = r2.configured
      ? `R2'ye Yayınla (v${data.next_version})...`
      : `R2'ye Yayınla (.env Ayarı Bekleniyor)`;
    document.getElementById("dryRunBuildBtn").disabled = !data.can_publish_data;

    // Sürüm geçmişi tablosu
    const histBody = document.getElementById("releasesHistoryTableBody");
    histBody.innerHTML = "";
    if (!data.releases || data.releases.length === 0) {
      histBody.innerHTML = `<tr><td colspan="6" class="muted">Henüz R2'ye yayınlanmış bir sürüm yok.</td></tr>`;
    } else {
      data.releases.forEach((rel) => {
        const actionCell = rel.is_active
          ? `<span class="badge badge-ok">Canlıdaki Aktif Sürüm</span>`
          : `<button type="button" class="btn btn-secondary btn-sm" data-rollback-ver="${rel.version}" ${r2.configured ? "" : "disabled"}>Bu Sürüme Dön</button>`;
        const tr = document.createElement("tr");
        tr.innerHTML = `
          <td><strong>v${rel.version}</strong></td>
          <td>${escapeHtml(rel.published_at)}</td>
          <td>${rel.word_count} kelime · ${rel.package_count} paket</td>
          <td><code>${escapeHtml(rel.content_db_name)}</code></td>
          <td>${escapeHtml(rel.note)}</td>
          <td>${actionCell}</td>
        `;
        histBody.appendChild(tr);
      });
    }
  } catch (err) {
    showToast("Yayın planı yüklenemedi: " + err.message, true);
  }
}

document.getElementById("refreshPublishPlanBtn").addEventListener("click", () => {
  hideToast();
  loadPublishPlan();
});

document.getElementById("testR2Btn").addEventListener("click", async () => {
  hideToast();
  const btn = document.getElementById("testR2Btn");
  btn.disabled = true;
  try {
    const res = await fetch("/api/publish/test-r2", { method: "POST" });
    const data = await res.json();
    if (!res.ok) {
      showToast(data.detail || "R2 bağlantı testi başarısız.", true);
      return;
    }
    showToast(data.message || "R2 bağlantısı başarılı!");
  } catch (err) {
    showToast("R2 testi sırasında hata: " + err.message, true);
  } finally {
    btn.disabled = false;
  }
});

document.getElementById("dryRunBuildBtn").addEventListener("click", async () => {
  hideToast();
  const btn = document.getElementById("dryRunBuildBtn");
  btn.disabled = true;
  btn.textContent = "Paketler üretilip kontrol ediliyor...";
  try {
    const res = await fetch("/api/publish/dry-run", { method: "POST" });
    const data = await res.json();
    if (!res.ok) {
      showToast(data.detail || "Yerel paket kontrolü başarısız.", true);
      return;
    }
    showToast(
      `Yerel kontrol başarılı! ${data.db_name} (${formatBytes(data.db_size_bytes)}, ${data.word_count} kelime) ve ` +
        `${data.package_count} adet .zip paketi (${data.archived_media_files} medya dosyası) hatasız üretilip doğrulandı.`
    );
  } catch (err) {
    showToast("Yerel kontrol hatası: " + err.message, true);
  } finally {
    btn.disabled = false;
    btn.textContent = "Yerel Paket Kontrolü Yap (R2'siz Denetle)";
  }
});

// Yayın ve Geri Dönüş Onay Penceresi
function openPublishConfirmModal(action) {
  pendingConfirmAction = action;
  const backdrop = document.getElementById("publishConfirmBackdrop");
  const titleEl = document.getElementById("publishConfirmTitle");
  const bodyEl = document.getElementById("publishConfirmBody");
  const execBtn = document.getElementById("executeConfirmedPublishBtn");

  if (action.type === "publish" && currentPublishPlan) {
    const c = currentPublishPlan.counts;
    const nextV = currentPublishPlan.next_version;
    titleEl.textContent = `Sürüm v${nextV} Yayın Onayı`;
    bodyEl.innerHTML = `
      <p>Cloudflare R2 üzerine <strong>Sürüm v${nextV}</strong> yayınlanacak:</p>
      <ul style="padding-left:20px; margin-top:8px;">
        <li><strong>Yayına girecek kelime:</strong> ${c.publish_ready} adet</li>
        <li><strong>Yayın dışı bırakılacak:</strong> ${c.excluded_missing_audio} eksik sesli, ${c.excluded_passive} pasif kelime</li>
        <li><strong>Medya paketleri:</strong> ${c.package_count} paket (R2'de zaten bulunan değişmemiş paketler tekrar yüklenmeyecek)</li>
        <li><strong>Kalıcı ID kilidi:</strong> İlk kez yayınlanan ${c.newly_locked_ids_count} kelimenin ID'si ve İngilizce karşılığı kalıcı olarak kilitlenecek</li>
        <li><strong>Güvenli sıra:</strong> Önce medya paketleri → sonra <code>content_v${nextV}.db</code> → en son <code>manifest.json</code></li>
      </ul>
      <p class="mt-12 muted">Yayınlamayı onaylıyor musunuz?</p>
    `;
    execBtn.textContent = `Evet, v${nextV} Sürümünü R2'ye Yayınla`;
  } else if (action.type === "rollback" && currentPublishPlan) {
    const targetV = action.targetVersion;
    const nextV = currentPublishPlan.next_version;
    titleEl.textContent = `v${targetV} Sürümüne Geri Dönüş Onayı`;
    bodyEl.innerHTML = `
      <p>Uygulamanın canlı içeriği <strong>v${targetV}</strong> sürümündeki haline geri döndürülecek.</p>
      <ul style="padding-left:20px; margin-top:8px;">
        <li>Telefonların geri dönüşü otomatik indirebilmesi için R2'de yeni sürüm numarası (<strong>v${nextV}</strong>) ile yayınlanacak.</li>
        <li>R2'deki mevcut <code>v${targetV}</code> veritabanı ve medya paketleri doğrulanarak kullanılacak (tekrar yükleme yapılmaz).</li>
        <li>Kullanıcıların öğrenme ilerlemesi (<code>user.db</code>) korunacak.</li>
      </ul>
      <p class="mt-12 muted">v${targetV} sürümüne dönmeyi onaylıyor musunuz?</p>
    `;
    execBtn.textContent = `Evet, v${targetV} İçeriğine Geri Dön`;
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
    const ver = parseInt(rbBtn.dataset.rollbackVer, 10);
    if (ver > 0) {
      openPublishConfirmModal({ type: "rollback", targetVersion: ver });
    }
  }
});

document.getElementById("closePublishConfirmBtn").addEventListener("click", closePublishConfirmModal);
document.getElementById("cancelPublishConfirmBtn").addEventListener("click", closePublishConfirmModal);

document.getElementById("executeConfirmedPublishBtn").addEventListener("click", async () => {
  if (!pendingConfirmAction) return;
  const action = pendingConfirmAction;
  const execBtn = document.getElementById("executeConfirmedPublishBtn");
  execBtn.disabled = true;
  execBtn.textContent = "R2 ile iletişim kuruluyor...";

  try {
    if (action.type === "publish") {
      const note = document.getElementById("publishNoteInput").value.trim();
      const res = await fetch("/api/publish/execute", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ confirmed: true, note }),
      });
      const data = await res.json();
      if (!res.ok) {
        closePublishConfirmModal();
        showToast(data.detail || "Yayınlama başarısız.", true);
        return;
      }
      closePublishConfirmModal();
      document.getElementById("publishNoteInput").value = "";
      showToast(
        `Sürüm v${data.version} başarıyla yayınlandı! (${data.word_count} kelime · ` +
          `${data.uploaded_packages.length} paket yüklendi, ${data.skipped_packages.length} değişmeyen paket atlandı)`
      );
    } else if (action.type === "rollback") {
      const res = await fetch("/api/publish/rollback", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ confirmed: true, target_version: action.targetVersion }),
      });
      const data = await res.json();
      if (!res.ok) {
        closePublishConfirmModal();
        showToast(data.detail || "Geri dönüş başarısız.", true);
        return;
      }
      closePublishConfirmModal();
      showToast(
        `Başarıyla v${data.restored_from_version} sürümüne geri dönüldü! (Yeni canlı sürüm numarası: v${data.new_version}, ${data.word_count} kelime)`
      );
    }

    await loadPublishPlan();
    await loadWordsList();
    await loadValidationSummary();
  } catch (err) {
    closePublishConfirmModal();
    showToast("Yayın işlemi sırasında bağlantı hatası: " + err.message, true);
  } finally {
    execBtn.disabled = false;
  }
});

// İlk açılışta hem sürüm rozetini hem Kelimeler listesini yükle
loadValidationSummary();
loadWordsList();
