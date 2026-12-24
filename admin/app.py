from __future__ import annotations

from datetime import datetime
from pathlib import Path
from typing import Any

import uvicorn
from fastapi import FastAPI, File, HTTPException, Query, Request, UploadFile
from fastapi.responses import FileResponse, JSONResponse
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel

from .config import (
    ADMIN_DIR,
    ADMIN_STATE_PATH,
    BACKUPS_DIR,
    GORSEL_DIR,
    HOST,
    PORT,
    SES_DIR,
    WORDS_CSV_PATH,
)
from .csv_engine import apply_csv_preview, preview_csv_upload, read_words_csv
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
    version="0.2.0",
    docs_url=None,
    redoc_url=None,
)


@app.middleware("http")
async def localhost_only_guard(request: Request, call_next):
    """Panel yalnızca bu bilgisayardan (localhost) erişilebilir."""
    client_host = request.client.host if request.client else ""
    allowed_hosts = {"127.0.0.1", "::1", "localhost", "testclient"}
    if client_host and client_host not in allowed_hosts:
        return JSONResponse(
            status_code=403,
            content={"detail": "Bu panel yalnızca kendi bilgisayarınızda (localhost) çalışır."},
        )
    return await call_next(request)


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


def _get_paths() -> tuple[Path, Path, Path, Path, Path]:
    csv_path: Path = getattr(app.state, "words_csv_path", WORDS_CSV_PATH)
    ses_dir: Path = getattr(app.state, "ses_dir", SES_DIR)
    gorsel_dir: Path = getattr(app.state, "gorsel_dir", GORSEL_DIR)
    backups_dir: Path = getattr(app.state, "backups_dir", BACKUPS_DIR)
    state_path: Path = getattr(app.state, "state_path", ADMIN_STATE_PATH)
    return csv_path, ses_dir, gorsel_dir, backups_dir, state_path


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
    """Tabloda ses dinleme düğmesi için yerel ses dosyasını güvenli şekilde sunar."""
    _, ses_dir, _, _, _ = _get_paths()
    if not is_safe_filename(filename):
        raise HTTPException(status_code=400, detail="Geçersiz dosya adı.")
    target = ses_dir / filename
    if not target.is_file():
        raise HTTPException(status_code=404, detail="Ses dosyası bulunamadı.")
    return FileResponse(path=target)


@app.get("/api/media/gorsel/{filename}")
def api_serve_image(filename: str):
    """Tabloda görsel önizlemesi için yerel görsel dosyasını güvenli şekilde sunar."""
    _, _, gorsel_dir, _, _ = _get_paths()
    if not is_safe_filename(filename):
        raise HTTPException(status_code=400, detail="Geçersiz dosya adı.")
    target = gorsel_dir / filename
    if not target.is_file():
        raise HTTPException(status_code=404, detail="Görsel dosyası bulunamadı.")
    return FileResponse(path=target)


# --- AŞAMA 1: CSV DOĞRULAMA ÖZETİ VE YÜKLEME ---

@app.get("/api/validation-summary")
def api_validation_summary() -> dict[str, Any]:
    """Mevcut words.csv dosyasını okur ve tam doğrulama raporunu döndürür."""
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


app.mount("/static", StaticFiles(directory=str(STATIC_DIR)), name="static")


@app.get("/")
def serve_index():
    return FileResponse(STATIC_DIR / "index.html")


def run_server() -> None:
    uvicorn.run("admin.app:app", host=HOST, port=PORT, reload=False)


if __name__ == "__main__":
    run_server()
