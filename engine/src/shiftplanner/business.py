"""A business's own data as the app stores it, and the scenario built from it.

The app keeps each business in PocketBase: its settings (the scenario JSON
without employees) on the business record, and one record per staff member.
It sends both to the engine with each call. This module turns that shape into
a validated Scenario, and serves the bundled beach club in the same shape so
the app can seed a new business with it.
"""
from __future__ import annotations

import copy
import json
from functools import lru_cache
from pathlib import Path
from typing import Any

from .scenario import Scenario, scenario_from_dict

SAMPLE_PATH = Path(__file__).parent / "data" / "beach_club.json"


@lru_cache(maxsize=1)
def _sample_raw() -> dict[str, Any]:
    with SAMPLE_PATH.open(encoding="utf-8") as f:
        return json.load(f)


def employee_to_app(e: dict[str, Any]) -> dict[str, Any]:
    """Scenario employee entry -> the app's staff record fields."""
    return {
        "sample_id": e["id"],
        "display_name": e["name"],
        "role": e["role"],
        "positions": list(e["positions"]),
        "primary": e.get("primary") or "",
        "experience": int(e["experience"]),
        "is_key": bool(e.get("is_key", False)),
        "planned": bool(e.get("planned", True)),
        "tags": list(e.get("tags", [])),
        "active": True,
    }


def employee_from_app(e: dict[str, Any]) -> dict[str, Any]:
    """The app's staff record -> scenario employee entry (id = record id)."""
    return {
        "id": str(e["id"]),
        "name": str(e["display_name"]),
        "role": str(e.get("role") or "STAFF"),
        "positions": list(e.get("positions") or []),
        "primary": e.get("primary") or None,
        "experience": int(e.get("experience") or 1),
        "is_key": bool(e.get("is_key", False)),
        "planned": bool(e.get("planned", True)),
        "tags": list(e.get("tags") or []),
    }


def sample_data() -> dict[str, Any]:
    """The bundled beach club as the app stores it: settings + staff."""
    raw = copy.deepcopy(_sample_raw())
    employees = raw.pop("employees")
    return {"settings": raw, "employees": [employee_to_app(e) for e in employees]}


def scenario_from_data(settings: dict[str, Any] | None,
                       employees: list[dict[str, Any]] | None) -> Scenario:
    """Scenario from a business's settings and staff records.

    Top-level settings keys override the bundled sample, so a business that
    stored only part of the settings still gets complete defaults. Inactive
    staff are left out. Missing staff falls back to the sample's.
    Raises ScenarioError (a ValueError) when the result is inconsistent.
    """
    raw = copy.deepcopy(_sample_raw())
    if settings:
        raw.update({k: copy.deepcopy(v) for k, v in settings.items() if k != "employees"})
    if employees is not None:
        raw["employees"] = [employee_from_app(e) for e in employees if e.get("active", True)]
    return scenario_from_dict(raw)
