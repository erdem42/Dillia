from __future__ import annotations

from pathlib import Path

ADMIN_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = ADMIN_DIR.parent

CONTENT_SRC_DIR = PROJECT_ROOT / "content_src"
WORDS_CSV_PATH = CONTENT_SRC_DIR / "words.csv"
SES_DIR = CONTENT_SRC_DIR / "ses"
GORSEL_DIR = CONTENT_SRC_DIR / "gorsel"
BACKUPS_DIR = CONTENT_SRC_DIR / "backups"

ADMIN_DATA_DIR = ADMIN_DIR / "data"
ADMIN_STATE_PATH = ADMIN_DATA_DIR / "admin_state.json"
RELEASES_BUILD_DIR = ADMIN_DATA_DIR / "releases"

ENV_PATH = PROJECT_ROOT / ".env"

# words.csv standart sütun sırası (15 sütun; son sütun aktif=1/0)
CSV_HEADERS: list[str] = [
    "id",
    "en",
    "tr",
    "pos",
    "gorsel_tip",
    "gorsel",
    "kategori",
    "seviye",
    "ornek_en",
    "ornek_tr",
    "ornek_form",
    "alt_siralar",
    "ses_kelime",
    "ses_ornek",
    "aktif",
]

# content.db (Drift Words tablosu) içine giren 14 sütun
DRIFT_DB_COLUMNS: list[str] = CSV_HEADERS[:-1]

VALID_GORSEL_TIPLERI: set[str] = {"emoji", "renk", "yazi", "dosya"}
VALID_CEFR_LEVELS: list[str] = ["A1", "A2", "B1", "B2", "C1", "C2"]

HOST = "127.0.0.1"
PORT = 8765
