from __future__ import annotations

import json
import re
import shutil
import time
import uuid
from pathlib import Path
from typing import Any

from .config import ADMIN_DATA_DIR, BACKUPS_DIR, GORSEL_DIR, SES_DIR, WORDS_CSV_PATH
from .csv_engine import read_words_csv, write_words_csv
from .validator import evaluate_dataset, is_safe_filename, norm_en, tr_lower

AUDIO_EXTENSIONS: set[str] = {".mp3", ".m4a", ".wav", ".ogg"}
IMAGE_EXTENSIONS: set[str] = {".webp", ".png", ".jpg", ".jpeg"}

MEDIA_STAGING_ROOT = ADMIN_DATA_DIR / "media_staging"

_EXAMPLE_SUFFIX_RE = re.compile(r"^(.*?)(?:_ex|-ex|_ornek|-ornek)$", re.IGNORECASE)


def en_to_slug(text: str) -> str:
    """İngilizce kelimeyi dosya adı karşılaştırması için alt çizgili yalın biçime çevirir."""
    cleaned = norm_en(text).replace("'", "")
    return re.sub(r"[^a-z0-9]+", "_", cleaned).strip("_")


def cleanup_old_staging(staging_root: Path = MEDIA_STAGING_ROOT, max_age_seconds: int = 7200) -> None:
    if not staging_root.exists():
        return
    now = time.time()
    for child in staging_root.iterdir():
        if child.is_dir():
            try:
                if now - child.stat().st_mtime > max_age_seconds:
                    shutil.rmtree(child, ignore_errors=True)
            except OSError:
                pass


def _word_brief(row: dict[str, str], ses_dir: Path, gorsel_dir: Path, target_field: str) -> dict[str, Any]:
    current_val = row.get(target_field, "").strip()
    if target_field == "gorsel":
        tip = row.get("gorsel_tip", "").strip()
        current_desc = f"{tip}: {current_val}" if (tip and current_val) else "görselsiz"
        needs_file = (not tip) or (tip == "dosya" and not (gorsel_dir / current_val).is_file())
    else:
        file_ok = bool(current_val and (ses_dir / current_val).is_file() and (ses_dir / current_val).stat().st_size > 0)
        current_desc = f"{current_val} ({'var' if file_ok else 'dosya yok'})" if current_val else "boş"
        needs_file = not file_ok

    return {
        "id": row["id"],
        "en": row["en"],
        "tr": row["tr"],
        "pos": row["pos"],
        "seviye": row["seviye"],
        "aktif": row.get("aktif", "1") != "0",
        "has_example": bool(row.get("ornek_en", "").strip()),
        "current_value": current_val,
        "current_desc": current_desc,
        "needs_file": needs_file,
    }


def match_single_filename(
    raw_filename: str,
    size_bytes: int,
    rows: list[dict[str, str]],
    ses_dir: Path = SES_DIR,
    gorsel_dir: Path = GORSEL_DIR,
) -> dict[str, Any]:
    """
    Tek bir dosya adını words.csv satırlarıyla eşleştirir:
    - Öncelik 1: Tam kelime ID'si (w0001.mp3, w0001_ex.mp3, w0001.webp)
    - Öncelik 2: İngilizce kelime + sözcük türü (book_fiil.mp3, book_isim_ex.mp3)
    - Öncelik 3: İngilizce kelime (coffee.mp3, coffee_ex.mp3, coffee.webp)
        * Tek kelimeyle eşleşirse -> 'eslesen'
        * Birden fazla farklı türle eşleşirse (book isim ve fiil) -> 'secim_bekleyen'
    - Öncelik 4: words.csv içinde zaten yazılı özel dosya adı
    - Hiçbiri uymazsa -> 'eslesmeyen'
    """
    basename = Path(raw_filename.replace("\\", "/")).name.strip()
    if not is_safe_filename(basename):
        return {
            "filename": basename or raw_filename,
            "size_bytes": size_bytes,
            "status": "eslesmeyen",
            "reason": "Geçersiz dosya adı.",
        }

    if size_bytes <= 0:
        return {
            "filename": basename,
            "size_bytes": size_bytes,
            "status": "eslesmeyen",
            "reason": "Dosya boş (0 byte).",
        }

    ext = Path(basename).suffix.lower()
    if ext in AUDIO_EXTENSIONS:
        kind = "audio"
    elif ext in IMAGE_EXTENSIONS:
        kind = "image"
    else:
        return {
            "filename": basename,
            "size_bytes": size_bytes,
            "status": "eslesmeyen",
            "reason": (
                f"Desteklenmeyen uzantı ('{ext or 'yok'}'). "
                f"Ses için .mp3/.m4a/.wav/.ogg; görsel için .webp/.png/.jpg kullanın."
            ),
        }

    stem = Path(basename).stem.strip()
    if kind == "audio":
        m_ex = _EXAMPLE_SUFFIX_RE.match(stem)
        if m_ex and m_ex.group(1).strip():
            target_field = "ses_ornek"
            target_label = "Örnek Cümle Sesi (ses_ornek)"
            base_stem = m_ex.group(1).strip()
        else:
            target_field = "ses_kelime"
            target_label = "Kelime Sesi (ses_kelime)"
            base_stem = stem
        dest_dir = ses_dir
    else:
        target_field = "gorsel"
        target_label = "Görsel Dosyası (gorsel_tip='dosya')"
        base_stem = stem
        dest_dir = gorsel_dir

    overwrites_file = (dest_dir / basename).is_file()

    by_id: dict[str, dict[str, str]] = {r["id"].lower(): r for r in rows if r.get("id")}
    stem_lower = base_stem.lower()
    stem_slug = en_to_slug(base_stem)

    matched_rows: list[dict[str, str]] = []

    # Öncelik 1: Tam ID eşleşmesi (örn. w0001.mp3, w0001_ex.mp3)
    if stem_lower in by_id:
        matched_rows = [by_id[stem_lower]]

    # Öncelik 2: Kelime + Tür soneki (örn. book_fiil.mp3, book-isim.webp)
    if not matched_rows and ("_" in base_stem or "-" in base_stem):
        parts = re.split(r"[_-]+", base_stem)
        if len(parts) >= 2:
            maybe_pos = tr_lower(parts[-1])
            maybe_en_slug = en_to_slug("_".join(parts[:-1]))
            pos_matches = [
                r
                for r in rows
                if en_to_slug(r.get("en", "")) == maybe_en_slug
                and tr_lower(r.get("pos", "")) == maybe_pos
            ]
            if pos_matches:
                matched_rows = pos_matches

    # Öncelik 3: İngilizce kelime (en) eşleşmesi
    if not matched_rows and stem_slug:
        matched_rows = [r for r in rows if en_to_slug(r.get("en", "")) == stem_slug]

    # Öncelik 4: words.csv içinde zaten yazılı özel dosya adı eşleşmesi
    if not matched_rows:
        b_low = basename.lower()
        if kind == "audio":
            explicit_kelime = [r for r in rows if r.get("ses_kelime", "").strip().lower() == b_low]
            explicit_ornek = [r for r in rows if r.get("ses_ornek", "").strip().lower() == b_low]
            if explicit_kelime and not explicit_ornek:
                target_field = "ses_kelime"
                target_label = "Kelime Sesi (ses_kelime)"
                matched_rows = explicit_kelime
            elif explicit_ornek and not explicit_kelime:
                target_field = "ses_ornek"
                target_label = "Örnek Cümle Sesi (ses_ornek)"
                matched_rows = explicit_ornek
            elif explicit_kelime or explicit_ornek:
                matched_rows = explicit_kelime + [r for r in explicit_ornek if r not in explicit_kelime]
        else:
            explicit_img = [r for r in rows if r.get("gorsel", "").strip().lower() == b_low]
            if explicit_img:
                matched_rows = explicit_img

    if not matched_rows:
        return {
            "filename": basename,
            "size_bytes": size_bytes,
            "kind": kind,
            "target_field": target_field,
            "target_label": target_label,
            "status": "eslesmeyen",
            "reason": f"'{base_stem}' adına karşılık gelen bir kelime words.csv içinde bulunamadı.",
        }

    candidates = [
        _word_brief(r, ses_dir=ses_dir, gorsel_dir=gorsel_dir, target_field=target_field)
        for r in matched_rows
    ]

    warnings: list[str] = []
    if overwrites_file:
        warnings.append("Klasördeki aynı adlı mevcut dosyanın üzerine yazılacak.")

    if len(candidates) == 1:
        cand = candidates[0]
        if target_field == "ses_ornek" and not cand["has_example"]:
            warnings.append("Bu kelimenin örnek cümlesi (ornek_en) şu an boş.")
        if target_field == "gorsel":
            r0 = matched_rows[0]
            old_tip = r0.get("gorsel_tip", "").strip()
            old_val = r0.get("gorsel", "").strip()
            if old_tip and old_tip != "dosya":
                warnings.append(f"Mevcut görsel ({old_tip}: {old_val}) resim dosyasıyla değiştirilecek.")

        return {
            "filename": basename,
            "size_bytes": size_bytes,
            "kind": kind,
            "target_field": target_field,
            "target_label": target_label,
            "status": "eslesen",
            "overwrites_file": overwrites_file,
            "warnings": warnings,
            "word": cand,
            "candidates": candidates,
        }

    # Birden fazla farklı türde aynı İngilizce kelime var (örn. book isim ve book fiil)
    return {
        "filename": basename,
        "size_bytes": size_bytes,
        "kind": kind,
        "target_field": target_field,
        "target_label": target_label,
        "status": "secim_bekleyen",
        "overwrites_file": overwrites_file,
        "warnings": [
            f"'{matched_rows[0]['en']}' kelimesinin {len(candidates)} farklı türü var. "
            f"Hangisine (veya ikisine birden) atanacağını seçin."
        ]
        + warnings,
        "candidates": candidates,
    }


def stage_media_batch(
    files: list[tuple[str, bytes]],
    csv_path: Path = WORDS_CSV_PATH,
    ses_dir: Path = SES_DIR,
    gorsel_dir: Path = GORSEL_DIR,
    staging_root: Path = MEDIA_STAGING_ROOT,
) -> dict[str, Any]:
    """
    Sürükle-bırak ile gelen medya dosyalarını geçici sahneleme klasörüne alır,
    dosya adlarından kelimelerle eşleştirir ve önizleme listesi üretir.
    """
    cleanup_old_staging(staging_root)
    if not files:
        raise ValueError("Hiç dosya seçilmedi.")

    rows = read_words_csv(csv_path)
    batch_id = uuid.uuid4().hex
    batch_dir = staging_root / batch_id
    batch_dir.mkdir(parents=True, exist_ok=True)

    eslesen: list[dict[str, Any]] = []
    secim_bekleyen: list[dict[str, Any]] = []
    eslesmeyen: list[dict[str, Any]] = []
    manifest_files: dict[str, dict[str, Any]] = {}

    seen_basenames: set[str] = set()

    for idx, (orig_name, content) in enumerate(files):
        basename = Path(orig_name.replace("\\", "/")).name.strip()
        file_id = f"f_{idx + 1:04d}"

        if basename.lower() in seen_basenames:
            eslesmeyen.append(
                {
                    "file_id": file_id,
                    "filename": basename,
                    "size_bytes": len(content),
                    "status": "eslesmeyen",
                    "reason": "Aynı yükleme içinde aynı dosya adı iki kez gönderildi.",
                }
            )
            continue

        match_info = match_single_filename(
            raw_filename=orig_name,
            size_bytes=len(content),
            rows=rows,
            ses_dir=ses_dir,
            gorsel_dir=gorsel_dir,
        )
        match_info["file_id"] = file_id

        if match_info["status"] == "eslesmeyen":
            # Eğer uzantı geçerliyse kullanıcı isterse elle kelime seçebilsin diye sahnele
            if match_info.get("kind") in {"audio", "image"} and is_safe_filename(basename) and len(content) > 0:
                seen_basenames.add(basename.lower())
                staged_file = batch_dir / f"{file_id}__{basename}"
                staged_file.write_bytes(content)
                manifest_files[file_id] = {
                    "filename": basename,
                    "staged_name": staged_file.name,
                    "kind": match_info["kind"],
                    "target_field": match_info["target_field"],
                }
                match_info["can_manual_assign"] = True
            else:
                match_info["can_manual_assign"] = False
            eslesmeyen.append(match_info)
            continue

        seen_basenames.add(basename.lower())
        staged_file = batch_dir / f"{file_id}__{basename}"
        staged_file.write_bytes(content)
        manifest_files[file_id] = {
            "filename": basename,
            "staged_name": staged_file.name,
            "kind": match_info["kind"],
            "target_field": match_info["target_field"],
        }

        if match_info["status"] == "eslesen":
            eslesen.append(match_info)
        else:
            secim_bekleyen.append(match_info)

    (batch_dir / "batch_meta.json").write_text(
        json.dumps({"files": manifest_files}, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )

    return {
        "batch_id": batch_id,
        "summary": {
            "toplam": len(files),
            "eslesen": len(eslesen),
            "secim_bekleyen": len(secim_bekleyen),
            "eslesmeyen": len(eslesmeyen),
        },
        "eslesen": eslesen,
        "secim_bekleyen": secim_bekleyen,
        "eslesmeyen": eslesmeyen,
    }


def apply_media_batch(
    batch_id: str,
    assignments: list[dict[str, Any]],
    csv_path: Path = WORDS_CSV_PATH,
    backups_dir: Path = BACKUPS_DIR,
    ses_dir: Path = SES_DIR,
    gorsel_dir: Path = GORSEL_DIR,
    staging_root: Path = MEDIA_STAGING_ROOT,
) -> dict[str, Any]:
    """
    Onaylanan medya eşleşmelerini ses/ ve gorsel/ klasörlerine kopyalar,
    words.csv yedeği alır ve eşleşen kelimelerin medya sütunlarını günceller.
    """
    if not is_safe_filename(batch_id):
        raise ValueError("Geçersiz yükleme oturumu kimliği.")

    batch_dir = staging_root / batch_id
    meta_file = batch_dir / "batch_meta.json"
    if not meta_file.is_file():
        raise ValueError("Medya önizleme oturumu bulunamadı veya süresi doldu. Lütfen dosyaları tekrar bırakın.")

    meta = json.loads(meta_file.read_text(encoding="utf-8"))
    files_meta: dict[str, dict[str, Any]] = meta.get("files", {})

    rows = read_words_csv(csv_path)
    rows_by_id: dict[str, dict[str, str]] = {r["id"]: r for r in rows if r.get("id")}

    # Geçerli atamaları doğrula
    valid_ops: list[tuple[dict[str, Any], list[str], str]] = []
    for item in assignments:
        file_id = str(item.get("file_id", "")).strip()
        word_ids = [str(w).strip() for w in (item.get("word_ids") or []) if str(w).strip()]
        if not word_ids:
            continue
        fmeta = files_meta.get(file_id)
        if not fmeta:
            raise ValueError(f"Sahnelenen dosya bulunamadı: {file_id}")
        unknown_wids = [w for w in word_ids if w not in rows_by_id]
        if unknown_wids:
            raise ValueError(f"Kelime bulunamadı: {', '.join(unknown_wids)}")

        target_field = str(item.get("target_field") or fmeta["target_field"]).strip()
        if fmeta["kind"] == "audio" and target_field not in {"ses_kelime", "ses_ornek"}:
            raise ValueError("Ses dosyası yalnızca ses_kelime veya ses_ornek alanına atanabilir.")
        if fmeta["kind"] == "image":
            target_field = "gorsel"

        valid_ops.append((fmeta, word_ids, target_field))

    if not valid_ops:
        raise ValueError("Kaydedilecek seçili bir medya eşleşmesi yok.")

    ses_dir.mkdir(parents=True, exist_ok=True)
    gorsel_dir.mkdir(parents=True, exist_ok=True)

    saved_audio_files = 0
    saved_image_files = 0
    updated_word_ids: set[str] = set()
    csv_changed = False

    for fmeta, word_ids, target_field in valid_ops:
        src_path = batch_dir / fmeta["staged_name"]
        filename = fmeta["filename"]
        dest_dir = ses_dir if fmeta["kind"] == "audio" else gorsel_dir
        dest_path = dest_dir / filename

        tmp_dest = dest_dir / f".{filename}.{uuid.uuid4().hex[:8]}.tmp"
        shutil.copy2(src_path, tmp_dest)
        tmp_dest.replace(dest_path)

        if fmeta["kind"] == "audio":
            saved_audio_files += 1
        else:
            saved_image_files += 1

        for wid in word_ids:
            row = rows_by_id[wid]
            updated_word_ids.add(wid)
            if target_field == "gorsel":
                if row.get("gorsel_tip") != "dosya" or row.get("gorsel") != filename:
                    row["gorsel_tip"] = "dosya"
                    row["gorsel"] = filename
                    csv_changed = True
            else:
                if row.get(target_field) != filename:
                    row[target_field] = filename
                    csv_changed = True

    backup_file: str | None = None
    if csv_changed:
        backup_path = write_words_csv(rows, csv_path=csv_path, backups_dir=backups_dir)
        backup_file = backup_path.name if backup_path else None

    shutil.rmtree(batch_dir, ignore_errors=True)

    report = evaluate_dataset(rows, ses_dir=ses_dir, gorsel_dir=gorsel_dir)
    return {
        "saved_audio_files": saved_audio_files,
        "saved_image_files": saved_image_files,
        "updated_words_count": len(updated_word_ids),
        "csv_updated": csv_changed,
        "backup_file": backup_file,
        "counts": report["counts"],
    }


def cancel_media_batch(batch_id: str, staging_root: Path = MEDIA_STAGING_ROOT) -> None:
    if is_safe_filename(batch_id):
        shutil.rmtree(staging_root / batch_id, ignore_errors=True)


def get_media_overview(
    csv_path: Path = WORDS_CSV_PATH,
    ses_dir: Path = SES_DIR,
    gorsel_dir: Path = GORSEL_DIR,
) -> dict[str, Any]:
    """
    Medya ekranı için genel sağlık raporu:
    - ses/ ve gorsel/ klasörlerindeki dosya sayıları
    - Sesi eksik olan kelimeler ve beklenen standart dosya adları
    - Klasörde olup hiçbir kelimede kullanılmayan (sahipsiz) dosyalar
    """
    rows = read_words_csv(csv_path)
    report = evaluate_dataset(rows, ses_dir=ses_dir, gorsel_dir=gorsel_dir)

    referenced_audio: set[str] = set()
    referenced_images: set[str] = set()
    for r in rows:
        if r.get("ses_kelime", "").strip():
            referenced_audio.add(r["ses_kelime"].strip().lower())
        if r.get("ses_ornek", "").strip():
            referenced_audio.add(r["ses_ornek"].strip().lower())
        if r.get("gorsel_tip", "").strip() == "dosya" and r.get("gorsel", "").strip():
            referenced_images.add(r["gorsel"].strip().lower())

    disk_audio_files = (
        sorted([p.name for p in ses_dir.iterdir() if p.is_file() and not p.name.startswith(".")])
        if ses_dir.exists()
        else []
    )
    disk_image_files = (
        sorted([p.name for p in gorsel_dir.iterdir() if p.is_file() and not p.name.startswith(".")])
        if gorsel_dir.exists()
        else []
    )

    orphan_audio = [f for f in disk_audio_files if f.lower() not in referenced_audio]
    orphan_images = [f for f in disk_image_files if f.lower() not in referenced_images]

    missing_media_words: list[dict[str, Any]] = []
    for item in report["items"]:
        r = item["row"]
        m = item["media"]
        if not m["audio_complete"] or m["visual_state"] == "dosya_eksik":
            slug = en_to_slug(r["en"]) or r["id"]
            expected: list[str] = []
            if not m["word_audio_ok"]:
                expected.append(r["ses_kelime"] or f"{slug}.mp3")
            if m["example_audio_required"] and not m["example_audio_ok"]:
                expected.append(r["ses_ornek"] or f"{slug}_ex.mp3")
            if m["visual_state"] == "dosya_eksik":
                expected.append(r["gorsel"])
            missing_media_words.append(
                {
                    "id": r["id"],
                    "en": r["en"],
                    "tr": r["tr"],
                    "pos": r["pos"],
                    "is_active": item["is_active"],
                    "expected_files": expected,
                    "details": m["missing_audio"] + ([m["visual_warning"]] if m["visual_warning"] else []),
                }
            )

    # Elle atama seçim kutusu için hafif kelime listesi
    word_options = [
        {"id": r["id"], "label": f"{r['id']} — {r['en']} ({r['pos']}: {r['tr']})"}
        for r in rows
    ]

    return {
        "counts": report["counts"],
        "disk_audio_count": len(disk_audio_files),
        "disk_image_count": len(disk_image_files),
        "orphan_audio": orphan_audio,
        "orphan_images": orphan_images,
        "missing_media_words": missing_media_words,
        "word_options": word_options,
    }
