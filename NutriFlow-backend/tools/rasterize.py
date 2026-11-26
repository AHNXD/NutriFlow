"""Dev-only: a PDF's pages as images (pypdfium2, from the dev
requirements), on white: a page's transparent areas would otherwise read
as black in many viewers.

    python tools/rasterize.py /tmp/nutriflow-previews/aurora-nutriflow.pdf
    python tools/rasterize.py some.pdf --width 700

writes <pdf folder>/png/<pdf name>/p01.png, p02.png, ...
"""

from __future__ import annotations

import argparse
from pathlib import Path

import pypdfium2 as pdfium
from PIL import Image


def page_image(pdf: pdfium.PdfDocument, index: int, width: int) -> Image.Image:
    """Page [index] of [pdf], [width] pixels wide, as RGB on white."""
    page = pdf[index]
    img = page.render(scale=width / page.get_width()).to_pil().convert("RGBA")
    white = Image.new("RGBA", img.size, (255, 255, 255, 255))
    return Image.alpha_composite(white, img).convert("RGB")


def pages(data: bytes, width: int = 1400) -> list[Image.Image]:
    """Every page of the PDF [data], [width] pixels wide."""
    pdf = pdfium.PdfDocument(data)
    try:
        return [page_image(pdf, i, width) for i in range(len(pdf))]
    finally:
        pdf.close()


def main() -> None:
    parser = argparse.ArgumentParser(description="Split a PDF into page PNGs.")
    parser.add_argument("pdf", type=Path)
    parser.add_argument("--width", type=int, default=1400, help="page width in pixels")
    args = parser.parse_args()

    out = args.pdf.parent / "png" / args.pdf.stem
    out.mkdir(parents=True, exist_ok=True)
    for old in out.glob("p*.png"):
        old.unlink()
    images = pages(args.pdf.read_bytes(), args.width)
    for i, img in enumerate(images, start=1):
        img.save(out / f"p{i:02d}.png")
    print(f"{len(images)} pages in {out}")


if __name__ == "__main__":
    main()
