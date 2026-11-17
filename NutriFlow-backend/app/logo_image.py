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

import httpx
from PIL import Image

from .fetch_policy import allowed_image_url

logger = logging.getLogger(__name__)

# Pixels within this distance of the sampled background colour are removed.
# Generous, because JPEG compression smears the edges of a flat background.
_TOLERANCE = 42

# Guards against a hostile or accidental giant file on the render path.
_MAX_BYTES = 8 * 1024 * 1024
_FETCH_TIMEOUT = 15
_MAX_EDGE = 700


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
    # httpx rather than urllib: it is already the project's HTTP client
    # (see supabase_rest.py) and ships its own CA bundle, so this does
    # not depend on the host's certificate store.
    chunks, size = [], 0
    with httpx.stream("GET", logo_url, timeout=_FETCH_TIMEOUT, follow_redirects=False) as response:
        response.raise_for_status()
        for chunk in response.iter_bytes():
            size += len(chunk)
            if size > _MAX_BYTES:
                raise ValueError(f"logo larger than {_MAX_BYTES} bytes")
            chunks.append(chunk)
    raw = b"".join(chunks)

    img = Image.open(io.BytesIO(raw))
    img.thumbnail((_MAX_EDGE, _MAX_EDGE))
    img = _knock_out_background(img)

    buffer = io.BytesIO()
    img.save(buffer, format="PNG", optimize=True)
    encoded = base64.b64encode(buffer.getvalue()).decode("ascii")
    return f"data:image/png;base64,{encoded}"
