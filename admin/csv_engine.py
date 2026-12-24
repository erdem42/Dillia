from __future__ import annotations

import csv
import hashlib
import io
import re
import shutil
import uuid
from datetime import datetime
from pathlib import Path
from typing import Any

from .config import BACKUPS_DIR, CSV_HEADERS, GORSEL_DIR, SES_DIR, WORDS_CSV_PATH
from .validator import (
    evaluate_dataset,
    inspect_row_media,
    norm_en,
    normalize_aktif,
    tr_lower,
    validate_single_row_fields,
)

_ID_NUM_RE = re.compile(r"^w(\d+)$", re.IGNORECASE)

# Kısa süreli CSV yükleme önizleme önbelleği (yalnızca localhost tek kullanıcı için)
_PREVIEW_STORE: dict[str, dict[str, Any]] = {}


def decode_csv_bytes(raw_bytes: bytes) -> tuple[str, list[str]]:
    """
    Yüklenen CSV byte dizisini Türkçe karakterleri bozmadan okur.
    1) Önce UTF-8 (BOM varsa temizleyerek: utf-8-sig) dener.
    2) Windows Türkçe Excel ANSI (cp1254) ile kaydedilmişse otomatik algılar ve UTF-8'e çevirir.
    """
    notes: list[str] = []
    try:
        text = raw_bytes.decode("utf-8-sig")
        return text, notes
    except UnicodeDecodeError:
        try:
            text = raw_bytes.decode("cp1254")
            notes.append(
                "Dosya Windows Türkçe (ANSI/CP1254) kodlamasıyla kaydedilmiş; "
                "Türkçe karakterler bozulmadan UTF-8'e dönüştürüldü."
            )
            return text, notes
        except UnicodeDecodeError as exc:
            raise ValueError(
                "CSV dosyasının karakter kodlaması okunamadı. Lütfen UTF-8 CSV olarak kaydedin."
            ) from exc


def detect_delimiter(csv_text: str) -> tuple[str, str | None]:
    """
    Türkçe Windows Excel bazen virgül (,) yerine noktalı virgül (;) ile CSV kaydeder.
    İlk dolu başlık satırından ayırıcıyı güvenle tespit eder.
    """
    for line in csv_text.splitlines():
        stripped = line.strip()
        if not stripped:
            continue
        comma_count = stripped.count(",")
        semi_count = stripped.count(";")
        if semi_count > comma_count and semi_count >= 3:
            return ";", "Noktalı virgül (;) ayırıcılı Excel CSV algılandı ve otomatik okundu."
        return ",", None
    return ",", None


def _clean_row_dict(raw: dict[str, Any]) -> dict[str, str]:
    out: dict[str, str] = {}
    for h in CSV_HEADERS:
        val = raw.get(h, "")
        out[h] = "" if val is None else str(val).strip()
    aktif_norm, _ = normalize_aktif(out.get("aktif"), default="1")
    out["aktif"] = aktif_norm if out.get("aktif", "") == "" else out["aktif"]
    return out


def read_words_csv(csv_path: Path = WORDS_CSV_PATH) -> list[dict[str, str]]:
    """Mevcut words.csv dosyasını okur ve 15 standart sütunlu sözlük listesi döndürür."""
    if not csv_path.exists():
        return []
    raw_bytes = csv_path.read_bytes()
    text, _ = decode_csv_bytes(raw_bytes)
    if not text.strip():
        return []

    delimiter, _ = detect_delimiter(text)
    reader = csv.reader(io.StringIO(text), delimiter=delimiter)
    all_rows = [row for row in reader if any(cell.strip() for cell in row)]
    if not all_rows:
        return []

    headers = [h.strip().lower() for h in all_rows[0]]
    rows: list[dict[str, str]] = []
    for raw_cols in all_rows[1:]:
        item: dict[str, str] = {h: "" for h in CSV_HEADERS}
        for idx, col_name in enumerate(headers):
            if col_name in item and idx < len(raw_cols):
                item[col_name] = raw_cols[idx].strip()
        if not item["aktif"]:
            item["aktif"] = "1"
        rows.append(item)
    return rows


def backup_words_csv(
    csv_path: Path = WORDS_CSV_PATH,
    backups_dir: Path = BACKUPS_DIR,
) -> Path | None:
    """
    Her kayıttan önce mevcut words.csv dosyasını zaman damgalı olarak yedekler.
    """
    if not csv_path.exists():
        return None
    backups_dir.mkdir(parents=True, exist_ok=True)
    stamp = datetime.now().strftime("%Y%m%d_%H%M%S_%f")[:-3]
    backup_path = backups_dir / f"words_{stamp}.csv"
    shutil.copy2(csv_path, backup_path)
    return backup_path


def write_words_csv(
    rows: list[dict[str, str]],
    csv_path: Path = WORDS_CSV_PATH,
    backups_dir: Path = BACKUPS_DIR,
) -> Path | None:
    """
    1) Mevcut words.csv dosyasını yedekler.
    2) Geçici dosyaya saf UTF-8 (LF satır sonu) ile yazar ve atomik olarak words.csv üzerine taşır.
    """
    backup_path = backup_words_csv(csv_path=csv_path, backups_dir=backups_dir)
    csv_path.parent.mkdir(parents=True, exist_ok=True)

    buf = io.StringIO()
    writer = csv.writer(buf, delimiter=",", lineterminator="\n", quoting=csv.QUOTE_MINIMAL)
    writer.writerow(CSV_HEADERS)
    for r in rows:
        aktif_val, _ = normalize_aktif(r.get("aktif", "1"), default="1")
        out_cols = [
            aktif_val if h == "aktif" else str(r.get(h, "") or "").strip()
            for h in CSV_HEADERS
        ]
        writer.writerow(out_cols)

    tmp_path = csv_path.with_suffix(".csv.tmp")
    tmp_path.write_text(buf.getvalue(), encoding="utf-8", newline="")
    tmp_path.replace(csv_path)
    return backup_path


def compute_file_sha256(path: Path) -> str:
    if not path.exists():
        return "empty"
    return hashlib.sha256(path.read_bytes()).hexdigest()


def next_word_id(existing_ids: set[str]) -> str:
    """Mevcut w0001..wNNNN kimliklerine bakarak sıradaki boş kimliği üretir."""
    max_num = 0
    pad_len = 4
    for wid in existing_ids:
        m = _ID_NUM_RE.match(wid.strip())
        if m:
            digits = m.group(1)
            num = int(digits)
            if num > max_num:
                max_num = num
            if len(digits) > pad_len:
                pad_len = len(digits)
    candidate_num = max_num + 1
    while True:
        width = max(pad_len, len(str(candidate_num)))
        candidate = f"w{str(candidate_num).zfill(width)}"
        if candidate not in existing_ids:
            return candidate
        candidate_num += 1


def preview_csv_upload(
    raw_bytes: bytes,
    filename: str = "words.csv",
    csv_path: Path = WORDS_CSV_PATH,
    ses_dir: Path = SES_DIR,
    gorsel_dir: Path = GORSEL_DIR,
    published_words: dict[str, dict[str, Any]] | None = None,
) -> dict[str, Any]:
    """
    Yüklenen CSV'yi kaydetmeden önce analiz eder ve şu kategorilere ayırır:
    - yeni: Eklenecek geçerli yeni kelimeler
    - degisecek: Mevcut id ile eşleşip en az 1 alanı güncellenecek geçerli kelimeler
    - degismeyen: Mevcut words.csv ile birebir aynı olan satırlar
    - tekrar: Aynı (en + pos) zaten kayıtlı olan veya CSV içinde yinelenen satırlar
    - hatali: Zorunlu alanı eksik, örnek cümlesi hatalı veya kilitli ID ihlali olan satırlar
    """
    published_words = published_words or {}
    notes: list[str] = []

    text, encoding_notes = decode_csv_bytes(raw_bytes)
    notes.extend(encoding_notes)

    if not text.strip():
        raise ValueError("Yüklenen CSV dosyası tamamen boş.")

    delimiter, delim_note = detect_delimiter(text)
    if delim_note:
        notes.append(delim_note)

    try:
        reader = csv.reader(io.StringIO(text), delimiter=delimiter)
        parsed_rows = list(reader)
    except csv.Error as exc:
        raise ValueError(f"CSV biçimi bozuk (kapanmamış tırnak veya satır hatası): {exc}") from exc

    # Başlık satırını bul
    non_empty = [(idx + 1, r) for idx, r in enumerate(parsed_rows) if any(c.strip() for c in r)]
    if not non_empty:
        raise ValueError("Yüklenen CSV dosyasında veri bulunamadı.")

    _, raw_header = non_empty[0]
    headers = [h.strip().lower() for h in raw_header]

    if "okunus" in headers or "okunuş" in headers:
        notes.append(
            "CSV içindeki 'okunus' sütunu uygulamada kullanılmadığı için otomatik olarak yok sayıldı."
        )

    required_upload_cols = {"en", "tr", "pos", "kategori", "seviye"}
    missing_cols = [c for c in required_upload_cols if c not in headers]
    if missing_cols:
        raise ValueError(
            f"CSV başlığında zorunlu sütunlar eksik: {', '.join(missing_cols)}. "
            f"Bulunan başlıklar: {', '.join(raw_header)}"
        )

    unknown_cols = [
        h for h in headers if h and h not in CSV_HEADERS and h not in {"okunus", "okunuş"}
    ]
    if unknown_cols:
        notes.append(f"Tanınmayan ek sütunlar yok sayıldı: {', '.join(unknown_cols)}")

    has_aktif_in_upload = "aktif" in headers
    has_ornek_form_in_upload = "ornek_form" in headers

    existing_rows = read_words_csv(csv_path)
    existing_by_id: dict[str, dict[str, str]] = {r["id"]: r for r in existing_rows if r.get("id")}
    # (norm_en, tr_lower(pos)) -> mevcut id
    existing_en_pos: dict[tuple[str, str], str] = {
        (norm_en(r["en"]), tr_lower(r["pos"])): r["id"]
        for r in existing_rows
        if r.get("en") and r.get("pos")
    }
    # norm_en -> [(id, pos)]
    existing_en_only: dict[str, list[tuple[str, str]]] = {}
    for r in existing_rows:
        if r.get("en"):
            existing_en_only.setdefault(norm_en(r["en"]), []).append((r["id"], r["pos"]))

    reserved_ids: set[str] = set(existing_by_id.keys()) | set(published_words.keys())
    seen_upload_ids: dict[str, int] = {}
    seen_upload_en_pos: dict[tuple[str, str], tuple[int, str]] = {}

    yeni_list: list[dict[str, Any]] = []
    degisecek_list: list[dict[str, Any]] = []
    degismeyen_count = 0
    tekrar_list: list[dict[str, Any]] = []
    hatali_list: list[dict[str, Any]] = []

    for file_line_no, raw_cols in non_empty[1:]:
        if len(raw_cols) > len(headers) and any(c.strip() for c in raw_cols[len(headers) :]):
            hatali_list.append(
                {
                    "line_no": file_line_no,
                    "id": raw_cols[0].strip() if raw_cols else "",
                    "en": raw_cols[1].strip() if len(raw_cols) > 1 else "",
                    "tr": raw_cols[2].strip() if len(raw_cols) > 2 else "",
                    "errors": [
                        f"Satırda başlıktan fazla sütun var ({len(headers)} beklenirken {len(raw_cols)} bulundu). "
                        f"Metin içinde virgül varsa hücreyi çift tırnak içine alın."
                    ],
                }
            )
            continue

        mapped: dict[str, str] = {h: "" for h in CSV_HEADERS}
        for c_idx, col_name in enumerate(headers):
            if col_name in mapped and c_idx < len(raw_cols):
                mapped[col_name] = raw_cols[c_idx].strip()

        raw_id = mapped["id"].strip()
        is_existing_id = bool(raw_id and raw_id in existing_by_id)

        # Mevcut bir kelime güncellenirken yüklenen CSV'de aktif veya ornek_form sütunu yoksa mevcut değeri koru
        if is_existing_id:
            prev = existing_by_id[raw_id]
            if not has_aktif_in_upload or mapped["aktif"] == "":
                mapped["aktif"] = prev.get("aktif", "1")
            if not has_ornek_form_in_upload and "ornek_form" not in headers:
                mapped["ornek_form"] = prev.get("ornek_form", "")
        else:
            if not mapped["aktif"]:
                mapped["aktif"] = "1"

        # Aynı CSV içinde yinelenen ID kontrolü
        if raw_id:
            if raw_id in seen_upload_ids:
                hatali_list.append(
                    {
                        "line_no": file_line_no,
                        "id": raw_id,
                        "en": mapped["en"],
                        "tr": mapped["tr"],
                        "errors": [
                            f"Bu CSV içinde '{raw_id}' kimliği birden fazla kez kullanılmış "
                            f"(ilk geçtiği satır: {seen_upload_ids[raw_id]})."
                        ],
                    }
                )
                continue
            seen_upload_ids[raw_id] = file_line_no

        en_key = norm_en(mapped["en"])
        pos_key = tr_lower(mapped["pos"])

        # Tekrar kontrolü (aynı en + pos)
        if en_key and pos_key:
            # 1) Yüklenen CSV'nin kendi içinde tekrar var mı?
            if (en_key, pos_key) in seen_upload_en_pos:
                prev_line, prev_id = seen_upload_en_pos[(en_key, pos_key)]
                tekrar_list.append(
                    {
                        "line_no": file_line_no,
                        "id": raw_id or "(yeni)",
                        "en": mapped["en"],
                        "tr": mapped["tr"],
                        "pos": mapped["pos"],
                        "reason": (
                            f"Yüklenen CSV içinde tekrar ediyor "
                            f"(Satır {prev_line}, ID: {prev_id})."
                        ),
                    }
                )
                continue

            # 2) Mevcut words.csv'de başka bir ID ile aynı en + pos kayıtlı mı?
            existing_match_id = existing_en_pos.get((en_key, pos_key))
            if existing_match_id and existing_match_id != raw_id:
                tekrar_list.append(
                    {
                        "line_no": file_line_no,
                        "id": raw_id or "(yeni)",
                        "en": mapped["en"],
                        "tr": mapped["tr"],
                        "pos": mapped["pos"],
                        "reason": (
                            f"'{mapped['en']} ({mapped['pos']})' mevcut listede zaten "
                            f"'{existing_match_id}' kimliğiyle kayıtlı."
                        ),
                    }
                )
                continue

        # Yeni satırda ID boş bırakılmışsa otomatik ID ata
        assigned_auto_id = False
        if not raw_id:
            raw_id = next_word_id(reserved_ids)
            mapped["id"] = raw_id
            assigned_auto_id = True

        # Alan doğrulaması
        row_errors = validate_single_row_fields(mapped, published_words=published_words)
        if row_errors:
            hatali_list.append(
                {
                    "line_no": file_line_no,
                    "id": raw_id,
                    "en": mapped["en"],
                    "tr": mapped["tr"],
                    "errors": row_errors,
                }
            )
            continue

        # Aktif değerini kesinleştir ('1' veya '0')
        aktif_norm, _ = normalize_aktif(mapped["aktif"], default="1")
        mapped["aktif"] = aktif_norm

        reserved_ids.add(raw_id)
        if en_key and pos_key:
            seen_upload_en_pos[(en_key, pos_key)] = (file_line_no, raw_id)

        # Uyarıları hesapla (aynı en, farklı pos + medya durumu)
        warnings: list[str] = []
        if en_key:
            diff_pos: list[str] = []
            seen_diff_ids: set[str] = set()
            for o_id, o_pos in existing_en_only.get(en_key, []):
                if o_id != raw_id and tr_lower(o_pos) != pos_key and o_id not in seen_diff_ids:
                    seen_diff_ids.add(o_id)
                    diff_pos.append(f"{o_id} ({o_pos})")
            for (u_en, u_pos), (_, u_id) in seen_upload_en_pos.items():
                if u_en == en_key and u_id != raw_id and u_pos != pos_key and u_id not in seen_diff_ids:
                    seen_diff_ids.add(u_id)
                    diff_pos.append(f"{u_id} ({u_pos})")
            if diff_pos:
                warnings.append(
                    f"Aynı İngilizce kelime farklı türde de var: {', '.join(diff_pos)}."
                )

        media = inspect_row_media(mapped, ses_dir=ses_dir, gorsel_dir=gorsel_dir)
        if not media["audio_complete"]:
            warnings.append("Ses eksik (kaydedilir, ses yüklenene kadar yayınlanmaz).")
        if media["visual_warning"]:
            warnings.append(media["visual_warning"])

        if is_existing_id:
            old_row = existing_by_id[raw_id]
            changes: list[dict[str, str]] = []
            for h in CSV_HEADERS:
                old_val = str(old_row.get(h, "") or "").strip()
                new_val = str(mapped.get(h, "") or "").strip()
                if old_val != new_val:
                    changes.append({"field": h, "old": old_val, "new": new_val})
            if not changes:
                degismeyen_count += 1
            else:
                degisecek_list.append(
                    {
                        "line_no": file_line_no,
                        "id": raw_id,
                        "en": mapped["en"],
                        "tr": mapped["tr"],
                        "pos": mapped["pos"],
                        "changes": changes,
                        "warnings": warnings,
                        "row": mapped,
                    }
                )
                # Aynı CSV'nin alt satırlarında eski en+pos boşa çıktıysa veya yeni eklendiyse güncelle
                old_key = (norm_en(old_row["en"]), tr_lower(old_row["pos"]))
                if old_key in existing_en_pos and existing_en_pos[old_key] == raw_id:
                    del existing_en_pos[old_key]
                existing_en_pos[(en_key, pos_key)] = raw_id
        else:
            yeni_list.append(
                {
                    "line_no": file_line_no,
                    "id": raw_id,
                    "auto_id": assigned_auto_id,
                    "en": mapped["en"],
                    "tr": mapped["tr"],
                    "pos": mapped["pos"],
                    "seviye": mapped["seviye"],
                    "kategori": mapped["kategori"],
                    "warnings": warnings,
                    "row": mapped,
                }
            )
            existing_en_only.setdefault(en_key, []).append((raw_id, mapped["pos"]))

    # Silme yok kuralı: mevcut words.csv'de olup bu CSV'de yer almayanlar korunur
    uploaded_existing_ids = {
        r["id"] for r in degisecek_list
    } | {
        wid for wid in seen_upload_ids if wid in existing_by_id
    }
    preserved_unmentioned_count = len(existing_by_id) - len(uploaded_existing_ids)

    preview_token = uuid.uuid4().hex
    base_sha = compute_file_sha256(csv_path)

    # Önbelleği temiz tut (en son 15 önizleme)
    if len(_PREVIEW_STORE) >= 15:
        oldest_key = next(iter(_PREVIEW_STORE))
        _PREVIEW_STORE.pop(oldest_key, None)

    _PREVIEW_STORE[preview_token] = {
        "base_sha": base_sha,
        "csv_path": str(csv_path),
        "yeni_rows": [item["row"] for item in yeni_list],
        "degisecek_map": {item["id"]: item["row"] for item in degisecek_list},
        "tekrar_count": len(tekrar_list),
        "hatali_count": len(hatali_list),
    }

    return {
        "preview_token": preview_token,
        "filename": filename,
        "notes": notes,
        "summary": {
            "yeni": len(yeni_list),
            "degisecek": len(degisecek_list),
            "degismeyen": degismeyen_count,
            "tekrar": len(tekrar_list),
            "hatali": len(hatali_list),
            "korunan_mevcut": max(0, preserved_unmentioned_count),
            "kaydedilecek_toplam": len(yeni_list) + len(degisecek_list),
        },
        "yeni": yeni_list,
        "degisecek": degisecek_list,
        "tekrar": tekrar_list,
        "hatali": hatali_list,
    }


def apply_csv_preview(
    preview_token: str,
    allow_skip_invalid: bool = False,
    csv_path: Path = WORDS_CSV_PATH,
    backups_dir: Path = BACKUPS_DIR,
    ses_dir: Path = SES_DIR,
    gorsel_dir: Path = GORSEL_DIR,
    published_words: dict[str, dict[str, Any]] | None = None,
) -> dict[str, Any]:
    """
    Kullanıcı onayladığında önizlemedeki yeni ve değişecek satırları yedek alarak words.csv'ye yazar.
    """
    cached = _PREVIEW_STORE.get(preview_token)
    if not cached:
        raise ValueError("Önizleme süresi dolmuş veya bulunamadı. Lütfen CSV dosyasını tekrar seçin.")

    current_sha = compute_file_sha256(csv_path)
    if current_sha != cached["base_sha"]:
        raise ValueError(
            "Önizleme alındıktan sonra words.csv değişmiş. Karışıklık olmaması için lütfen CSV'yi tekrar yükleyip önizleyin."
        )

    if (cached["hatali_count"] > 0 or cached["tekrar_count"] > 0) and not allow_skip_invalid:
        raise ValueError(
            "Yüklenen dosyada hatalı veya tekrar eden satırlar var. "
            "Devam etmek için 'Hatalı ve tekrar satırları atlayıp geçerli satırları kaydet' onayını işaretleyin veya dosyayı düzeltin."
        )

    yeni_rows: list[dict[str, str]] = cached["yeni_rows"]
    degisecek_map: dict[str, dict[str, str]] = cached["degisecek_map"]

    if not yeni_rows and not degisecek_map:
        raise ValueError("Kaydedilecek yeni veya değişen bir kelime bulunmuyor.")

    existing_rows = read_words_csv(csv_path)
    merged_rows: list[dict[str, str]] = []
    for r in existing_rows:
        wid = r["id"]
        if wid in degisecek_map:
            merged_rows.append(degisecek_map[wid])
        else:
            merged_rows.append(r)

    merged_rows.extend(yeni_rows)

    # Son güvenlik kontrolü: birleşmiş tabloda yapısal hata var mı?
    final_eval = evaluate_dataset(
        merged_rows,
        ses_dir=ses_dir,
        gorsel_dir=gorsel_dir,
        published_words=published_words,
    )
    if final_eval["counts"]["with_errors"] > 0:
        first_err_item = next(i for i in final_eval["items"] if i["errors"])
        raise ValueError(
            f"Birleştirme doğrulama hatası ({first_err_item['row']['id']}): "
            f"{'; '.join(first_err_item['errors'])}"
        )

    backup_path = write_words_csv(merged_rows, csv_path=csv_path, backups_dir=backups_dir)
    _PREVIEW_STORE.pop(preview_token, None)

    return {
        "saved_new": len(yeni_rows),
        "saved_updated": len(degisecek_map),
        "total_words": len(merged_rows),
        "backup_file": backup_path.name if backup_path else None,
        "counts": final_eval["counts"],
    }
