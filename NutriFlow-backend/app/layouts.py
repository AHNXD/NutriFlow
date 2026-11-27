"""PDF design templates (layouts).

A layout is the *shape* of the document — page composition, typography,
how a meal card is drawn. It is deliberately independent of the color
palette in ``app/themes.py``: every layout renders in every theme, so a
plan is described by the pair (layout, theme).

Each id maps 1:1 to a directory under ``templates/layouts/<id>/`` holding
``cover.html``, ``day.html``, ``notes.html`` and ``styles.css``. Adding a
design means adding a directory plus an entry here — nothing else.

Keep in sync with the Dart side — ``nutri_flow/lib/features/pdf_preview/pdf_layout.dart``
— same ids, since the id is stored in ``plans.pdf_layout``.
"""

from __future__ import annotations

LAYOUTS: dict[str, dict[str, str]] = {
    # The app's own design system ("Fresh Ink"): forest cover, lime
    # numerals, macro colours. Carries its own fixed palette — it ignores
    # the plan's theme, since its colours are the brand.
    "fresh_ink": {
        "label": "حبر طازج",
        "description": "هوية التطبيق: غلاف أخضر داكن، أرقام بارزة، وألوان الماكروز",
    },
    "aurora": {
        "label": "أورورا",
        "description": "تدرّجات لونية ناعمة وبطاقات مستديرة — أسلوب حديث ومشرق",
    },
    "editorial": {
        # White full-bleed pages (layouts.py "white_pages"): the cover. The
        # app footer there drops its white backing's padding, so it starts
        # on the margin token as on the content pages (page_geometry.css).
        "white_pages": "cover",
        "label": "مجلة",
        "description": "طباعة جريئة وخطوط فاصلة رفيعة بأسلوب المجلات الراقية",
    },
    "minimal": {
        "white_pages": "cover closing",
        "label": "بسيط",
        "description": "مساحات بيضاء واسعة وتفاصيل هادئة — مثالي للطباعة",
    },
    "bloom": {
        # Paints the entire sheet, margins included, in the theme's --soft.
        # It has to be a @page background (base.html injects it as a literal
        # colour, since custom properties do not reach the page context in
        # WeasyPrint) — a background on body or .page stops at the box and
        # leaves the page margins white.
        "paper": "soft",
        "label": "ناعم",
        "description": "ألوان باستيل وأشكال دائرية دافئة بروح العافية",
    },
    "noir": {
        "label": "ليلي",
        "description": "غلاف داكن فاخر مع لمسات لونية وإطار أنيق",
    },
}

DEFAULT_LAYOUT = "aurora"


def get_layout(layout_id: str | None) -> dict[str, str]:
    resolved = layout_id if layout_id in LAYOUTS else DEFAULT_LAYOUT
    return {"id": resolved, **LAYOUTS[resolved]}
