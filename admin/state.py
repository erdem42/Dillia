from __future__ import annotations

import json
from pathlib import Path
from typing import Any

from .config import ADMIN_STATE_PATH


def _default_state() -> dict[str, Any]:
    return {
        "current_version": 0,
        "published_words": {},  # {"w0001": {"en": "coffee", "first_version": 1}}
        "releases": [],
    }


def load_admin_state(state_path: Path = ADMIN_STATE_PATH) -> dict[str, Any]:
    if not state_path.exists():
        return _default_state()
    try:
        raw = state_path.read_text(encoding="utf-8")
        data = json.loads(raw)
        if not isinstance(data, dict):
            return _default_state()
        state = _default_state()
        state.update(data)
        if not isinstance(state.get("published_words"), dict):
            state["published_words"] = {}
        if not isinstance(state.get("releases"), list):
            state["releases"] = []
        return state
    except Exception:
        return _default_state()


def save_admin_state(state: dict[str, Any], state_path: Path = ADMIN_STATE_PATH) -> None:
    state_path.parent.mkdir(parents=True, exist_ok=True)
    tmp_path = state_path.with_suffix(".json.tmp")
    tmp_path.write_text(
        json.dumps(state, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    tmp_path.replace(state_path)


def get_published_words(state_path: Path = ADMIN_STATE_PATH) -> dict[str, dict[str, Any]]:
    state = load_admin_state(state_path)
    return state.get("published_words", {})
