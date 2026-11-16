"""The PDF context carries the plan's patient record when it has one."""

import asyncio
from datetime import date

from fake_rest import FakeRest

from app import plan_repository
from app.pdf_renderer import _patient_view

PLAN = {"id": "p1", "patient_name": "سارة", "dietitian_name": "د", "patient_id": "pt1"}
PATIENT = {"id": "pt1", "full_name": "سارة", "birth_date": "1990-06-15", "height_cm": 165, "goal": "lose"}


def test_context_includes_the_linked_patient(monkeypatch):
    FakeRest({"plans": [PLAN], "patients": [PATIENT]}).install(monkeypatch)
    ctx = asyncio.run(plan_repository.get_plan_pdf_context("p1"))
    assert ctx["patient"]["full_name"] == "سارة"


def test_a_database_without_the_patients_table_still_exports(monkeypatch):
    FakeRest({"plans": [PLAN]}, missing=("patients",)).install(monkeypatch)
    ctx = asyncio.run(plan_repository.get_plan_pdf_context("p1"))
    assert ctx["patient"] is None


def test_patient_facts_line():
    view = _patient_view(PATIENT, today=date(2026, 11, 14))
    assert view == {"facts": ["36 سنة", "165 سم", "نزول الوزن"]}
    assert _patient_view(None) is None
    assert _patient_view({"full_name": "x"}) == {"facts": []}
