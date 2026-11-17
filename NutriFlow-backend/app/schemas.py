from uuid import UUID

from pydantic import BaseModel


class GeneratePlanPdfRequest(BaseModel):
    # A plan id is a uuid; anything else is refused (422) before any lookup.
    plan_id: UUID
    # Older app builds also send `palette`; unknown fields are ignored, and
    # the document always uses the brand palette (app/pdf_palettes.py).
