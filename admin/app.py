from __future__ import annotations

from datetime import datetime
from pathlib import Path
from typing import Any
from urllib.parse import urlparse

import uvicorn
from fastapi import FastAPI, File, HTTPException, Query, Request, UploadFile
from fastapi.responses import FileResponse, JSONResponse
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel, Field

from .config import (
    ADMIN_DIR,
    ADMIN_STATE_PATH,
    BACKUPS_DIR,
    ENV_PATH,
    GORSEL_DIR,
    HOST,
    PORT,
    PROJECT_ROOT,
    RELEASES_BUILD_DIR,
    SES_DIR,
    WORDS_CSV_PATH,
)
from .csv_engine import apply_csv_preview, preview_csv_upload, read_words_csv
from .media_service import (
    MEDIA_STAGING_ROOT,
    apply_media_batch,
    cancel_media_batch,
    get_media_overview,
    stage_media_batch,
)
from .r2_publisher import (
    R2StorageClient,
    prepare_release_plan,
    publish_new_release,
    rollback_to_release,
    test_r2_connection,
    verify_local_dry_run,
)
from .state import get_published_words, load_admin_state
from .validator import evaluate_dataset, is_safe_filename
from .word_service import (
    create_single_word,
    list_words,
    set_word_active_state,
    update_single_word,
)

STATIC_DIR = ADMIN_DIR / "static"

app = FastAPI(
    title="Dillia Admin Paneli",
    description="Sadece localhost üzerinde çalışan Dillia içerik yönetim paneli",
    version="1.0.0",
    docs_url=None,
    redoc_url=None,
)


_ALLOWED_LOCAL_HOSTS = {"127.0.0.1", "::1", "[::1]", "localhost", "testclient", "testserver"}
_MUTATING_METHODS = {"POST", "PUT", "PATCH", "DELETE"}


def _extract_hostname(raw_host_or_url: str, *, is_url: bool) -> str:
    value = raw_host_or_url.strip().lower()
    if not value:
        return ""
    if is_url:
        if value == "null":
            return "null"
        parsed = urlparse(value)
        return (parsed.hostname or "").lower()
    # Host basligi (orn. "127.0.0.1:8765" veya "[::1]:8765")
    if value.startswith("["):
        end = value.find("]")
        return value[1:end] if end != -1 else value
    return value.split(":", 1)[0]


@app.middleware("http")
async def localhost_and_csrf_guard(request: Request, call_next):
    """
    1. Yalnizca localhost istemcilerine izin verir.
    2. Host basligi kontroluyle DNS-rebinding saldirilarini engeller.
    3. Yazma isteklerinde (POST/PUT/PATCH/DELETE) Origin, Referer ve
       Sec-Fetch-Site basliklarini dogrulayarak tarayici uzerinden CSRF engeller.
    """
    client_host = (request.client.host if request.client else "").lower()
    if client_host and client_host not in _ALLOWED_LOCAL_HOSTS:
        return JSONResponse(
            status_code=403,
            content={"detail": "Bu panel yalnızca kendi bilgisayarınızda (localhost) çalışır."},
        )

    host_header = request.headers.get("host", "")
    if host_header:
        req_hostname = _extract_hostname(host_header, is_url=False)
        if req_hostname not in _ALLOWED_LOCAL_HOSTS:
            return JSONResponse(
                status_code=403,
                content={"detail": "Geçersiz Host başlığı (DNS-rebinding koruması)."},
            )

    if request.method.upper() in _MUTATING_METHODS:
        sec_fetch_site = request.headers.get("sec-fetch-site", "").strip().lower()
        if sec_fetch_site == "cross-site":
            return JSONResponse(
                status_code=403,
                content={"detail": "Siteler arası istek reddedildi (CSRF koruması)."},
            )

        origin = request.headers.get("origin", "").strip()
        if origin:
            origin_host = _extract_hostname(origin, is_url=True)
            if origin_host not in _ALLOWED_LOCAL_HOSTS:
                return JSONResponse(
                    status_code=403,
                    content={"detail": "Geçersiz Origin başlığı (CSRF koruması)."},
                )
        else:
            referer = request.headers.get("referer", "").strip()
            if referer:
                referer_host = _extract_hostname(referer, is_url=True)
                if referer_host not in _ALLOWED_LOCAL_HOSTS:
                    return JSONResponse(
                        status_code=403,
                        content={"detail": "Geçersiz Referer başlığı (CSRF koruması)."},
                    )

    response = await call_next(request)
    response.headers["X-Frame-Options"] = "DENY"
    response.headers["X-Content-Type-Options"] = "nosniff"
    if request.url.path.startswith("/api/"):
        response.headers["Cache-Control"] = "no-store"
    return response


class ApplyPreviewRequest(BaseModel):
    preview_token: str
    allow_skip_invalid: bool = False


class WordUpsertRequest(BaseModel):
    id: str | None = None
    en: str = ""
    tr: str = ""
    pos: str = ""
    gorsel_tip: str = ""
    gorsel: str = ""
    kategori: str = ""
    seviye: str = ""
    ornek_en: str = ""
    ornek_tr: str = ""
    ornek_form: str = ""
    alt_siralar: str = ""
    ses_kelime: str = ""
    ses_ornek: str = ""
    aktif: str = "1"


class ToggleActiveRequest(BaseModel):
    is_active: bool


class MediaAssignmentItem(BaseModel):
    file_id: str
    word_ids: list[str] = Field(default_factory=list)
    target_field: str | None = None


class ApplyMediaRequest(BaseModel):
    batch_id: str
    assignments: list[MediaAssignmentItem]


class CancelMediaRequest(BaseModel):
    batch_id: str


class ExecutePublishRequest(BaseModel):
    confirmed: bool = False
    note: str = ""


class RollbackPublishRequest(BaseModel):
    confirmed: bool = False
    target_version: int


def _get_paths() -> tuple[Path, Path, Path, Path, Path]:
    csv_path: Path = getattr(app.state, "words_csv_path", WORDS_CSV_PATH)
    ses_dir: Path = getattr(app.state, "ses_dir", SES_DIR)
    gorsel_dir: Path = getattr(app.state, "gorsel_dir", GORSEL_DIR)
    backups_dir: Path = getattr(app.state, "backups_dir", BACKUPS_DIR)
    state_path: Path = getattr(app.state, "state_path", ADMIN_STATE_PATH)
    return csv_path, ses_dir, gorsel_dir, backups_dir, state_path


def _get_staging_root() -> Path:
    return getattr(app.state, "media_staging_root", MEDIA_STAGING_ROOT)


def _get_publish_deps() -> tuple[Path, Path, R2StorageClient | None]:
    env_path: Path = getattr(app.state, "env_path", ENV_PATH)
    builds_root: Path = getattr(app.state, "releases_build_dir", RELEASES_BUILD_DIR)
    storage: R2StorageClient | None = getattr(app.state, "r2_storage", None)
    return env_path, builds_root, storage


def _list_recent_backups(backups_dir: Path, limit: int = 10) -> list[dict[str, Any]]:
    if not backups_dir.exists():
        return []
    files = sorted(
        backups_dir.glob("words_*.csv"),
        key=lambda p: p.stat().st_mtime,
        reverse=True,
    )[:limit]
    result = []
    for f in files:
        st = f.stat()
        dt_str = datetime.fromtimestamp(st.st_mtime).strftime("%d.%m.%Y %H:%M:%S")
        result.append(
            {
                "name": f.name,
                "size_kb": round(st.st_size / 1024, 1),
                "created_at": dt_str,
            }
        )
    return result


# --- AŞAMA 2: KELİMELER LİSTESİ, FİLTRELEME VE DÜZENLEME ---

@app.get("/api/words")
def api_list_words(
    q: str = Query(default=""),
    seviye: str = Query(default=""),
    kategori: str = Query(default=""),
    durum: str = Query(default=""),
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=50, ge=1, le=200),
) -> dict[str, Any]:
    csv_path, ses_dir, gorsel_dir, _, state_path = _get_paths()
    published_words = get_published_words(state_path)
    return list_words(
        q=q,
        seviye=seviye,
        kategori=kategori,
        durum=durum,
        page=page,
        page_size=page_size,
        csv_path=csv_path,
        ses_dir=ses_dir,
        gorsel_dir=gorsel_dir,
        published_words=published_words,
    )


@app.post("/api/words")
def api_create_word(req: WordUpsertRequest) -> dict[str, Any]:
    csv_path, ses_dir, gorsel_dir, backups_dir, state_path = _get_paths()
    published_words = get_published_words(state_path)
    try:
        return create_single_word(
            payload=req.model_dump(),
            csv_path=csv_path,
            backups_dir=backups_dir,
            ses_dir=ses_dir,
            gorsel_dir=gorsel_dir,
            published_words=published_words,
        )
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc


@app.put("/api/words/{word_id}")
def api_update_word(word_id: str, req: WordUpsertRequest) -> dict[str, Any]:
    csv_path, ses_dir, gorsel_dir, backups_dir, state_path = _get_paths()
    published_words = get_published_words(state_path)
    try:
        return update_single_word(
            word_id=word_id,
            payload=req.model_dump(),
            csv_path=csv_path,
            backups_dir=backups_dir,
            ses_dir=ses_dir,
            gorsel_dir=gorsel_dir,
            published_words=published_words,
        )
    except LookupError as exc:
        raise HTTPException(status_code=404, detail=str(exc)) from exc
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc


@app.patch("/api/words/{word_id}/active")
def api_toggle_word_active(word_id: str, req: ToggleActiveRequest) -> dict[str, Any]:
    csv_path, ses_dir, gorsel_dir, backups_dir, state_path = _get_paths()
    published_words = get_published_words(state_path)
    try:
        return set_word_active_state(
            word_id=word_id,
            is_active=req.is_active,
            csv_path=csv_path,
            backups_dir=backups_dir,
            ses_dir=ses_dir,
            gorsel_dir=gorsel_dir,
            published_words=published_words,
        )
    except LookupError as exc:
        raise HTTPException(status_code=404, detail=str(exc)) from exc


@app.get("/api/media/ses/{filename}")
def api_serve_audio(filename: str):
    _, ses_dir, _, _, _ = _get_paths()
    if not is_safe_filename(filename):
        raise HTTPException(status_code=400, detail="Geçersiz dosya adı.")
    target = ses_dir / filename
    if not target.is_file():
        raise HTTPException(status_code=404, detail="Ses dosyası bulunamadı.")
    return FileResponse(path=target)


@app.get("/api/media/gorsel/{filename}")
def api_serve_image(filename: str):
    _, _, gorsel_dir, _, _ = _get_paths()
    if not is_safe_filename(filename):
        raise HTTPException(status_code=400, detail="Geçersiz dosya adı.")
    target = gorsel_dir / filename
    if not target.is_file():
        raise HTTPException(status_code=404, detail="Görsel dosyası bulunamadı.")
    return FileResponse(path=target)


# --- AŞAMA 3: TOPLU MEDYA YÜKLEME VE EŞLEŞTİRME ---

@app.get("/api/media/overview")
def api_media_overview() -> dict[str, Any]:
    csv_path, ses_dir, gorsel_dir, _, _ = _get_paths()
    return get_media_overview(csv_path=csv_path, ses_dir=ses_dir, gorsel_dir=gorsel_dir)


@app.post("/api/media/preview")
async def api_media_preview(files: list[UploadFile] = File(...)) -> dict[str, Any]:
    csv_path, ses_dir, gorsel_dir, _, _ = _get_paths()
    staging_root = _get_staging_root()

    payload_files: list[tuple[str, bytes]] = []
    for f in files:
        content = await f.read()
        payload_files.append((f.filename or "", content))

    try:
        return stage_media_batch(
            files=payload_files,
            csv_path=csv_path,
            ses_dir=ses_dir,
            gorsel_dir=gorsel_dir,
            staging_root=staging_root,
        )
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc


@app.post("/api/media/apply")
def api_media_apply(req: ApplyMediaRequest) -> dict[str, Any]:
    csv_path, ses_dir, gorsel_dir, backups_dir, _ = _get_paths()
    staging_root = _get_staging_root()

    try:
        return apply_media_batch(
            batch_id=req.batch_id,
            assignments=[a.model_dump() for a in req.assignments],
            csv_path=csv_path,
            backups_dir=backups_dir,
            ses_dir=ses_dir,
            gorsel_dir=gorsel_dir,
            staging_root=staging_root,
        )
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc


@app.post("/api/media/cancel")
def api_media_cancel(req: CancelMediaRequest) -> dict[str, Any]:
    cancel_media_batch(req.batch_id, staging_root=_get_staging_root())
    return {"cancelled": True}


# --- AŞAMA 4: R2 YAYINLAMA, ÖZET VE ÖNCEKİ SÜRÜME DÖNME ---

@app.get("/api/publish/plan")
def api_publish_plan() -> dict[str, Any]:
    csv_path, ses_dir, gorsel_dir, _, state_path = _get_paths()
    env_path, _, storage = _get_publish_deps()
    return prepare_release_plan(
        csv_path=csv_path,
        ses_dir=ses_dir,
        gorsel_dir=gorsel_dir,
        state_path=state_path,
        env_path=env_path,
        storage=storage,
    )


@app.post("/api/publish/test-r2")
def api_publish_test_r2() -> dict[str, Any]:
    env_path, _, storage = _get_publish_deps()
    try:
        return test_r2_connection(storage=storage, env_path=env_path)
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc


@app.post("/api/publish/dry-run")
def api_publish_dry_run() -> dict[str, Any]:
    csv_path, ses_dir, gorsel_dir, _, state_path = _get_paths()
    _, builds_root, _ = _get_publish_deps()
    try:
        return verify_local_dry_run(
            csv_path=csv_path,
            ses_dir=ses_dir,
            gorsel_dir=gorsel_dir,
            state_path=state_path,
            builds_root=builds_root,
        )
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc


@app.post("/api/publish/execute")
def api_publish_execute(req: ExecutePublishRequest) -> dict[str, Any]:
    if not req.confirmed:
        raise HTTPException(status_code=400, detail="Yayınlamak için açık onay gereklidir.")
    csv_path, ses_dir, gorsel_dir, _, state_path = _get_paths()
    env_path, builds_root, storage = _get_publish_deps()
    try:
        return publish_new_release(
            note=req.note,
            storage=storage,
            csv_path=csv_path,
            ses_dir=ses_dir,
            gorsel_dir=gorsel_dir,
            state_path=state_path,
            builds_root=builds_root,
            env_path=env_path,
        )
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc


@app.post("/api/publish/rollback")
def api_publish_rollback(req: RollbackPublishRequest) -> dict[str, Any]:
    if not req.confirmed:
        raise HTTPException(status_code=400, detail="Geri dönüş için açık onay gereklidir.")
    _, _, _, _, state_path = _get_paths()
    env_path, builds_root, storage = _get_publish_deps()
    try:
        return rollback_to_release(
            target_version=req.target_version,
            storage=storage,
            state_path=state_path,
            builds_root=builds_root,
            env_path=env_path,
        )
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc


# --- AŞAMA 1: CSV DOĞRULAMA ÖZETİ VE YÜKLEME ---

@app.get("/api/validation-summary")
def api_validation_summary() -> dict[str, Any]:
    csv_path, ses_dir, gorsel_dir, backups_dir, state_path = _get_paths()

    rows = read_words_csv(csv_path)
    admin_state = load_admin_state(state_path)
    published_words = admin_state.get("published_words", {})

    report = evaluate_dataset(
        rows,
        ses_dir=ses_dir,
        gorsel_dir=gorsel_dir,
        published_words=published_words,
    )

    flagged_items: list[dict[str, Any]] = []
    for item in report["items"]:
        if (
            item["errors"]
            or item["warnings"]
            or not item["media"]["audio_complete"]
            or not item["is_active"]
        ):
            flagged_items.append(
                {
                    "line_no": item["line_no"],
                    "id": item["row"]["id"],
                    "en": item["row"]["en"],
                    "tr": item["row"]["tr"],
                    "pos": item["row"]["pos"],
                    "seviye": item["row"]["seviye"],
                    "kategori": item["row"]["kategori"],
                    "is_active": item["is_active"],
                    "is_published": item["is_published"],
                    "publish_ready": item["publish_ready"],
                    "errors": item["errors"],
                    "warnings": item["warnings"],
                    "missing_audio": item["media"]["missing_audio"],
                }
            )

    return {
        "csv_exists": csv_path.exists(),
        "csv_path": str(csv_path),
        "current_version": admin_state.get("current_version", 0),
        "published_id_count": len(published_words),
        "counts": report["counts"],
        "missing_published_ids": report["missing_published_ids"],
        "flagged_items": flagged_items,
        "recent_backups": _list_recent_backups(backups_dir),
    }


@app.post("/api/csv/preview")
async def api_csv_preview(file: UploadFile = File(...)) -> dict[str, Any]:
    csv_path, ses_dir, gorsel_dir, _, state_path = _get_paths()

    filename = file.filename or "words.csv"
    raw_bytes = await file.read()
    if not raw_bytes:
        raise HTTPException(status_code=400, detail="Seçilen dosya boş.")

    published_words = get_published_words(state_path)
    try:
        return preview_csv_upload(
            raw_bytes=raw_bytes,
            filename=filename,
            csv_path=csv_path,
            ses_dir=ses_dir,
            gorsel_dir=gorsel_dir,
            published_words=published_words,
        )
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc


@app.post("/api/csv/apply")
def api_csv_apply(req: ApplyPreviewRequest) -> dict[str, Any]:
    csv_path, ses_dir, gorsel_dir, backups_dir, state_path = _get_paths()

    published_words = get_published_words(state_path)
    try:
        return apply_csv_preview(
            preview_token=req.preview_token,
            allow_skip_invalid=req.allow_skip_invalid,
            csv_path=csv_path,
            backups_dir=backups_dir,
            ses_dir=ses_dir,
            gorsel_dir=gorsel_dir,
            published_words=published_words,
        )
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc


@app.get("/api/csv/download")
def api_csv_download():
    csv_path, _, _, _, _ = _get_paths()
    if not csv_path.exists():
        raise HTTPException(status_code=404, detail="words.csv dosyası henüz bulunamadı.")
    return FileResponse(
        path=csv_path,
        media_type="text/csv; charset=utf-8",
        filename="words.csv",
    )


FONTS_DIR = PROJECT_ROOT / "assets" / "fonts"
if FONTS_DIR.is_dir():
    app.mount("/fonts", StaticFiles(directory=str(FONTS_DIR)), name="fonts")

app.mount("/static", StaticFiles(directory=str(STATIC_DIR)), name="static")


@app.get("/")
def serve_index():
    return FileResponse(STATIC_DIR / "index.html")


def run_server() -> None:
    uvicorn.run("admin.app:app", host=HOST, port=PORT, reload=False)


if __name__ == "__main__":
    run_server()
