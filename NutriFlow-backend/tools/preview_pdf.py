"""Dev-only: render sample plan PDFs without a database or Supabase.

Renders the sample plan (tools/sample_context.py: realistic Arabic meals,
photos, a clinic logo, macro targets, plus a single-meal day and a day too
long for one sheet) through the real pdf_renderer, so every design can be
eyeballed before shipping.

    # every design in the brand colours
    python tools/preview_pdf.py

    # one design in one colour, as page images too
    python tools/preview_pdf.py --layout editorial --theme terracotta --png

    # every design in every offered colour; --legacy adds the older ids
    python tools/preview_pdf.py --all-themes

On macOS WeasyPrint needs Homebrew's pango/cairo on the dylib path:

    DYLD_FALLBACK_LIBRARY_PATH=/opt/homebrew/lib .venv/bin/python tools/preview_pdf.py
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(Path(__file__).resolve().parent))

from sample_context import sample_context

from app.layouts import LAYOUTS
from app.pdf_renderer import PLAN_STYLES, render_plan_pdf
from app.themes import DEFAULT_THEME, OFFERED_THEMES, THEMES

OUT_DIR = Path("/tmp/nutriflow-previews")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--layout", choices=list(LAYOUTS), help="render a single design")
    parser.add_argument("--theme", choices=list(THEMES), default=DEFAULT_THEME)
    parser.add_argument("--all-themes", action="store_true", help="every offered colour")
    parser.add_argument("--legacy", action="store_true", help="with --all-themes: the older ids too")
    parser.add_argument("--style", choices=PLAN_STYLES, default="recipes", help="the plan style")
    parser.add_argument("--no-watermark", action="store_true", help="render with the stamp off")
    parser.add_argument("--no-logo", action="store_true", help="a clinic without a logo")
    parser.add_argument(
        "--closing",
        help="closing-page message, as if picked from the tips bank (omit to render the built-in default)",
    )
    parser.add_argument("--png", action="store_true", help="also write each page as a PNG")
    parser.add_argument("--out", type=Path, default=OUT_DIR)
    args = parser.parse_args()

    args.out.mkdir(parents=True, exist_ok=True)
    layout_ids = [args.layout] if args.layout else list(LAYOUTS)
    theme_ids = [args.theme]
    if args.all_themes:
        theme_ids = list(THEMES) if args.legacy else list(OFFERED_THEMES)

    for layout_id in layout_ids:
        for theme_id in theme_ids:
            ctx = sample_context(
                layout_id,
                theme_id,
                style=args.style,
                edge_cases=True,
                watermark=not args.no_watermark,
                with_logo=not args.no_logo,
                closing=args.closing,
            )
            pdf = render_plan_pdf(ctx)
            path = args.out / f"{layout_id}-{theme_id}.pdf"
            path.write_bytes(pdf)
            print(f"{path}  ({len(pdf) // 1024} KB)")
            if args.png:
                from rasterize import pages

                folder = args.out / "png" / path.stem
                folder.mkdir(parents=True, exist_ok=True)
                for i, img in enumerate(pages(pdf), start=1):
                    img.save(folder / f"p{i:02d}.png")
                print(f"  pages in {folder}")


if __name__ == "__main__":
    main()
