"""Dev-only: the PDF review samples in docs/pdf-samples/.

Every design (app/layouts.py) is rendered in four cases (CASES) through the
real renderer (app.pdf_renderer.render_plan_pdf) from the offline sample
plan (tools/sample_context.py, images as data: URIs, which the fetch
policy allows). Each case is a PDF plus one PNG per page, on white:

    docs/pdf-samples/<layout>/<case>.pdf
    docs/pdf-samples/<layout>/<case>/page-01.png, page-02.png, ...
    docs/pdf-samples/README.md (written from CASES)

Fresh Ink prints in the brand colours only (nutriflow); the other designs
take the five offered colours in turn across the cases, so every colour
is seen in every few designs (theme_for).

    # everything, into docs/pdf-samples/ at the committed resolution
    DYLD_FALLBACK_LIBRARY_PATH=/opt/homebrew/lib .venv/bin/python tools/make_pdf_samples.py

    # full-resolution pages for a close look, same folder layout, the
    # committed folder untouched
    ... tools/make_pdf_samples.py --review-dir /tmp/pdf-review --dpi 150

    # one design or one case (repeatable)
    ... tools/make_pdf_samples.py --layout aurora --case no-logo-single-meal

The data carries no clock (a fixed plan date, no birth date) and the font
subsets get a fixed timestamp (SOURCE_DATE_EPOCH), so a re-run gives
byte-identical PDFs and PNGs and the folder diffs cleanly. Needs the dev
requirements (pypdfium2 rasterizes the pages).
"""

from __future__ import annotations

import argparse
import os
import sys
from collections.abc import Iterator
from contextlib import contextmanager
from dataclasses import dataclass, field
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parent.parent
TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(TOOLS))

from sample_context import sample_context

from app.layouts import LAYOUTS
from app.themes import OFFERED_THEMES

OUT_DIR = ROOT.parent / "docs" / "pdf-samples"

# The committed pages: this resolution, in a 256-colour palette (about
# 40% of a full-colour PNG; photos dither a little): enough to judge
# margins, crops and line breaks, with the whole folder well under 25 MB.
COMMITTED_DPI = 120
PALETTE_COLOURS = 256
# --review-dir without --dpi.
REVIEW_DPI = 150

# WeasyPrint subsets the fonts with fontTools, which stamps each subset's
# `head.modified` with the current time unless SOURCE_DATE_EPOCH is set
# (the reproducible-builds convention): fixed here to the sample plan's
# date (2026-11-20 09:00 UTC), so a re-run gives byte-identical PDFs.
SOURCE_DATE_EPOCH = "1795165200"

# Where the sample logo is "stored" while a case renders (stored_logo): a
# reserved domain (RFC 2606), never fetched.
SAMPLE_LOGO_URL = "https://samples.invalid/storage/v1/object/public/dietitian-logo/sample/logo"

# The design that prints in the brand colours only.
FIXED_LAYOUT = "fresh_ink"
FIXED_THEME = "nutriflow"


@dataclass(frozen=True)
class Case:
    name: str
    summary: str
    options: dict = field(default_factory=dict)
    # The fewest pages the case must print (a long plan must really be long).
    min_pages: int = 1


CASES: tuple[Case, ...] = (
    Case(
        "wide-logo-long-name-long-plan",
        "A wide logo (4:1), a 69-character Arabic patient name in 11 words, a long clinic and dietitian "
        "name; recipes with photos of varied shapes; four days, the last too long for one sheet; the "
        "measurements summary after the cover (eight visits, custom fields, one with a 40-character label).",
        {
            "style": "recipes",
            "logo_shape": "wide",
            "long_names": True,
            "photo_shapes": True,
            "extra_days": ("crowded",),
            "measurements": True,
        },
        min_pages=7,
    ),
    Case(
        "tall-logo-no-images",
        "A tall logo (1:3); mixed style (dish cards and portion lines); no food photos at all.",
        {"style": "mixed", "logo_shape": "tall", "photos": False},
    ),
    Case(
        "square-logo-portions",
        "A square logo on a flat, opaque white background (the renderer knocks it out); mixed style "
        "with photos of varied shapes, plus a day of portion lines only.",
        {"style": "mixed", "logo_shape": "square-flat", "photo_shapes": True, "extra_days": ("portions",)},
    ),
    Case(
        "no-logo-single-meal",
        "No logo (each design's no-logo treatment); recipes with photos; a day with a single meal; no "
        "support contact set (the app footer prints the logo and name only).",
        {"style": "recipes", "with_logo": False, "days": 2, "extra_days": ("single",), "support_contact": False},
    ),
)


def theme_for(layout: str, case: Case) -> str:
    """The colour [layout] prints [case] in: Fresh Ink always the brand's;
    the others rotate through OFFERED_THEMES, shifted per design."""
    if layout == FIXED_LAYOUT:
        return FIXED_THEME
    others = [lid for lid in LAYOUTS if lid != FIXED_LAYOUT]
    index = others.index(layout) + CASES.index(case)
    return OFFERED_THEMES[index % len(OFFERED_THEMES)]


def jobs(layouts: list[str] | None = None, names: list[str] | None = None) -> list[tuple[str, Case]]:
    """(layout, case) for every sample, in order: every design in
    [layouts] (default all) times every case named in [names] (default
    all)."""
    return [(lid, c) for lid in layouts or list(LAYOUTS) for c in CASES if not names or c.name in names]


def case_context(layout: str, case: Case) -> dict:
    """The sample plan of [case] in [layout] and its colour."""
    return sample_context(layout, theme_for(layout, case), **case.options)


@contextmanager
def stored_logo(data_uri: str) -> Iterator[str]:
    """Serves the sample logo [data_uri] as a stored logo, for as long as
    the block runs; yields its URL.

    In production a logo is a file in storage, which app.logo_image fetches
    and prepares (downsized, a flat background knocked out) before the
    renderer uses it; a data: URI would skip that step, so the square logo
    on flat white would print as it was uploaded. Here the storage fetch
    alone is replaced: app.logo_image's own code prepares the logo, as for
    a real export.
    """
    import app.logo_image as logo_image
    from app.fetch_policy import decode_data_image

    raw, mime = decode_data_image(data_uri)
    url = f"{SAMPLE_LOGO_URL}.{mime.split('/')[1]}"
    allowed, fetch = logo_image.allowed_image_url, logo_image.fetch_image
    with (
        mock.patch.object(logo_image, "allowed_image_url", lambda u: u == url or allowed(u)),
        mock.patch.object(logo_image, "fetch_image", lambda u, *a, **k: (raw, mime) if u == url else fetch(u, *a, **k)),
    ):
        logo_image._fetch_transparent_logo.cache_clear()
        try:
            # Prepared here once (and cached for the renderer), so a failure
            # stops the tool instead of printing a sample without its logo.
            if not logo_image.transparent_logo_uri(url).startswith("data:image/png;base64,"):
                raise SystemExit("the sample logo could not be prepared")
            yield url
        finally:
            logo_image._fetch_transparent_logo.cache_clear()


def render_case(layout: str, case: Case) -> bytes:
    """[case] in [layout] as PDF bytes, through the service's renderer, with
    the logo prepared as a stored one is (stored_logo)."""
    from app.pdf_renderer import render_plan_pdf

    ctx = case_context(layout, case)
    logo = ctx["dietitian"].get("logo_url")
    if not logo:
        return render_plan_pdf(ctx)
    with stored_logo(logo) as url:
        ctx["dietitian"]["logo_url"] = url
        return render_plan_pdf(ctx)


def page_width_px(dpi: int) -> int:
    """An A4 page's width (210 mm) in pixels at [dpi]."""
    return round(210 / 25.4 * dpi)


def write_case(out: Path, layout: str, case: Case, dpi: int, png: bool = True, palette: bool = False) -> int:
    """Renders [case] in [layout] into [out]; returns its page count. The
    page images are full colour, or in a PALETTE_COLOURS palette when
    [palette] (the committed samples)."""
    import pypdfium2 as pdfium
    from PIL import Image
    from rasterize import page_image

    pdf = render_case(layout, case)
    folder = out / layout
    folder.mkdir(parents=True, exist_ok=True)
    (folder / f"{case.name}.pdf").write_bytes(pdf)

    doc = pdfium.PdfDocument(pdf)
    try:
        count = len(doc)
        if count < case.min_pages:
            raise SystemExit(f"{layout}/{case.name}: {count} pages, the case needs at least {case.min_pages}")
        if png:
            pages = folder / case.name
            pages.mkdir(exist_ok=True)
            for old in pages.glob("page-*.png"):
                old.unlink()
            for i in range(count):
                img = page_image(doc, i, page_width_px(dpi))
                if palette:
                    img = img.quantize(PALETTE_COLOURS, method=Image.Quantize.MEDIANCUT)
                img.save(pages / f"page-{i + 1:02d}.png", optimize=True)
    finally:
        doc.close()
    return count


def readme(dpi: int, palette: bool) -> str:
    """docs/pdf-samples/README.md, from CASES and theme_for."""
    lines = [
        "# PDF samples",
        "",
        "Generated by `NutriFlow-backend/tools/make_pdf_samples.py`; do not edit by hand.",
        "",
        "Every PDF design rendered through the service's real renderer "
        "(`app.pdf_renderer.render_plan_pdf`) from the offline sample plan "
        "(`tools/sample_context.py`, demo data, images embedded as `data:` URIs). "
        f"Each case is a PDF and one PNG per page at {dpi} dpi, on white"
        + (f" (a {PALETTE_COLOURS}-colour palette, to keep the folder small):" if palette else ":"),
        "",
        "    <layout>/<case>.pdf",
        "    <layout>/<case>/page-NN.png",
        "",
        "## Cases",
        "",
    ]
    for case in CASES:
        lines.append(f"- **{case.name}**: {case.summary}")
    lines += [
        "",
        "The photos of varied shapes (landscape, wide, portrait, tall, square) each hold their dish in "
        "their centre 4:3, the rest being more of the table, as a photographer frames a dish: the photo "
        "box's one crop rule (cover, centred) then shows a dish the same way from any shape.",
        "",
        "## Colours",
        "",
        "Fresh Ink prints in the brand colours only; the other designs take the offered colours in turn.",
        "",
        "| Design | " + " | ".join(c.name for c in CASES) + " |",
        "|---|" + "---|" * len(CASES),
    ]
    for layout in LAYOUTS:
        lines.append(f"| {layout} | " + " | ".join(theme_for(layout, c) for c in CASES) + " |")
    lines += [
        "",
        "## Regenerate",
        "",
        "From `NutriFlow-backend/`, with the dev requirements installed:",
        "",
        "    DYLD_FALLBACK_LIBRARY_PATH=/opt/homebrew/lib .venv/bin/python tools/make_pdf_samples.py",
        "",
        "For full-colour, full-resolution pages to review, without touching this folder:",
        "",
        "    ... tools/make_pdf_samples.py --review-dir /tmp/pdf-review --dpi 150",
        "",
        "The output is deterministic: the sample data has a fixed plan date and no "
        "birth date, nothing prints the render date, and the embedded font subsets get "
        "a fixed timestamp (`SOURCE_DATE_EPOCH`), so a re-run with unchanged templates "
        "gives byte-identical files and a template change shows up as a diff.",
        "",
    ]
    return "\n".join(lines)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--layout", action="append", choices=list(LAYOUTS), help="only this design (repeatable)")
    parser.add_argument("--case", action="append", choices=[c.name for c in CASES], help="only this case (repeatable)")
    parser.add_argument(
        "--review-dir",
        type=Path,
        help="write here (same folder layout) instead of docs/pdf-samples/, which is left untouched",
    )
    parser.add_argument(
        "--dpi",
        type=int,
        help=f"page images' resolution (default {COMMITTED_DPI}; {REVIEW_DPI} with --review-dir)",
    )
    parser.add_argument("--no-png", action="store_true", help="the PDFs only")
    args = parser.parse_args()

    os.environ.setdefault("SOURCE_DATE_EPOCH", SOURCE_DATE_EPOCH)
    out = args.review_dir or OUT_DIR
    dpi = args.dpi or (REVIEW_DPI if args.review_dir else COMMITTED_DPI)
    if not args.review_dir and dpi != COMMITTED_DPI:
        raise SystemExit(f"docs/pdf-samples/ is committed at {COMMITTED_DPI} dpi; use --review-dir for another")
    palette = not args.review_dir

    out.mkdir(parents=True, exist_ok=True)
    for layout, case in jobs(args.layout, args.case):
        count = write_case(out, layout, case, dpi, png=not args.no_png, palette=palette)
        print(f"{layout}/{case.name}  {theme_for(layout, case)}  {count} pages")
    (out / "README.md").write_text(readme(dpi, palette))


if __name__ == "__main__":
    main()
