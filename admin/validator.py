from __future__ import annotations

import re
from pathlib import Path
from typing import Any

from .config import GORSEL_DIR, SES_DIR, VALID_GORSEL_TIPLERI

_HEX_COLOR_RE = re.compile(r"^#[0-9A-Fa-f]{6}$")
_WORD_ID_RE = re.compile(r"^[A-Za-z0-9_-]+$")


def tr_lower(text: str) -> str:
    """Türkçe büyük İ/I harflerini bozmadan küçük harfe çevirir."""
    return text.strip().replace("İ", "i").replace("I", "ı").lower()


def norm_en(text: str) -> str:
    """İngilizce kelime karşılaştırması için standart normalizasyon."""
    cleaned = text.strip().replace("’", "'").replace("‘", "'")
    cleaned = re.sub(r"\s+", " ", cleaned)
    return cleaned.lower()


def normalize_aktif(value: str | None, default: str = "1") -> tuple[str, str | None]:
    """
    aktif değerini '1' veya '0' olarak normalize eder.
    Geçersiz bir değerse (default, hata_mesaji) döndürür.
    """
    if value is None or str(value).strip() == "":
        return default, None
    v = tr_lower(str(value))
    if v in {"1", "true", "evet", "aktif", "yes"}:
        return "1", None
    if v in {"0", "false", "hayır", "hayir", "pasif", "no"}:
        return "0", None
    return default, f"Geçersiz aktif değeri: '{value}' (1 veya 0 olmalı)."


def is_safe_filename(file_name: str) -> bool:
    if not file_name:
        return False
    if ".." in file_name or "/" in file_name or "\\" in file_name:
        return False
    if ":" in file_name:
        return False
    return True


def is_existing_nonempty_file(directory: Path, file_name: str) -> bool:
    if not is_safe_filename(file_name):
        return False
    target = directory / file_name
    return target.is_file() and target.stat().st_size > 0


def contains_target_word(sentence: str, target: str) -> bool:
    """
    Master Spec Bölüm 9 & content_builder.dart ile aynı kural:
    ornek_form (yoksa en) kelimesinin ornek_en cümlesinde geçip geçmediğini kontrol eder.
    """
    norm_sent = sentence.replace("’", "'").replace("‘", "'")
    norm_tgt = target.strip().replace("’", "'").replace("‘", "'")
    if not norm_tgt:
        return False
    pattern = re.compile(
        r"(^|[^A-Za-z0-9_])" + re.escape(norm_tgt) + r"($|[^A-Za-z0-9_])",
        re.IGNORECASE,
    )
    return bool(pattern.search(norm_sent))


def validate_single_row_fields(
    row: dict[str, str],
    published_words: dict[str, dict[str, Any]] | None = None,
) -> list[str]:
    """
    Tek bir kelime satırının veri kurallarını doğrular.
    Not: Eksik ses dosyası bir kayıt hatası DEĞİLDİR (kelime listede görünür ama yayınlanmaz).
    Burada yalnızca kaydı/veriyi bozacak yapısal hatalar döndürülür.
    """
    errors: list[str] = []
    published_words = published_words or {}

    word_id = row.get("id", "").strip()
    en = row.get("en", "").strip()
    tr = row.get("tr", "").strip()
    pos = row.get("pos", "").strip()
    gorsel_tip = row.get("gorsel_tip", "").strip()
    gorsel = row.get("gorsel", "").strip()
    kategori = row.get("kategori", "").strip()
    seviye = row.get("seviye", "").strip()
    ornek_en = row.get("ornek_en", "").strip()
    ornek_tr = row.get("ornek_tr", "").strip()
    ornek_form = row.get("ornek_form", "").strip()
    alt_siralar = row.get("alt_siralar", "").strip()
    ses_kelime = row.get("ses_kelime", "").strip()
    ses_ornek = row.get("ses_ornek", "").strip()
    aktif_raw = row.get("aktif", "1")

    if not word_id:
        errors.append("Kelime kimliği (id) boş olamaz.")
    elif not _WORD_ID_RE.match(word_id):
        errors.append(f"Geçersiz id biçimi: '{word_id}' (sadece harf, rakam, _ ve - kullanılabilir).")

    if not en:
        errors.append("İngilizce kelime (en) boş olamaz.")
    if not tr:
        errors.append("Türkçe karşılık (tr) boş olamaz.")
    if not pos:
        errors.append("Sözcük türü (pos) boş olamaz.")
    if not kategori:
        errors.append("Kategori boş olamaz.")
    if not seviye:
        errors.append("Seviye (örn. A1, A2) boş olamaz.")

    _, aktif_err = normalize_aktif(aktif_raw)
    if aktif_err:
        errors.append(aktif_err)

    # Yayınlanmış ID koruması: yayınlanmış id başka İngilizce kelimeye verilemez
    if word_id and word_id in published_words and en:
        locked_en = str(published_words[word_id].get("en", "")).strip()
        if locked_en and norm_en(en) != norm_en(locked_en):
            errors.append(
                f"Yayınlanmış ID kilitlidir: '{word_id}' daha önce '{locked_en}' kelimesiyle "
                f"yayınlandığı için '{en}' kelimesine değiştirilemez (kullanıcı ilerlemesi buna bağlı)."
            )

    # Görsel kuralları (görsel zorunlu değil; soyut kelimede ikisi de boş olabilir)
    if not gorsel_tip and gorsel:
        errors.append("Görsel alanı dolu ama görsel tipi (gorsel_tip) boş bırakılmış.")
    elif gorsel_tip:
        if gorsel_tip not in VALID_GORSEL_TIPLERI:
            errors.append(
                f"Geçersiz gorsel_tip '{gorsel_tip}' "
                f"(emoji, renk, yazi veya dosya olmalı)."
            )
        if not gorsel:
            errors.append(f"Görsel tipi '{gorsel_tip}' seçilmiş ama görsel alanı boş.")
        elif gorsel_tip == "renk" and not _HEX_COLOR_RE.match(gorsel):
            errors.append(f"Renk görseli #RRGGBB biçiminde olmalıdır (bulunan: '{gorsel}').")
        elif gorsel_tip == "dosya" and not is_safe_filename(gorsel):
            errors.append(f"Geçersiz görsel dosya adı: '{gorsel}'.")

    # Örnek cümle kuralları (Master Spec Bölüm 9)
    if ornek_en:
        if not ornek_tr:
            errors.append("İngilizce örnek cümle (ornek_en) var ama Türkçe çevirisi (ornek_tr) boş.")
        target = ornek_form if ornek_form else en
        if target and not contains_target_word(ornek_en, target):
            errors.append(
                f"'{target}' kelimesi örnek cümle içinde bulunamadı ('{ornek_en}'). "
                f"Cümlede çekimli geçiyorsa ornek_form sütununa o biçimi yazın."
            )
    else:
        if ornek_tr:
            errors.append("Türkçe örnek cümle (ornek_tr) var ama İngilizce örnek cümle (ornek_en) boş.")
        if ornek_form:
            errors.append("Örnek cümle boşken ornek_form dolu olamaz.")
        if alt_siralar:
            errors.append("Örnek cümle boşken alt_siralar dolu olamaz.")

    # Dosya adı güvenlik kontrolü (klasör dışına çıkmayı engelle)
    if ses_kelime and not is_safe_filename(ses_kelime):
        errors.append(f"Geçersiz kelime ses dosyası adı: '{ses_kelime}'.")
    if ses_ornek and not is_safe_filename(ses_ornek):
        errors.append(f"Geçersiz örnek cümle ses dosyası adı: '{ses_ornek}'.")

    return errors


def inspect_row_media(
    row: dict[str, str],
    ses_dir: Path = SES_DIR,
    gorsel_dir: Path = GORSEL_DIR,
) -> dict[str, Any]:
    """Kelimenin ses ve görsel dosyalarının diskteki durumunu inceler."""
    ses_kelime = row.get("ses_kelime", "").strip()
    ses_ornek = row.get("ses_ornek", "").strip()
    ornek_en = row.get("ornek_en", "").strip()
    gorsel_tip = row.get("gorsel_tip", "").strip()
    gorsel = row.get("gorsel", "").strip()

    missing_audio: list[str] = []

    word_audio_ok = False
    if not ses_kelime:
        missing_audio.append("Kelime sesi adı (ses_kelime) belirtilmemiş.")
    elif not is_existing_nonempty_file(ses_dir, ses_kelime):
        missing_audio.append(f"Kelime ses dosyası klasörde yok: {ses_kelime}")
    else:
        word_audio_ok = True

    example_audio_required = bool(ornek_en)
    example_audio_ok = True
    if example_audio_required:
        if not ses_ornek:
            example_audio_ok = False
            missing_audio.append("Örnek cümle var ama örnek sesi adı (ses_ornek) boş.")
        elif not is_existing_nonempty_file(ses_dir, ses_ornek):
            example_audio_ok = False
            missing_audio.append(f"Örnek cümle ses dosyası klasörde yok: {ses_ornek}")
    elif ses_ornek and not is_existing_nonempty_file(ses_dir, ses_ornek):
        # Örnek cümle yok ama ses_ornek yazılmış ve dosyası da yok -> uyarı için not et
        example_audio_ok = False
        missing_audio.append(f"Tanımlı ses_ornek dosyası klasörde yok: {ses_ornek}")

    audio_complete = word_audio_ok and example_audio_ok

    # Görsel durumu
    visual_missing = False
    visual_warning: str | None = None
    if not gorsel_tip or not gorsel:
        visual_state = "yok"  # Soyut veya görselsiz kelime
        visual_missing = True
    elif gorsel_tip == "dosya":
        if is_existing_nonempty_file(gorsel_dir, gorsel):
            visual_state = "dosya_hazir"
        else:
            visual_state = "dosya_eksik"
            visual_missing = True
            visual_warning = f"Görsel dosyası klasörde bulunamadı: {gorsel}"
    else:
        visual_state = "hazir"  # emoji, renk, yazi

    return {
        "word_audio_ok": word_audio_ok,
        "example_audio_required": example_audio_required,
        "example_audio_ok": example_audio_ok,
        "audio_complete": audio_complete,
        "missing_audio": missing_audio,
        "visual_state": visual_state,
        "visual_missing": visual_missing,
        "visual_warning": visual_warning,
    }


def evaluate_dataset(
    rows: list[dict[str, str]],
    ses_dir: Path = SES_DIR,
    gorsel_dir: Path = GORSEL_DIR,
    published_words: dict[str, dict[str, Any]] | None = None,
) -> dict[str, Any]:
    """
    Tüm words.csv listesini baştan sona doğrular:
    - Yapısal hatalar, tekrar eden id'ler, tekrar eden (en + pos) çiftleri
    - Aynı en + farklı pos uyarıları (engellemez)
    - Eksik ses / eksik görsel durumları
    - Yayına hazır olan / olmayan kelime sayıları
    """
    published_words = published_words or {}

    id_Map: dict[str, list[int]] = {}
    en_pos_map: dict[tuple[str, str], list[tuple[int, str]]] = {}
    en_only_map: dict[str, list[tuple[int, str, str]]] = {}

    for idx, r in enumerate(rows):
        wid = r.get("id", "").strip()
        en_key = norm_en(r.get("en", ""))
        pos_key = tr_lower(r.get("pos", ""))
        pos_raw = r.get("pos", "").strip()

        if wid:
            id_Map.setdefault(wid, []).append(idx)
        if en_key and pos_key:
            en_pos_map.setdefault((en_key, pos_key), []).append((idx, wid))
        if en_key:
            en_only_map.setdefault(en_key, []).append((idx, wid, pos_raw))

    evaluated_rows: list[dict[str, Any]] = []
    counts = {
        "total": len(rows),
        "active": 0,
        "passive": 0,
        "publish_ready": 0,
        "missing_audio": 0,
        "missing_visual": 0,
        "with_errors": 0,
        "with_warnings": 0,
    }

    for idx, r in enumerate(rows):
        line_no = idx + 2  # Başlık satırı 1 olduğu için veri satırı 2'den başlar
        wid = r.get("id", "").strip()
        en_val = r.get("en", "").strip()
        pos_val = r.get("pos", "").strip()
        en_key = norm_en(en_val)
        pos_key = tr_lower(pos_val)
        aktif_val, _ = normalize_aktif(r.get("aktif", "1"))
        is_active = aktif_val == "1"
        is_published = wid in published_words

        errors = validate_single_row_fields(r, published_words=published_words)
        warnings: list[str] = []

        # Yinelenen ID kontrolü
        if wid and len(id_Map.get(wid, [])) > 1:
            errors.append(f"Yinelenen kelime kimliği (id): '{wid}'.")

        # Tekrar kontrolü: aynı en + pos tekrar sayılır (engellenir)
        if en_key and pos_key:
            same_en_pos = en_pos_map.get((en_key, pos_key), [])
            if len(same_en_pos) > 1:
                other_ids = [o_id or f"satır {o_idx + 2}" for o_idx, o_id in same_en_pos if o_idx != idx]
                errors.append(
                    f"Tekrar kelime (aynı en + pos): '{en_val} ({pos_val})' "
                    f"zaten kayıtlı ({', '.join(other_ids)})."
                )

        # Uyarı kontrolü: aynı en, farklı pos ise uyar ama engelleme
        if en_key:
            other_pos_entries = [
                f"{o_id} ({o_pos})"
                for o_idx, o_id, o_pos in en_only_map.get(en_key, [])
                if o_idx != idx and tr_lower(o_pos) != pos_key
            ]
            if other_pos_entries:
                warnings.append(
                    f"Aynı İngilizce kelime farklı türde de kayıtlı: {', '.join(other_pos_entries)}."
                )

        media = inspect_row_media(r, ses_dir=ses_dir, gorsel_dir=gorsel_dir)
        if media["visual_warning"]:
            warnings.append(media["visual_warning"])

        publish_ready = is_active and (len(errors) == 0) and media["audio_complete"]

        # Yayınlanmama nedenlerini kullanıcıya sade Türkçeyle listele
        publish_blockers: list[str] = []
        if not is_active:
            publish_blockers.append("Pasif kelime")
        if errors:
            publish_blockers.extend(errors)
        if not media["audio_complete"]:
            publish_blockers.extend(media["missing_audio"])

        if is_active:
            counts["active"] += 1
        else:
            counts["passive"] += 1

        if publish_ready:
            counts["publish_ready"] += 1
        if not media["audio_complete"]:
            counts["missing_audio"] += 1
        if media["visual_missing"]:
            counts["missing_visual"] += 1
        if errors:
            counts["with_errors"] += 1
        if warnings:
            counts["with_warnings"] += 1

        evaluated_rows.append(
            {
                "line_no": line_no,
                "row": {**r, "aktif": aktif_val},
                "is_active": is_active,
                "is_published": is_published,
                "errors": errors,
                "warnings": warnings,
                "media": media,
                "publish_ready": publish_ready,
                "publish_blockers": publish_blockers,
            }
        )

    # Yayınlanmış ama CSV'den bir şekilde silinmiş ID var mı kontrolü
    present_ids = {r.get("id", "").strip() for r in rows}
    missing_published_ids = [
        {"id": pid, "en": pinfo.get("en", "")}
        for pid, pinfo in published_words.items()
        if pid not in present_ids
    ]

    return {
        "counts": counts,
        "missing_published_ids": missing_published_ids,
        "items": evaluated_rows,
    }
