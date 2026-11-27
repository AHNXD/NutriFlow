"""Prepares the dietitian's logo for print — used by both the cover badge
and the page watermark.

A logo uploaded as JPEG has no alpha channel, so whatever was behind the
mark is baked in as a solid rectangle — usually black. On the cover that
is a black square inside the badge; stamped at 8% opacity as a watermark
it is a grey box across the middle of every page. Both are the same
defect, so both are fixed in the same place: the background is knocked
out here, at render time, and a plan looks right even when the stored
logo is a flat JPEG.

Failure is never fatal — any problem falls back to the original URL, which
is exactly what the PDF did before this existed.
"""

from __future__ import annotations

import base64
import io
import logging
from functools import lru_cache

from PIL import Image

from .fetch_policy import allowed_image_url, fetch_image

logger = logging.getLogger(__name__)

# Pixels within this distance of the sampled background colour are removed.
# Generous, because JPEG compression smears the edges of a flat background.
_TOLERANCE = 42

_MAX_EDGE = 700
# The decoders a logo may reach: what the buckets accept. Pillow would
# otherwise try every format it knows on bytes a user uploaded.
_FORMATS = ("JPEG", "PNG", "WEBP")


def _distance(a: tuple[int, int, int], b: tuple[int, int, int]) -> float:
    return sum((x - y) ** 2 for x, y in zip(a, b, strict=False)) ** 0.5


def _background_colour(img: Image.Image) -> tuple[int, int, int] | None:
    """The colour of the four corners, if they agree. Disagreement means the
    artwork reaches the edges (or sits on a gradient) and nothing should be
    knocked out."""
    w, h = img.size
    px = img.convert("RGB").load()
    corners = [px[0, 0], px[w - 1, 0], px[0, h - 1], px[w - 1, h - 1]]
    first = corners[0]
    if any(_distance(first, c) > _TOLERANCE for c in corners[1:]):
        return None
    return first


def _already_transparent(img: Image.Image) -> bool:
    """True if the image ships its own alpha channel that is actually used."""
    if img.mode not in ("RGBA", "LA") and not (img.mode == "P" and "transparency" in img.info):
        return False
    alpha = img.convert("RGBA").getchannel("A")
    return alpha.getextrema()[0] < 250


def _knock_out_background(img: Image.Image) -> Image.Image:
    # A properly exported PNG needs nothing done to it — and must not be
    # touched: corner-sampling a transparent corner yields black, which
    # would then knock the black out of the artwork itself.
    if _already_transparent(img):
        return img.convert("RGBA")

    img = img.convert("RGBA")
    background = _background_colour(img)
    if background is None:
        return img

    # Per-pixel alpha from distance to the background colour, so anti-aliased
    # edges fade out instead of leaving a hard fringe.
    pixels = img.load()
    w, h = img.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = pixels[x, y]
            d = _distance((r, g, b), background)
            if d <= _TOLERANCE:
                pixels[x, y] = (r, g, b, 0)
            elif d < _TOLERANCE * 2:
                fade = (d - _TOLERANCE) / _TOLERANCE
                pixels[x, y] = (r, g, b, int(a * fade))
    return img


# Alpha at or under this is empty margin, not artwork.
_EMPTY_ALPHA = 8


def _trim_empty_margins(img: Image.Image) -> Image.Image:
    """[img] (RGBA) without its fully transparent margins: the logo box fits
    the artwork itself (contain), so a mark drawn small in a large empty
    canvas, or a background just knocked out, would otherwise print tiny.
    Only empty pixels go; nothing of the artwork is cropped."""
    alpha = img.getchannel("A").point(lambda a: 255 if a > _EMPTY_ALPHA else 0)
    box = alpha.getbbox()
    if not box or box == (0, 0, *img.size):
        return img
    return img.crop(box)


def transparent_logo_uri(logo_url: str) -> str:
    """A PNG data URI of [logo_url] with its flat background removed.

    Only a success is cached (see _fetch_transparent_logo): a slow or
    failing storage answer falls back to the URL for this export, and the
    next export tries again rather than printing the raw logo until the
    process restarts.
    """
    # Only remote images are fetched. A file:// path (the preview tool) or a
    # data: URI is already local and needs no preprocessing — httpx would
    # simply fail on the scheme.
    if not logo_url.lower().startswith(("http://", "https://")):
        return logo_url
    # Only this project's public storage: never an address a user typed
    # (internal hosts, metadata services). No redirects, a size cap.
    if not allowed_image_url(logo_url):
        logger.warning("logo URL outside the fetch policy; leaving it out")
        return ""

    try:
        return _fetch_transparent_logo(logo_url)
    except Exception:
        # Worth knowing about, never worth failing an export over.
        logger.warning("watermark preprocessing failed", exc_info=True)
        return logo_url


@lru_cache(maxsize=16)
def _fetch_transparent_logo(logo_url: str) -> str:
    """Fetches and converts [logo_url]; raises on any failure, which
    lru_cache does not remember.

    Cached: the cover and every content page reference the same file, and a
    plan can run to a dozen pages.
    """
    # The fetch policy's own download: no redirects, a size cap, an image
    # content type and JPEG/PNG/WebP bytes (fetch_policy.fetch_image).
    raw, _ = fetch_image(logo_url)

    img = Image.open(io.BytesIO(raw), formats=_FORMATS)
    img.thumbnail((_MAX_EDGE, _MAX_EDGE))
    img = _trim_empty_margins(_knock_out_background(img))

    buffer = io.BytesIO()
    img.save(buffer, format="PNG", optimize=True)
    encoded = base64.b64encode(buffer.getvalue()).decode("ascii")
    return f"data:image/png;base64,{encoded}"
