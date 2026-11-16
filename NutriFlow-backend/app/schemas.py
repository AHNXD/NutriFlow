from pydantic import BaseModel


class GeneratePlanPdfRequest(BaseModel):
    plan_id: str
    # Older app builds also send `palette`; unknown fields are ignored, and
    # the document always uses the brand palette (app/pdf_palettes.py).
