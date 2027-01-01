from __future__ import annotations

import hashlib
import io
import json
import sqlite3
import zipfile
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Protocol

import boto3
from botocore.config import Config as BotoConfig
from botocore.exceptions import BotoCoreError, ClientError
from dotenv import dotenv_values

from .config import (
    ADMIN_STATE_PATH,
    ENV_PATH,
    GORSEL_DIR,
    RELEASES_BUILD_DIR,
    SES_DIR,
    WORDS_CSV_PATH,
)
from .csv_engine import read_words_csv
from .state import load_admin_state, save_admin_state
from .validator import evaluate_dataset

CHUNK_SIZE = 100
FIXED_ZIP_DATETIME = (2026, 1, 1, 0, 0, 0)


class R2StorageClient(Protocol):
    """Gerçek Cloudflare R2 veya test depolaması için ortak arayüz."""

    def head_object_size(self, key: str) -> int | None:
        """Nesne R2'de varsa byte boyutunu, yoksa None döndürür."""
        ...

    def put_bytes(self, key: str, data: bytes, content_type: str) -> None:
        """Verilen byte dizisini R2'ye yükler."""
        ...

    def get_bytes(self, key: str) -> bytes | None:
        """Nesne R2'de varsa içeriğini, yoksa None döndürür."""
        ...


class Boto3R2Storage:
    """Cloudflare R2 (S3 uyumlu API) istemcisi."""

    def __init__(
        self,
        account_id: str,
        access_key_id: str,
        secret_access_key: str,
        bucket_name: str,
        key_prefix: str = "",
    ) -> None:
        self.bucket_name = bucket_name
        self.key_prefix = key_prefix.strip().strip("/")
        endpoint_url = f"https://{account_id}.r2.cloudflarestorage.com"
        self._s3 = boto3.client(
            "s3",
            endpoint_url=endpoint_url,
            aws_access_key_id=access_key_id,
            aws_secret_access_key=secret_access_key,
            region_name="auto",
            config=BotoConfig(
                signature_version="s3v4",
                connect_timeout=15,
                read_timeout=60,
                retries={"max_attempts": 3, "mode": "standard"},
            ),
        )

    def _full_key(self, key: str) -> str:
        clean = key.lstrip("/")
        return f"{self.key_prefix}/{clean}" if self.key_prefix else clean

    def head_object_size(self, key: str) -> int | None:
        full_key = self._full_key(key)
        try:
            resp = self._s3.head_object(Bucket=self.bucket_name, Key=full_key)
            return int(resp["ContentLength"])
        except ClientError as exc:
            code = str(exc.response.get("Error", {}).get("Code", ""))
            if code in {"404", "NoSuchKey", "NotFound"}:
                return None
            raise ValueError(f"R2 dosya kontrol hatası ({full_key}): {exc}") from exc
        except BotoCoreError as exc:
            raise ValueError(f"R2 bağlantı hatası ({full_key}): {exc}") from exc

    def put_bytes(self, key: str, data: bytes, content_type: str) -> None:
        full_key = self._full_key(key)
        try:
            self._s3.put_object(
                Bucket=self.bucket_name,
                Key=full_key,
                Body=data,
                ContentType=content_type,
            )
        except (ClientError, BotoCoreError) as exc:
            raise ValueError(f"R2 yükleme hatası ({full_key}): {exc}") from exc

    def get_bytes(self, key: str) -> bytes | None:
        full_key = self._full_key(key)
        try:
            resp = self._s3.get_object(Bucket=self.bucket_name, Key=full_key)
            return resp["Body"].read()
        except ClientError as exc:
            code = str(exc.response.get("Error", {}).get("Code", ""))
            if code in {"404", "NoSuchKey", "NotFound"}:
                return None
            raise ValueError(f"R2 okuma hatası ({full_key}): {exc}") from exc
        except BotoCoreError as exc:
            raise ValueError(f"R2 bağlantı hatası ({full_key}): {exc}") from exc


def load_r2_config(env_path: Path = ENV_PATH) -> dict[str, Any]:
    """
    .env dosyasından R2 yapılandırmasını okur.
    Gizli anahtarları dışarıya sızdırmadan durum raporu üretir.
    """
    values = dotenv_values(env_path) if env_path.exists() else {}

    def _val(k: str) -> str:
        v = str(values.get(k, "") or "").strip()
        # Şablon değerleri doldurulmamış say
        if v.endswith("_buraya"):
            return ""
        return v

    account_id = _val("R2_ACCOUNT_ID")
    access_key = _val("R2_ACCESS_KEY_ID")
    secret_key = _val("R2_SECRET_ACCESS_KEY")
    bucket_name = _val("R2_BUCKET_NAME")
    key_prefix = _val("R2_KEY_PREFIX")
    public_base_url = _val("R2_PUBLIC_BASE_URL")

    required_map = {
        "R2_ACCOUNT_ID": bool(account_id),
        "R2_ACCESS_KEY_ID": bool(access_key),
        "R2_SECRET_ACCESS_KEY": bool(secret_key),
        "R2_BUCKET_NAME": bool(bucket_name),
    }
    missing_keys = [k for k, ok in required_map.items() if not ok]

    return {
        "env_exists": env_path.exists(),
        "configured": len(missing_keys) == 0,
        "missing_keys": missing_keys,
        "bucket_name": bucket_name,
        "key_prefix": key_prefix,
        "public_base_url": public_base_url,
        "_secrets": {
            "account_id": account_id,
            "access_key_id": access_key,
            "secret_access_key": secret_key,
        },
    }


def create_r2_client_from_env(env_path: Path = ENV_PATH) -> Boto3R2Storage:
    cfg = load_r2_config(env_path)
    if not cfg["configured"]:
        eksik = ", ".join(cfg["missing_keys"])
        raise ValueError(
            f"R2 ayarları henüz tamamlanmamış (.env dosyasında eksik alanlar: {eksik}). "
            f".env.example dosyasını .env adıyla kopyalayıp Cloudflare R2 anahtarlarınızı girin."
        )
    sec = cfg["_secrets"]
    return Boto3R2Storage(
        account_id=sec["account_id"],
        access_key_id=sec["access_key_id"],
        secret_access_key=sec["secret_access_key"],
        bucket_name=cfg["bucket_name"],
        key_prefix=cfg["key_prefix"],
    )


def _read_strict_admin_state_for_publish(state_path: Path) -> tuple[bool, dict[str, Any]]:
    """
    Yayın öncesinde admin_state.json dosyasını katı modda okur.
    Dosya hiç yoksa (False, varsayılan) döner; dosya var ama bozuksa ValueError fırlatır.
    """
    if not state_path.exists():
        return False, load_admin_state(state_path)
    try:
        raw = state_path.read_text(encoding="utf-8")
        data = json.loads(raw)
    except Exception as exc:
        raise ValueError(
            f"admin_state.json okunamadı veya bozuk ({state_path}): {exc}. Yayın durduruldu."
        ) from exc
    if not isinstance(data, dict) or isinstance(data.get("current_version", 0), bool):
        raise ValueError("admin_state.json yapısı geçersiz. Yayın durduruldu.")
    try:
        int(data.get("current_version", 0))
    except (TypeError, ValueError) as exc:
        raise ValueError("admin_state.json içindeki current_version tam sayı değil. Yayın durduruldu.") from exc
    return True, load_admin_state(state_path)


def _read_remote_manifest_version(client: R2StorageClient) -> int | None:
    """
    R2 kökündeki canlı manifest.json dosyasını okur.
    - Henüz manifest.json yoksa (ilk yayın öncesi boş bucket) None döner.
    - Dosya varsa ancak bozuksa veya geçerli pozitif tam sayı 'version' içermiyorsa ValueError fırlatır.
    """
    raw_manifest = client.get_bytes("manifest.json")
    if raw_manifest is None:
        return None
    try:
        parsed = json.loads(raw_manifest.decode("utf-8"))
    except Exception as exc:
        raise ValueError(
            f"R2 üzerindeki canlı manifest.json bozuk veya okunamadı; yayın durduruldu: {exc}"
        ) from exc
    if not isinstance(parsed, dict):
        raise ValueError("R2 üzerindeki canlı manifest.json geçerli bir JSON nesnesi değil; yayın durduruldu.")
    ver = parsed.get("version")
    if isinstance(ver, bool) or not isinstance(ver, int) or ver < 0:
        raise ValueError(
            f"R2 üzerindeki canlı manifest.json geçersiz 'version' alanı içeriyor ({ver!r}); yayın durduruldu."
        )
    return ver


def verify_publish_version_guard(
    client: R2StorageClient,
    state_path: Path = ADMIN_STATE_PATH,
) -> tuple[dict[str, Any], int | None, int]:
    """
    Yayınlamadan önce R2'deki canlı manifest.json sürümünü ve yerel admin_state'i doğrular:
    - admin_state yoksa (R2'de canlı sürüm varken veya ilk yayından sonra silinmişse)
      veya R2'deki manifest.json sürümünün gerisindeyse yayını durdurur ve uyarır.
    - Üretilecek yeni sürümün R2'deki canlı sürümden kesin olarak büyük olmasını zorunlu kılar.
    """
    state_exists, state = _read_strict_admin_state_for_publish(state_path)
    local_version = int(state.get("current_version", 0))
    remote_version = _read_remote_manifest_version(client)

    if remote_version is not None:
        if not state_exists:
            raise ValueError(
                f"admin_state.json bulunamadı! R2 üzerinde canlı sürüm (v{remote_version}) mevcut. "
                f"Yayınlanmış kelime kilitlerinin ve sürüm geçmişinin bozulmaması için yayın durduruldu."
            )
        if local_version < remote_version:
            raise ValueError(
                f"Yerel admin_state sürümü (v{local_version}), R2'deki canlı manifest.json sürümünün "
                f"(v{remote_version}) gerisinde! Yayın durduruldu; lütfen admin_state.json dosyasını güncelleyin."
            )
        new_version = max(local_version, remote_version) + 1
        if new_version <= remote_version:
            raise ValueError(
                f"Yeni sürüm (v{new_version}), R2'deki canlı sürümden (v{remote_version}) büyük olmalıdır."
            )
    else:
        new_version = local_version + 1
        if new_version <= 0:
            raise ValueError(f"Geçersiz yeni sürüm numarası: v{new_version}")

    return state, remote_version, new_version


def test_r2_connection(
    storage: R2StorageClient | None = None,
    env_path: Path = ENV_PATH,
) -> dict[str, Any]:
    """R2 bucket erişimini ve canlıdaki manifest.json sürümünü kontrol eder."""
    client = storage or create_r2_client_from_env(env_path)
    raw_manifest = client.get_bytes("manifest.json")
    if raw_manifest is None:
        return {
            "ok": True,
            "remote_has_manifest": False,
            "remote_version": None,
            "message": "R2 bağlantısı başarılı! Bucket erişilebilir (henüz manifest.json yüklenmemiş).",
        }
    try:
        parsed = json.loads(raw_manifest.decode("utf-8"))
        ver = parsed.get("version")
        wcount = parsed.get("wordCount")
        return {
            "ok": True,
            "remote_has_manifest": True,
            "remote_version": ver,
            "remote_word_count": wcount,
            "message": f"R2 bağlantısı başarılı! Canlıdaki aktif sürüm: v{ver}.",
        }
    except Exception:
        return {
            "ok": True,
            "remote_has_manifest": True,
            "remote_version": None,
            "message": "R2 bağlantısı başarılı (bucket üzerinde okunamayan bir manifest.json var).",
        }


def _sha256_hex(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def build_sqlite_content_db_bytes(
    publishable_items: list[dict[str, Any]],
    work_dir: Path,
) -> bytes:
    """
    Drift ContentDatabase (schemaVersion=1) ile %100 aynı SQLite veritabanını üretir.
    - Yalnızca yayına hazır (aktif + sesi tam + hatasız) kelimeler yazılır.
    - Görsel tipi 'dosya' olup görsel dosyası diskte yoksa gorsel_tip ve gorsel NULL yazılır.
    """
    work_dir.mkdir(parents=True, exist_ok=True)
    tmp_db_path = work_dir / "_tmp_content_build.db"
    if tmp_db_path.exists():
        tmp_db_path.unlink()

    conn = sqlite3.connect(str(tmp_db_path))
    try:
        conn.execute("PRAGMA page_size = 4096;")
        conn.execute("PRAGMA user_version = 1;")
        conn.execute(
            """
            CREATE TABLE words (
              id TEXT NOT NULL PRIMARY KEY,
              en TEXT NOT NULL,
              tr TEXT NOT NULL,
              pos TEXT NOT NULL,
              gorsel_tip TEXT,
              gorsel TEXT,
              kategori TEXT NOT NULL,
              seviye TEXT NOT NULL,
              ornek_en TEXT,
              ornek_tr TEXT,
              ornek_form TEXT,
              alt_siralar TEXT,
              ses_kelime TEXT NOT NULL,
              ses_ornek TEXT
            );
            """
        )
        conn.execute("CREATE INDEX idx_words_kategori ON words (kategori);")
        conn.execute("CREATE INDEX idx_words_seviye ON words (seviye);")

        def _nullable(v: str) -> str | None:
            s = (v or "").strip()
            return s if s else None

        sorted_items = sorted(publishable_items, key=lambda x: x["row"]["id"])
        with conn:
            for item in sorted_items:
                r = item["row"]
                g_tip = _nullable(r.get("gorsel_tip", ""))
                g_val = _nullable(r.get("gorsel", ""))
                if item["media"]["visual_state"] == "dosya_eksik":
                    g_tip = None
                    g_val = None

                conn.execute(
                    """
                    INSERT INTO words (
                      id, en, tr, pos, gorsel_tip, gorsel, kategori, seviye,
                      ornek_en, ornek_tr, ornek_form, alt_siralar, ses_kelime, ses_ornek
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
                    """,
                    (
                        r["id"].strip(),
                        r["en"].strip(),
                        r["tr"].strip(),
                        r["pos"].strip(),
                        g_tip,
                        g_val,
                        r["kategori"].strip(),
                        r["seviye"].strip(),
                        _nullable(r.get("ornek_en", "")),
                        _nullable(r.get("ornek_tr", "")),
                        _nullable(r.get("ornek_form", "")),
                        _nullable(r.get("alt_siralar", "")),
                        r["ses_kelime"].strip(),
                        _nullable(r.get("ses_ornek", "")),
                    ),
                )
        conn.execute("VACUUM;")
    finally:
        conn.close()

    db_bytes = tmp_db_path.read_bytes()
    tmp_db_path.unlink(missing_ok=True)
    return db_bytes


def build_deterministic_package_zip(
    chunk_items: list[dict[str, Any]],
    ses_dir: Path,
    gorsel_dir: Path,
) -> bytes:
    """
    100 kelimelik grubun ses ve dosya-görsellerini deterministik (tekrar üretilebilir)
    gerçek bir .zip arşivine paketler. İçerik değişmezse SHA-256 özeti asla değişmez.
    """
    entries: dict[str, bytes] = {}
    for item in chunk_items:
        r = item["row"]
        ses_k = r.get("ses_kelime", "").strip()
        if ses_k:
            entries[f"ses/{ses_k}"] = (ses_dir / ses_k).read_bytes()

        ses_o = r.get("ses_ornek", "").strip()
        if ses_o and (ses_dir / ses_o).is_file():
            entries[f"ses/{ses_o}"] = (ses_dir / ses_o).read_bytes()

        if r.get("gorsel_tip", "").strip() == "dosya":
            g_name = r.get("gorsel", "").strip()
            if g_name and (gorsel_dir / g_name).is_file():
                entries[f"gorsel/{g_name}"] = (gorsel_dir / g_name).read_bytes()

    buf = io.BytesIO()
    with zipfile.ZipFile(buf, mode="w") as zf:
        for arcname in sorted(entries.keys()):
            zinfo = zipfile.ZipInfo(filename=arcname, date_time=FIXED_ZIP_DATETIME)
            zinfo.compress_type = zipfile.ZIP_DEFLATED
            zinfo.create_system = 0
            zinfo.external_attr = 0o644 << 16
            zf.writestr(zinfo, entries[arcname], compress_type=zipfile.ZIP_DEFLATED, compresslevel=6)

    return buf.getvalue()


def prepare_release_plan(
    csv_path: Path = WORDS_CSV_PATH,
    ses_dir: Path = SES_DIR,
    gorsel_dir: Path = GORSEL_DIR,
    state_path: Path = ADMIN_STATE_PATH,
    env_path: Path = ENV_PATH,
    storage: R2StorageClient | None = None,
) -> dict[str, Any]:
    """
    Yayınla ekranı için mevcut durumu, önceki sürüme göre farkları,
    yayınlanacak ve yayın dışı kalacak kelimeleri özetler.
    """
    rows = read_words_csv(csv_path)
    state_exists = state_path.exists()
    state = load_admin_state(state_path)
    published_words: dict[str, dict[str, Any]] = state.get("published_words", {})
    current_version = int(state.get("current_version", 0))
    next_version = current_version + 1
    releases: list[dict[str, Any]] = state.get("releases", [])

    report = evaluate_dataset(
        rows,
        ses_dir=ses_dir,
        gorsel_dir=gorsel_dir,
        published_words=published_words,
    )

    publishable = sorted(
        [item for item in report["items"] if item["publish_ready"]],
        key=lambda x: x["row"]["id"],
    )
    excluded_missing_audio = [
        {
            "id": item["row"]["id"],
            "en": item["row"]["en"],
            "tr": item["row"]["tr"],
            "pos": item["row"]["pos"],
            "reasons": item["media"]["missing_audio"],
        }
        for item in report["items"]
        if item["is_active"] and not item["errors"] and not item["media"]["audio_complete"]
    ]
    excluded_passive = [
        {
            "id": item["row"]["id"],
            "en": item["row"]["en"],
            "tr": item["row"]["tr"],
            "pos": item["row"]["pos"],
        }
        for item in report["items"]
        if not item["is_active"]
    ]
    active_errors = [
        {
            "id": item["row"]["id"],
            "en": item["row"]["en"],
            "errors": item["errors"],
        }
        for item in report["items"]
        if item["is_active"] and item["errors"]
    ]

    # Yeni kilitlenecek ID'ler (daha önce hiç yayınlanmamış olanlar)
    newly_locked_ids = [
        item["row"]["id"]
        for item in publishable
        if item["row"]["id"] not in published_words
    ]

    # Son yayına göre kelime farkı ve değişmeyen paket tahmini
    prev_release = releases[-1] if releases else None
    prev_pkg_hashes: set[str] = set()
    diff_summary = {
        "is_first_release": prev_release is None,
        "added_words": len(publishable),
        "removed_words": 0,
        "unchanged_packages_est": 0,
        "to_upload_packages_est": 0,
    }

    if prev_release:
        prev_ids = set(prev_release.get("word_ids", []))
        curr_ids = {item["row"]["id"] for item in publishable}
        diff_summary["added_words"] = len(curr_ids - prev_ids)
        diff_summary["removed_words"] = len(prev_ids - curr_ids)
        for p in prev_release.get("manifest", {}).get("packages", []):
            prev_pkg_hashes.add(p.get("sha256", ""))

    # Paket ön-hesaplaması (boyut ve parmak izleri)
    planned_packages: list[dict[str, Any]] = []
    for i in range(0, len(publishable), CHUNK_SIZE):
        chunk = publishable[i : i + CHUNK_SIZE]
        pkg_index = (i // CHUNK_SIZE) + 1
        pkg_id = f"pkg_{pkg_index:03d}"
        zip_bytes = build_deterministic_package_zip(chunk, ses_dir=ses_dir, gorsel_dir=gorsel_dir)
        sha = _sha256_hex(zip_bytes)
        pkg_name = f"{pkg_id}_{sha[:12]}.zip"
        already_known = sha in prev_pkg_hashes
        if already_known:
            diff_summary["unchanged_packages_est"] += 1
        else:
            diff_summary["to_upload_packages_est"] += 1
        planned_packages.append(
            {
                "id": pkg_id,
                "name": pkg_name,
                "fromWordId": chunk[0]["row"]["id"],
                "toWordId": chunk[-1]["row"]["id"],
                "word_count": len(chunk),
                "size": len(zip_bytes),
                "sha256": sha,
                "unchanged_from_previous": already_known,
            }
        )

    can_publish_data = len(publishable) > 0 and len(active_errors) == 0 and len(report["missing_published_ids"]) == 0
    block_reasons: list[str] = []
    if len(publishable) == 0:
        block_reasons.append("Yayına hazır (aktif ve sesi tam) en az 1 kelime olmalıdır.")
    if active_errors:
        block_reasons.append(
            f"Aktif kelimelerde düzeltilmesi gereken {len(active_errors)} yapısal hata var."
        )
    if report["missing_published_ids"]:
        eksikler = ", ".join(x["id"] for x in report["missing_published_ids"])
        block_reasons.append(
            f"Daha önce yayınlanmış şu ID'ler words.csv içinde eksik (silme yasaktır, pasife alın): {eksikler}"
        )

    r2_cfg = load_r2_config(env_path)
    r2_status = {k: v for k, v in r2_cfg.items() if k != "_secrets"}

    remote_version: int | None = None
    if storage is not None:
        try:
            remote_version = _read_remote_manifest_version(storage)
            if remote_version is not None:
                if not state_exists:
                    block_reasons.append(
                        f"admin_state.json bulunamadı; R2'de canlı sürüm (v{remote_version}) mevcut."
                    )
                elif current_version < remote_version:
                    block_reasons.append(
                        f"Yerel admin_state sürümü (v{current_version}), R2'deki canlı manifest.json sürümünün (v{remote_version}) gerisinde."
                    )
                next_version = max(current_version, remote_version) + 1
        except ValueError as exc:
            block_reasons.append(str(exc))

    can_publish_data = (
        len(publishable) > 0
        and len(active_errors) == 0
        and len(report["missing_published_ids"]) == 0
        and len(block_reasons) == 0
    )

    # Sürüm geçmişini en yeniden eskiye sırala
    releases_view = [
        {
            "version": rel["version"],
            "published_at": rel.get("published_at", ""),
            "word_count": rel.get("word_count", 0),
            "package_count": len(rel.get("manifest", {}).get("packages", [])),
            "content_db_name": rel.get("manifest", {}).get("contentDb", {}).get("name", ""),
            "note": rel.get("note", "Normal yayın"),
            "rollback_from": rel.get("rollback_target_version"),
            "is_active": rel["version"] == current_version,
        }
        for rel in reversed(releases)
    ]

    return {
        "current_version": current_version,
        "next_version": next_version,
        "r2_status": r2_status,
        "can_publish_data": can_publish_data,
        "block_reasons": block_reasons,
        "counts": {
            "total_csv": report["counts"]["total"],
            "publish_ready": len(publishable),
            "excluded_missing_audio": len(excluded_missing_audio),
            "excluded_passive": len(excluded_passive),
            "active_errors": len(active_errors),
            "package_count": len(planned_packages),
            "newly_locked_ids_count": len(newly_locked_ids),
            "already_locked_ids_count": len(published_words),
        },
        "diff_summary": diff_summary,
        "planned_packages": planned_packages,
        "excluded_missing_audio": excluded_missing_audio,
        "excluded_passive": excluded_passive,
        "active_errors": active_errors,
        "releases": releases_view,
    }


def build_release_bundle(
    version: int,
    csv_path: Path = WORDS_CSV_PATH,
    ses_dir: Path = SES_DIR,
    gorsel_dir: Path = GORSEL_DIR,
    state_path: Path = ADMIN_STATE_PATH,
    out_dir: Path | None = None,
) -> dict[str, Any]:
    """
    Verilen sürüm numarası için content_v{version}.db, pkg_XXX_{hash12}.zip
    ve manifest.json dosyalarını üretir ve doğrular.
    """
    rows = read_words_csv(csv_path)
    state = load_admin_state(state_path)
    published_words = state.get("published_words", {})

    report = evaluate_dataset(
        rows,
        ses_dir=ses_dir,
        gorsel_dir=gorsel_dir,
        published_words=published_words,
    )

    active_errors = [i for i in report["items"] if i["is_active"] and i["errors"]]
    if active_errors:
        first = active_errors[0]
        raise ValueError(
            f"Aktif kelimede hata var ({first['row']['id']}): {'; '.join(first['errors'])}"
        )
    if report["missing_published_ids"]:
        eksikler = ", ".join(x["id"] for x in report["missing_published_ids"])
        raise ValueError(f"Daha önce yayınlanmış ID'ler CSV'den silinemez: {eksikler}")

    publishable = sorted(
        [item for item in report["items"] if item["publish_ready"]],
        key=lambda x: x["row"]["id"],
    )
    if not publishable:
        raise ValueError("Yayına hazır (aktif ve sesi tam) kelime bulunamadı.")

    target_dir = out_dir or (RELEASES_BUILD_DIR / f"v{version}")
    target_dir.mkdir(parents=True, exist_ok=True)

    # 1) SQLite content_v{version}.db
    db_name = f"content_v{version}.db"
    db_bytes = build_sqlite_content_db_bytes(publishable, work_dir=target_dir)
    db_sha = _sha256_hex(db_bytes)
    (target_dir / db_name).write_bytes(db_bytes)

    # 2) ~100 kelimelik deterministik .zip paketleri
    package_artifacts: list[tuple[dict[str, Any], bytes]] = []
    manifest_packages: list[dict[str, Any]] = []
    for i in range(0, len(publishable), CHUNK_SIZE):
        chunk = publishable[i : i + CHUNK_SIZE]
        pkg_index = (i // CHUNK_SIZE) + 1
        pkg_id = f"pkg_{pkg_index:03d}"
        zip_bytes = build_deterministic_package_zip(chunk, ses_dir=ses_dir, gorsel_dir=gorsel_dir)
        zip_sha = _sha256_hex(zip_bytes)
        pkg_name = f"{pkg_id}_{zip_sha[:12]}.zip"
        (target_dir / pkg_name).write_bytes(zip_bytes)

        entry = {
            "id": pkg_id,
            "fromWordId": chunk[0]["row"]["id"],
            "toWordId": chunk[-1]["row"]["id"],
            "name": pkg_name,
            "size": len(zip_bytes),
            "sha256": zip_sha,
        }
        manifest_packages.append(entry)
        package_artifacts.append((entry, zip_bytes))

    published_at = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    manifest = {
        "version": version,
        "publishedAt": published_at,
        "wordCount": len(publishable),
        "contentDb": {
            "name": db_name,
            "size": len(db_bytes),
            "sha256": db_sha,
        },
        "packages": manifest_packages,
    }
    manifest_bytes = (json.dumps(manifest, ensure_ascii=False, indent=2) + "\n").encode("utf-8")
    (target_dir / "manifest.json").write_bytes(manifest_bytes)

    return {
        "version": version,
        "published_at": published_at,
        "target_dir": str(target_dir),
        "publishable_items": publishable,
        "db_name": db_name,
        "db_bytes": db_bytes,
        "package_artifacts": package_artifacts,
        "manifest": manifest,
        "manifest_bytes": manifest_bytes,
    }


def publish_new_release(
    note: str = "",
    storage: R2StorageClient | None = None,
    csv_path: Path = WORDS_CSV_PATH,
    ses_dir: Path = SES_DIR,
    gorsel_dir: Path = GORSEL_DIR,
    state_path: Path = ADMIN_STATE_PATH,
    builds_root: Path = RELEASES_BUILD_DIR,
    env_path: Path = ENV_PATH,
) -> dict[str, Any]:
    """
    Yeni içerik sürümünü R2'ye atomik sırayla yayınlar:
    1) Sadece R2'de henüz bulunmayan .zip medya paketleri yüklenir (değişmeyenler tekrar yüklenmez).
    2) content_v{version}.db yüklenir.
    3) manifests/manifest_v{version}.json arşiv kopyası yüklenir.
    4) EN SON kök manifest.json yüklenir (yarıda kesilirse canlı uygulama bozulmaz).
    5) Yayınlanan tüm kelime ID'leri kalıcı olarak kilitlenir ve sürüm artırılır.
    """
    client = storage or create_r2_client_from_env(env_path)
    state, remote_version, new_version = verify_publish_version_guard(
        client=client,
        state_path=state_path,
    )

    bundle = build_release_bundle(
        version=new_version,
        csv_path=csv_path,
        ses_dir=ses_dir,
        gorsel_dir=gorsel_dir,
        state_path=state_path,
        out_dir=builds_root / f"v{new_version}",
    )

    uploaded_packages: list[str] = []
    skipped_packages: list[str] = []

    # ADIM 1: Medya paketlerini kontrol et ve yalnızca R2'de olmayanları yükle
    for pkg_entry, pkg_bytes in bundle["package_artifacts"]:
        pkg_name = pkg_entry["name"]
        remote_size = client.head_object_size(pkg_name)
        if remote_size == pkg_entry["size"]:
            skipped_packages.append(pkg_name)
        else:
            client.put_bytes(pkg_name, pkg_bytes, content_type="application/zip")
            uploaded_packages.append(pkg_name)

    # ADIM 2: SQLite content_v{version}.db yükle
    client.put_bytes(
        bundle["db_name"],
        bundle["db_bytes"],
        content_type="application/octet-stream",
    )

    # ADIM 3: Tarihçe manifest kopyasını yükle
    client.put_bytes(
        f"manifests/manifest_v{new_version}.json",
        bundle["manifest_bytes"],
        content_type="application/json; charset=utf-8",
    )

    # ADIM 4 (ATOMİK GEÇİŞ): En son ana manifest.json dosyasını güncelle
    client.put_bytes(
        "manifest.json",
        bundle["manifest_bytes"],
        content_type="application/json; charset=utf-8",
    )

    # ADIM 5: Yerel sürüm durumunu ve kalıcı yayınlanmış ID kilidini güncelle
    published_words: dict[str, dict[str, Any]] = state.get("published_words", {})
    newly_locked = 0
    word_ids: list[str] = []
    for item in bundle["publishable_items"]:
        wid = item["row"]["id"]
        word_ids.append(wid)
        if wid not in published_words:
            published_words[wid] = {
                "en": item["row"]["en"],
                "first_version": new_version,
            }
            newly_locked += 1

    release_record = {
        "version": new_version,
        "published_at": bundle["published_at"],
        "word_count": len(word_ids),
        "word_ids": word_ids,
        "note": note.strip() or f"Sürüm v{new_version} yayını",
        "rollback_target_version": None,
        "manifest": bundle["manifest"],
        "uploaded_packages": uploaded_packages,
        "skipped_packages": skipped_packages,
    }

    state["current_version"] = new_version
    state["published_words"] = published_words
    state.setdefault("releases", []).append(release_record)
    save_admin_state(state, state_path=state_path)

    return {
        "version": new_version,
        "word_count": len(word_ids),
        "uploaded_packages": uploaded_packages,
        "skipped_packages": skipped_packages,
        "newly_locked_ids": newly_locked,
        "content_db_name": bundle["db_name"],
        "published_at": bundle["published_at"],
    }


def rollback_to_release(
    target_version: int,
    storage: R2StorageClient | None = None,
    state_path: Path = ADMIN_STATE_PATH,
    builds_root: Path = RELEASES_BUILD_DIR,
    env_path: Path = ENV_PATH,
) -> dict[str, Any]:
    """
    Daha önce yayınlanmış bir sürüme güvenli geri dönüş (Rollback):
    - Flutter uygulaması yalnızca 'manifest.version > currentVersion' olduğunda
      güncellemeyi indirdiği için, hedef sürümün veritabanı ve medya paketleri
      yeni bir sürüm numarası (current_version + 1) altında yayınlanır.
    - Önce hedef sürümün tüm dosyalarının R2'de yerinde olduğu doğrulanır
      (eksikse yerel builds_root yedeğinden tamamlanır), en son manifest.json yazılır.
    """
    client = storage or create_r2_client_from_env(env_path)
    state, remote_version, guarded_next_version = verify_publish_version_guard(
        client=client,
        state_path=state_path,
    )
    current_version = int(state.get("current_version", 0))
    releases: list[dict[str, Any]] = state.get("releases", [])

    if target_version == current_version:
        raise ValueError(f"v{target_version} zaten şu anki aktif sürüm.")

    target_rel = next((r for r in releases if int(r["version"]) == target_version), None)
    if not target_rel:
        raise ValueError(f"Sürüm geçmişinde v{target_version} bulunamadı.")

    old_manifest = target_rel["manifest"]
    db_info = old_manifest["contentDb"]
    packages_info = old_manifest["packages"]

    re_uploaded_files: list[str] = []

    # 1) Medya paketlerinin R2'de sağlam durduğunu doğrula
    for pkg in packages_info:
        p_name = pkg["name"]
        remote_sz = client.head_object_size(p_name)
        if remote_sz != pkg["size"]:
            local_fallback = builds_root / f"v{target_version}" / p_name
            if local_fallback.is_file() and local_fallback.stat().st_size == pkg["size"]:
                client.put_bytes(p_name, local_fallback.read_bytes(), content_type="application/zip")
                re_uploaded_files.append(p_name)
            else:
                raise ValueError(
                    f"Geri dönülecek sürümün medya paketi R2'de bulunamadı: {p_name}"
                )

    # 2) Veritabanı dosyasının R2'de sağlam durduğunu doğrula
    db_name = db_info["name"]
    remote_db_sz = client.head_object_size(db_name)
    if remote_db_sz != db_info["size"]:
        local_db_fallback = builds_root / f"v{target_version}" / db_name
        if local_db_fallback.is_file() and local_db_fallback.stat().st_size == db_info["size"]:
            client.put_bytes(
                db_name,
                local_db_fallback.read_bytes(),
                content_type="application/octet-stream",
            )
            re_uploaded_files.append(db_name)
        else:
            raise ValueError(
                f"Geri dönülecek sürümün veritabanı dosyası R2'de bulunamadı: {db_name}"
            )

    # 3) Yeni sürüm numaralı manifest oluştur ve önce arşiv kopyasını, en son kök manifest.json'ı yükle
    new_version = guarded_next_version
    published_at = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    new_manifest = {
        "version": new_version,
        "publishedAt": published_at,
        "wordCount": target_rel.get("word_count", old_manifest.get("wordCount", 0)),
        "rollbackFromVersion": target_version,
        "contentDb": db_info,
        "packages": packages_info,
    }
    manifest_bytes = (json.dumps(new_manifest, ensure_ascii=False, indent=2) + "\n").encode("utf-8")

    out_dir = builds_root / f"v{new_version}"
    out_dir.mkdir(parents=True, exist_ok=True)
    (out_dir / "manifest.json").write_bytes(manifest_bytes)

    client.put_bytes(
        f"manifests/manifest_v{new_version}.json",
        manifest_bytes,
        content_type="application/json; charset=utf-8",
    )
    client.put_bytes(
        "manifest.json",
        manifest_bytes,
        content_type="application/json; charset=utf-8",
    )

    rollback_record = {
        "version": new_version,
        "published_at": published_at,
        "word_count": target_rel.get("word_count", 0),
        "word_ids": target_rel.get("word_ids", []),
        "note": f"v{target_version} sürümüne geri dönüş",
        "rollback_target_version": target_version,
        "manifest": new_manifest,
        "uploaded_packages": re_uploaded_files,
        "skipped_packages": [p["name"] for p in packages_info if p["name"] not in re_uploaded_files],
    }

    state["current_version"] = new_version
    state.setdefault("releases", []).append(rollback_record)
    save_admin_state(state, state_path=state_path)

    return {
        "new_version": new_version,
        "restored_from_version": target_version,
        "word_count": rollback_record["word_count"],
        "re_uploaded_files": re_uploaded_files,
        "published_at": published_at,
    }


def verify_local_dry_run(
    csv_path: Path = WORDS_CSV_PATH,
    ses_dir: Path = SES_DIR,
    gorsel_dir: Path = GORSEL_DIR,
    state_path: Path = ADMIN_STATE_PATH,
    builds_root: Path = RELEASES_BUILD_DIR,
) -> dict[str, Any]:
    """
    R2'ye hiçbir şey göndermeden ve sürüm numarasını artırmadan bilgisayarda
    content.db + .zip paketlerini + manifest.json dosyasını üretip bütünlüğünü doğrular.
    """
    state = load_admin_state(state_path)
    preview_version = int(state.get("current_version", 0)) + 1
    dry_dir = builds_root / "dry_run_preview"

    bundle = build_release_bundle(
        version=preview_version,
        csv_path=csv_path,
        ses_dir=ses_dir,
        gorsel_dir=gorsel_dir,
        state_path=state_path,
        out_dir=dry_dir,
    )

    # SQLite bütünlük doğrulaması
    db_path = dry_dir / bundle["db_name"]
    conn = sqlite3.connect(str(db_path))
    try:
        user_ver = conn.execute("PRAGMA user_version;").fetchone()[0]
        row_count = conn.execute("SELECT COUNT(*) FROM words;").fetchone()[0]
    finally:
        conn.close()

    if user_ver != 1 or row_count != len(bundle["publishable_items"]):
        raise ValueError("Üretilen SQLite content.db doğrulamadan geçemedi.")

    # ZIP bütünlük doğrulaması
    total_zip_files = 0
    for pkg_entry, _ in bundle["package_artifacts"]:
        zpath = dry_dir / pkg_entry["name"]
        with zipfile.ZipFile(zpath, "r") as zf:
            corrupt = zf.testzip()
            if corrupt is not None:
                raise ValueError(f"ZIP paketi doğrulama hatası ({corrupt})")
            total_zip_files += len(zf.namelist())

    return {
        "ok": True,
        "preview_version": preview_version,
        "output_dir": str(dry_dir),
        "word_count": row_count,
        "db_name": bundle["db_name"],
        "db_size_bytes": len(bundle["db_bytes"]),
        "package_count": len(bundle["package_artifacts"]),
        "archived_media_files": total_zip_files,
    }

