"""What the PDF renderer may load, and how it loads it.

Image URLs in a plan are written by users (a dish photo, a clinic logo),
so rendering must not fetch arbitrary addresses on the server's behalf
(internal hosts, cloud metadata, other Supabase APIs, local files, huge
downloads). Allowed:

- images in this project's public Supabase Storage buckets (https only,
  the exact host, one of the app's buckets, no `.`/`..` segments and no
  encoded dots, slashes or backslashes that a client would collapse into
  another path);
- data: URIs of images;
- the service's own files (fonts, stylesheets) under app/.

WeasyPrint's own fetcher is never used: it follows redirects and hands
whatever bytes come back to every decoder Pillow has. `SafeURLFetcher`
fetches remote images itself (no redirects, a size cap, an image content
type) and passes on only JPEG, PNG and WebP bytes, recognised by their
first bytes, with that type.
"""

from __future__ import annotations

import base64
import binascii
import mimetypes
import re
from pathlib import Path
from urllib.parse import unquote, urlsplit

import httpx
from weasyprint.urls import URLFetcher, URLFetcherResponse

from .config import get_settings

APP_DIR = Path(__file__).resolve().parent

STORAGE_PUBLIC_PREFIX = "/storage/v1/object/public/"
# The app's public buckets (supabase/schema.sql). Anything else in the
# project's storage is not a plan image.
IMAGE_BUCKETS = ("recipe-images", "dietitian-logo")

# The buckets take 2 MB (migration 20261119100000); older uploads predate
# that limit, so a little room, but no more.
MAX_IMAGE_BYTES = 8 * 1024 * 1024
# What one document may download in all, and how many images: a month of
# distinct dish photos fits, an image per row of a padded plan does not.
MAX_RENDER_BYTES = 64 * 1024 * 1024
MAX_RENDER_IMAGES = 400
FETCH_TIMEOUT = 10.0

# %2e '.', %2f '/', %5c '\\' — a client may decode and collapse them; %25
# ('%') hides them one level deeper. The database rule refuses the same.
_ENCODED_SEPARATORS = re.compile(r"%(2e|2f|5c|25)", re.IGNORECASE)


def sniff_image(data: bytes) -> str | None:
    """The type of [data] from its first bytes, if JPEG, PNG or WebP."""
    if data.startswith(b"\xff\xd8\xff"):
        return "image/jpeg"
    if data.startswith(b"\x89PNG\r\n\x1a\n"):
        return "image/png"
    if len(data) >= 12 and data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        return "image/webp"
    return None


def _clean_storage_path(path: str) -> bool:
    if not path.startswith(STORAGE_PUBLIC_PREFIX):
        return False
    if _ENCODED_SEPARATORS.search(path):
        return False
    decoded = unquote(path)
    if "%" in decoded or "\\" in decoded or any(ord(c) < 0x20 or ord(c) == 0x7F for c in decoded):
        return False
    segments = decoded.split("/")[1:]  # the path starts with "/"
    if any(s in ("", ".", "..") for s in segments):
        return False
    bucket_and_object = decoded[len(STORAGE_PUBLIC_PREFIX) :].split("/")
    return len(bucket_and_object) >= 2 and bucket_and_object[0] in IMAGE_BUCKETS


def allowed_image_url(url: str | None) -> bool:
    if not url:
        return False
    if url.startswith("data:image/"):
        return True
    if "\\" in url or any(ord(c) <= 0x20 or ord(c) == 0x7F for c in url):
        return False
    base = urlsplit(get_settings().supabase_url or "")
    try:
        u = urlsplit(url)
        port = u.port
        base_port = base.port
    except ValueError:
        return False
    return (
        u.scheme == "https"
        and bool(base.hostname)
        and u.hostname == base.hostname
        and (port or 443) == (base_port or 443)
        and not u.username
        and not u.password
        and not u.fragment
        and _clean_storage_path(u.path)
    )


def allowed_local_file(url: str) -> bool:
    u = urlsplit(url)
    if u.scheme != "file":
        return False
    try:
        Path(unquote(u.path)).resolve().relative_to(APP_DIR)
        return True
    except ValueError:
        return False


def fetch_image(url: str, max_bytes: int = MAX_IMAGE_BYTES) -> tuple[bytes, str]:
    """GETs an allowed storage image: no redirects, at most [max_bytes],
    an image content type, and JPEG/PNG/WebP bytes. Returns (bytes, type
    read from the bytes); raises ValueError or an httpx error otherwise."""
    if url.startswith("data:") or not allowed_image_url(url):
        raise ValueError("blocked by the PDF fetch policy")
    chunks, size = [], 0
    with httpx.stream(
        "GET",
        url,
        timeout=FETCH_TIMEOUT,
        follow_redirects=False,
        headers={"Accept": "image/jpeg, image/png, image/webp"},
    ) as response:
        response.raise_for_status()  # 3xx included: redirects are not followed
        content_type = response.headers.get("content-type", "").split(";")[0].strip().lower()
        if not content_type.startswith("image/"):
            raise ValueError("not an image")
        for chunk in response.iter_bytes():
            size += len(chunk)
            if size > max_bytes:
                raise ValueError(f"image larger than {max_bytes} bytes")
            chunks.append(chunk)
    raw = b"".join(chunks)
    mime = sniff_image(raw)
    if mime is None:
        raise ValueError("not a JPEG, PNG or WebP image")
    return raw, mime


def decode_data_image(url: str, max_bytes: int = MAX_IMAGE_BYTES) -> tuple[bytes, str]:
    """A base64 data: URI of a JPEG, PNG or WebP image, decoded."""
    header, sep, payload = url.partition(",")
    if not sep or not header.startswith("data:image/") or not header.endswith(";base64"):
        raise ValueError("not a base64 image data URI")
    if len(payload) > (max_bytes * 4) // 3 + 4:
        raise ValueError(f"image larger than {max_bytes} bytes")
    try:
        raw = base64.b64decode(unquote(payload), validate=True)
    except (binascii.Error, ValueError):
        raise ValueError("bad base64") from None
    mime = sniff_image(raw)
    if mime is None:
        raise ValueError("not a JPEG, PNG or WebP image")
    return raw, mime


def _local_mime(path: Path) -> str:
    return {".ttf": "font/ttf", ".otf": "font/otf", ".woff": "font/woff", ".woff2": "font/woff2"}.get(
        path.suffix.lower()
    ) or (mimetypes.guess_type(path.name)[0] or "application/octet-stream")


class SafeURLFetcher(URLFetcher):
    """WeasyPrint url_fetcher: the allowlist above, else refuse (the image
    is left out; the export still succeeds). One per document: it counts
    what that document downloads."""

    def __init__(self):
        super().__init__(timeout=FETCH_TIMEOUT, allowed_protocols=("data", "file", "https"), allow_redirects=False)
        self.downloaded_bytes = 0
        self.downloaded_images = 0

    def fetch(self, url, headers=None):
        if url.startswith("data:"):
            body, mime = decode_data_image(url)
            return URLFetcherResponse(url, body, {"Content-Type": mime})
        if allowed_local_file(url):
            path = Path(unquote(urlsplit(url).path)).resolve()
            return URLFetcherResponse(url, path.read_bytes(), {"Content-Type": _local_mime(path)})
        if allowed_image_url(url):
            if self.downloaded_images >= MAX_RENDER_IMAGES:
                raise ValueError("too many images in one document")
            remaining = MAX_RENDER_BYTES - self.downloaded_bytes
            if remaining <= 0:
                raise ValueError("the document's image budget is spent")
            self.downloaded_images += 1
            body, mime = fetch_image(url, max_bytes=min(MAX_IMAGE_BYTES, remaining))
            self.downloaded_bytes += len(body)
            return URLFetcherResponse(url, body, {"Content-Type": mime})
        raise ValueError("blocked by the PDF fetch policy")


def safe_url_fetcher(url: str, *args, **kwargs):
    """One fetch under the policy (a fresh budget): what the tests and the
    preview tool call directly."""
    return SafeURLFetcher().fetch(url)
