"""The PDF page geometry shared by every layout: one margin token and the
fixed boxes built on it (item 6).

Every page of every design keeps everything that reads as content (text,
the clinic logo, food photos, cards, the running header, the footer row
and the page number) at least PAGE_MARGIN_MM from each edge of the A4
sheet. Only backgrounds and purely decorative shapes may bleed.

How the token reaches the pages (templates/page_geometry.css, rendered
with these values and included last by base.html):

- content pages (`.page.numbered`, `@page content`): the @page margins.
  The top margin holds the running header (HEADER_HEIGHT_MM, starting at
  the token) and a gap; the bottom one the footer row (FOOTER_ROW_MM,
  ending at the token) and a gap. var() does not reach @page in
  WeasyPrint, so these are written as literal millimetres;
- full-bleed pages (covers and closings, `@page` margin 0, so their
  backgrounds reach the edge): padding on the page box, from the CSS
  variables --nf-margin and --nf-cover-bottom;
- in-page use: the --nf-* variables (page_css_vars).

`.page.numbered`'s min-height must equal the content page's usable height
(CONTENT_HEIGHT_MM): a page box taller than its page makes WeasyPrint drop
the rest of the document without a word (tests/test_pdf_geometry.py).
"""

from __future__ import annotations

A4_WIDTH_MM = 210
A4_HEIGHT_MM = 297

# The one margin token: the distance from every sheet edge to content.
PAGE_MARGIN_MM = 15

# The running header on content pages: the shared logo box (LOGO_BOX_MM,
# 14mm high) and the layout's header row, with its rule, in this band.
HEADER_HEIGHT_MM = 16
HEADER_GAP_MM = 4

# The footer row (the app footer pill: the 6.4mm lockup with the brand's
# 1.6mm clear space above and below, the page number, Fresh Ink's clinic
# footer) ends at the token; the page content stops a gap above it.
FOOTER_ROW_MM = 9.6
FOOTER_GAP_MM = 3.4

CONTENT_TOP_MM = round(PAGE_MARGIN_MM + HEADER_HEIGHT_MM + HEADER_GAP_MM, 2)
CONTENT_BOTTOM_MM = round(PAGE_MARGIN_MM + FOOTER_ROW_MM + FOOTER_GAP_MM, 2)
CONTENT_HEIGHT_MM = round(A4_HEIGHT_MM - CONTENT_TOP_MM - CONTENT_BOTTOM_MM, 2)
CONTENT_WIDTH_MM = A4_WIDTH_MM - 2 * PAGE_MARGIN_MM

# The clinic logo: one fixed box, the logo centred in it and fitted
# (contain: never stretched, never cropped) whatever its aspect ratio.
# The header box is on every content page; the cover may use the larger
# one. A tile (a white backing on a dark band) insets the logo by the pad.
LOGO_BOX_MM = (30, 14)
COVER_LOGO_BOX_MM = (48, 24)
LOGO_TILE_PAD_MM = 1.6

# A meal photo: the same box everywhere, cropped to fill it (cover,
# centred), rounded, with a hairline border.
PHOTO_BOX_MM = (32, 24)
PHOTO_RADIUS_MM = 2.5
PHOTO_BORDER_MM = 0.3

# The faint logo printed under every content page (continuation sheets
# too): the page's background, so cards and photos cover it; centred on
# the sheet and fitted in this box, in grey at this strength
# (pdf_renderer._stamp_uri).
WATERMARK_BOX_MM = (90, 90)
WATERMARK_OPACITY = 0.05

# The running header prints the patient's whole name: on one line up to
# HEADER_NAME_LINE_CHARS characters, else smaller, on up to two lines
# (nf-head-name--long). Only a name past HEADER_NAME_CHARS is shortened,
# at a word boundary, with an ellipsis (pdf_renderer.header_name); the
# cover prints it whole.
HEADER_NAME_CHARS = 80
HEADER_NAME_LINE_CHARS = 32

# The running header's patient block: one fixed width (its gaps to the
# logo box and to the page title included), the same on every page.
HEADER_PATIENT_MM = 62
HEADER_PATIENT_GAP_MM = 5


def _mm(value: float) -> str:
    return f"{value:g}mm"


def stamp_position(size: tuple[float, float]) -> tuple[float, float]:
    """Where a content page's background image of [size] (mm) goes so that
    its centre is the sheet's centre: its offset from the page area's
    top-left corner (WeasyPrint places a page background in the page area,
    inside the margins)."""
    width, height = size
    return (
        round((A4_WIDTH_MM - width) / 2 - PAGE_MARGIN_MM, 2),
        round((A4_HEIGHT_MM - height) / 2 - CONTENT_TOP_MM, 2),
    )


def fit(ratio: float | None, box: tuple[float, float]) -> tuple[float, float] | None:
    """The size, in mm, of an image of aspect [ratio] (width / height)
    fitted inside [box] (contain): as large as fits, never stretched.
    None when the ratio is unknown."""
    if not ratio or ratio <= 0:
        return None
    width, height = box
    if ratio >= width / height:
        return round(width, 2), round(width / ratio, 2)
    return round(height * ratio, 2), round(height, 2)


def geometry() -> dict:
    """The values templates/page_geometry.css and the macros use (the
    Jinja global `nf`), as CSS lengths where they are lengths."""
    logo_w, logo_h = LOGO_BOX_MM
    cover_w, cover_h = COVER_LOGO_BOX_MM
    photo_w, photo_h = PHOTO_BOX_MM
    return {
        "margin": _mm(PAGE_MARGIN_MM),
        "content_top": _mm(CONTENT_TOP_MM),
        "content_bottom": _mm(CONTENT_BOTTOM_MM),
        "content_height": _mm(CONTENT_HEIGHT_MM),
        "content_width": _mm(CONTENT_WIDTH_MM),
        "header_height": _mm(HEADER_HEIGHT_MM),
        "header_gap": _mm(HEADER_GAP_MM),
        "footer_row": _mm(FOOTER_ROW_MM),
        "footer_gap": _mm(FOOTER_GAP_MM),
        "logo_w": _mm(logo_w),
        "logo_h": _mm(logo_h),
        "cover_logo_w": _mm(cover_w),
        "cover_logo_h": _mm(cover_h),
        "tile_pad": _mm(LOGO_TILE_PAD_MM),
        "photo_w": _mm(photo_w),
        "photo_h": _mm(photo_h),
        "photo_radius": _mm(PHOTO_RADIUS_MM),
        "photo_border": _mm(PHOTO_BORDER_MM),
        "patient_w": _mm(HEADER_PATIENT_MM),
        "patient_gap": _mm(HEADER_PATIENT_GAP_MM),
        # The logo boxes in mm (numbers), for nf_fit.
        "boxes": {
            "header": LOGO_BOX_MM,
            "cover": COVER_LOGO_BOX_MM,
            "header_tile": (logo_w - 2 * LOGO_TILE_PAD_MM, logo_h - 2 * LOGO_TILE_PAD_MM),
            "cover_tile": (cover_w - 2 * LOGO_TILE_PAD_MM, cover_h - 2 * LOGO_TILE_PAD_MM),
            "watermark": WATERMARK_BOX_MM,
        },
    }
