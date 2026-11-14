"""What the PDF renderer may load.

Image URLs in a plan are written by users (a dish photo, a clinic logo),
so rendering must not fetch arbitrary addresses on the server's behalf
(internal hosts, cloud metadata, local files, huge downloads). Allowed:

- images in this project's public Supabase Storage buckets (https only);
- data: URIs;
- the service's own files (fonts, stylesheets) under app/.
"""

from __future__ import annotations

from pathlib import Path
from urllib.parse import urlparse

from .config import get_settings

APP_DIR = Path(__file__).resolve().parent


def allowed_image_url(url: str | None) -> bool:
    if not url:
        return False
    if url.startswith("data:image/"):
        return True
    base = urlparse(get_settings().supabase_url or "")
    u = urlparse(url)
    return (
        u.scheme == "https"
        and bool(base.hostname)
        and u.hostname == base.hostname
        and (u.port or 443) == (base.port or 443)
        and u.path.startswith("/storage/v1/object/public/")
        and not u.username
        and not u.password
    )


def allowed_local_file(url: str) -> bool:
    u = urlparse(url)
    if u.scheme != "file":
        return False
    try:
        Path(u.path).resolve().relative_to(APP_DIR)
        return True
    except ValueError:
        return False


def safe_url_fetcher(url: str, *args, **kwargs):
    """WeasyPrint url_fetcher: the allowlist above, else refuse (the image
    is left out; the export still succeeds)."""
    from weasyprint import default_url_fetcher

    if url.startswith("data:") or allowed_local_file(url) or allowed_image_url(url):
        return default_url_fetcher(url, *args, **kwargs)
    raise ValueError("blocked by the PDF fetch policy")
