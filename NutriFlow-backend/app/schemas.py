from typing import Literal

from pydantic import BaseModel


class GeneratePlanPdfRequest(BaseModel):
    plan_id: str
    # The app's colour identity for the Fresh Ink design (app/pdf_palettes.py).
    # Optional and additive: older clients omit it and get the default.
    palette: Literal["ocean", "sunset", "midnight"] | None = None
