from __future__ import annotations

from pathlib import Path
from typing import Any

from .config import BACKUPS_DIR, CSV_HEADERS, GORSEL_DIR, SES_DIR, VALID_CEFR_LEVELS, WORDS_CSV_PATH
from .csv_engine import next_word_id, read_words_csv, write_words_csv
from .validator import (
    evaluate_dataset,
    norm_en,
    normalize_aktif,
    tr_lower,
    validate_single_row_fields,
)


def _cefr_sort_key(level: str) -> tuple[int, str]:
    upper = level.strip().upper()
    if upper in VALID_CEFR_LEVELS:
        return (VALID_CEFR_LEVELS.index(upper), level)
    return (99, tr_lower(level))


def list_words(
    q: str = "",
    seviye: str = "",
    kategori: str = "",
    durum: str = "",
    page: int = 1,
    page_size: int = 50,
    csv_path: Path = WORDS_CSV_PATH,
    ses_dir: Path = SES_DIR,
    gorsel_dir: Path = GORSEL_DIR,
    published_words: dict[str, dict[str, Any]] | None = None,
) -> dict[str, Any]:
    """
    Kelimeleri arama, seviye, kategori ve medya/yayın durumu filtreleriyle listeler.
    """
    published_words = published_words or {}
    rows = read_words_csv(csv_path)
    report = evaluate_dataset(
        rows,
        ses_dir=ses_dir,
        gorsel_dir=gorsel_dir,
        published_words=published_words,
    )

    levels_set: set[str] = set()
    categories_set: set[str] = set()
    pos_set: set[str] = set()
    for r in rows:
        if r.get("seviye", "").strip():
            levels_set.add(r["seviye"].strip())
        if r.get("kategori", "").strip():
            categories_set.add(r["kategori"].strip())
        if r.get("pos", "").strip():
            pos_set.add(r["pos"].strip())

    q_norm = tr_lower(q)
    seviye_norm = seviye.strip().upper()
    kategori_norm = tr_lower(kategori)
    durum_norm = durum.strip().lower()

    filtered: list[dict[str, Any]] = []
    for item in report["items"]:
        r = item["row"]

        if seviye_norm and r.get("seviye", "").strip().upper() != seviye_norm:
            continue

        if kategori_norm and tr_lower(r.get("kategori", "")) != kategori_norm:
            continue

        if durum_norm == "eksik_ses" and item["media"]["audio_complete"]:
            continue
        elif durum_norm == "eksik_gorsel" and not item["media"]["visual_missing"]:
            continue
        elif durum_norm == "eksik_medya" and (
            item["media"]["audio_complete"] and not item["media"]["visual_missing"]
        ):
            continue
        elif durum_norm == "yayina_hazir" and not item["publish_ready"]:
            continue
        elif durum_norm == "aktif" and not item["is_active"]:
            continue
        elif durum_norm == "pasif" and item["is_active"]:
            continue
        elif durum_norm == "sorunlu" and not (item["errors"] or item["warnings"]):
            continue

        if q_norm:
            searchable = " ".join(
                [
                    r.get("id", ""),
                    r.get("en", ""),
                    r.get("tr", ""),
                    r.get("pos", ""),
                    r.get("kategori", ""),
                    r.get("ornek_en", ""),
                    r.get("ornek_tr", ""),
                ]
            )
            if q_norm not in tr_lower(searchable):
                continue

        filtered.append(item)

    page_size = max(1, min(page_size, 200))
    total_filtered = len(filtered)
    total_pages = max(1, (total_filtered + page_size - 1) // page_size)
    page = max(1, min(page, total_pages))

    start = (page - 1) * page_size
    end = start + page_size
    page_items = filtered[start:end]

    return {
        "counts": report["counts"],
        "total_filtered": total_filtered,
        "page": page,
        "page_size": page_size,
        "total_pages": total_pages,
        "available_levels": sorted(levels_set, key=_cefr_sort_key),
        "available_categories": sorted(categories_set, key=tr_lower),
        "available_pos": sorted(pos_set, key=tr_lower),
        "items": page_items,
    }


def _sanitize_word_payload(payload: dict[str, Any], word_id: str) -> dict[str, str]:
    clean: dict[str, str] = {}
    for col in CSV_HEADERS:
        if col == "id":
            clean["id"] = word_id
        else:
            val = payload.get(col, "")
            clean[col] = "" if val is None else str(val).strip()
    aktif_norm, err = normalize_aktif(clean.get("aktif", "1"), default="1")
    if err:
        raise ValueError(err)
    clean["aktif"] = aktif_norm
    return clean


def update_single_word(
    word_id: str,
    payload: dict[str, Any],
    csv_path: Path = WORDS_CSV_PATH,
    backups_dir: Path = BACKUPS_DIR,
    ses_dir: Path = SES_DIR,
    gorsel_dir: Path = GORSEL_DIR,
    published_words: dict[str, dict[str, Any]] | None = None,
) -> dict[str, Any]:
    """
    Tek bir kelimeyi doğrular, words.csv yedeği alır ve günceller.
    - ID asla değiştirilmez.
    - Yayınlanmış ID'nin İngilizce kelimesi (en) değiştirilemez.
    - Başka bir ID ile aynı (en + pos) çakışmasına izin verilmez.
    """
    published_words = published_words or {}
    word_id = word_id.strip()
    rows = read_words_csv(csv_path)

    target_idx = -1
    for idx, r in enumerate(rows):
        if r.get("id") == word_id:
            target_idx = idx
            break

    if target_idx == -1:
        raise LookupError(f"'{word_id}' kimlikli kelime bulunamadı.")

    # İstek içinde farklı bir id gönderilmiş olsa bile reddet
    requested_id = str(payload.get("id", word_id) or word_id).strip()
    if requested_id != word_id:
        raise ValueError("Kelime kimliği (id) değiştirilemez.")

    updated_row = _sanitize_word_payload(payload, word_id=word_id)

    field_errors = validate_single_row_fields(updated_row, published_words=published_words)
    if field_errors:
        raise ValueError(" ".join(field_errors))

    en_key = norm_en(updated_row["en"])
    pos_key = tr_lower(updated_row["pos"])

    for idx, r in enumerate(rows):
        if idx == target_idx:
            continue
        if norm_en(r.get("en", "")) == en_key and tr_lower(r.get("pos", "")) == pos_key:
            raise ValueError(
                f"Tekrar kelime: '{updated_row['en']} ({updated_row['pos']})' "
                f"zaten '{r['id']}' kimliğiyle kayıtlı."
            )

    rows[target_idx] = updated_row
    backup_path = write_words_csv(rows, csv_path=csv_path, backups_dir=backups_dir)

    report = evaluate_dataset(
        rows,
        ses_dir=ses_dir,
        gorsel_dir=gorsel_dir,
        published_words=published_words,
    )
    updated_item = report["items"][target_idx]

    return {
        "item": updated_item,
        "backup_file": backup_path.name if backup_path else None,
        "counts": report["counts"],
    }


def create_single_word(
    payload: dict[str, Any],
    csv_path: Path = WORDS_CSV_PATH,
    backups_dir: Path = BACKUPS_DIR,
    ses_dir: Path = SES_DIR,
    gorsel_dir: Path = GORSEL_DIR,
    published_words: dict[str, dict[str, Any]] | None = None,
) -> dict[str, Any]:
    """
    Yeni bir tekil kelime ekler (otomatik sıradaki boş ID atanır, yedek alınır).
    """
    published_words = published_words or {}
    rows = read_words_csv(csv_path)

    existing_ids = {r["id"] for r in rows if r.get("id")} | set(published_words.keys())
    new_id = next_word_id(existing_ids)

    new_row = _sanitize_word_payload(payload, word_id=new_id)
    # Yeni eklenen kelimede ses dosya adları boş bırakılmışsa standart öneriyi otomatik doldurma değil,
    # kullanıcının girdiği değeri koru (boşsa eksik ses olarak listede görünür, yayına girmez).

    field_errors = validate_single_row_fields(new_row, published_words=published_words)
    if field_errors:
        raise ValueError(" ".join(field_errors))

    en_key = norm_en(new_row["en"])
    pos_key = tr_lower(new_row["pos"])
    for r in rows:
        if norm_en(r.get("en", "")) == en_key and tr_lower(r.get("pos", "")) == pos_key:
            raise ValueError(
                f"Tekrar kelime: '{new_row['en']} ({new_row['pos']})' "
                f"zaten '{r['id']}' kimliğiyle kayıtlı."
            )

    rows.append(new_row)
    backup_path = write_words_csv(rows, csv_path=csv_path, backups_dir=backups_dir)

    report = evaluate_dataset(
        rows,
        ses_dir=ses_dir,
        gorsel_dir=gorsel_dir,
        published_words=published_words,
    )
    created_item = report["items"][-1]

    return {
        "item": created_item,
        "backup_file": backup_path.name if backup_path else None,
        "counts": report["counts"],
    }


def set_word_active_state(
    word_id: str,
    is_active: bool,
    csv_path: Path = WORDS_CSV_PATH,
    backups_dir: Path = BACKUPS_DIR,
    ses_dir: Path = SES_DIR,
    gorsel_dir: Path = GORSEL_DIR,
    published_words: dict[str, dict[str, Any]] | None = None,
) -> dict[str, Any]:
    """
    Silme yoktur; kelimeyi pasife alır (aktif='0') veya tekrar aktifleştirir (aktif='1').
    """
    published_words = published_words or {}
    word_id = word_id.strip()
    rows = read_words_csv(csv_path)

    target_idx = -1
    for idx, r in enumerate(rows):
        if r.get("id") == word_id:
            target_idx = idx
            break

    if target_idx == -1:
        raise LookupError(f"'{word_id}' kimlikli kelime bulunamadı.")

    rows[target_idx] = {**rows[target_idx], "aktif": "1" if is_active else "0"}
    backup_path = write_words_csv(rows, csv_path=csv_path, backups_dir=backups_dir)

    report = evaluate_dataset(
        rows,
        ses_dir=ses_dir,
        gorsel_dir=gorsel_dir,
        published_words=published_words,
    )
    return {
        "item": report["items"][target_idx],
        "backup_file": backup_path.name if backup_path else None,
        "counts": report["counts"],
    }
