from functools import lru_cache
from urllib.parse import urlsplit

from pydantic import field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


def _parse_origins(raw: str) -> tuple[str, ...]:
    """ALLOWED_ORIGINS, comma-separated. Each entry is `*` or an exact
    origin: https://host[:port], or http:// for localhost only (a dev
    server). Anything else is a configuration mistake and stops the start,
    rather than silently allowing more (or less) than was meant."""
    origins: list[str] = []
    for item in raw.split(","):
        origin = item.strip().rstrip("/")
        if not origin:
            continue
        if origin == "*":
            origins.append(origin)
            continue
        parts = urlsplit(origin)
        local = parts.hostname in ("localhost", "127.0.0.1")
        if (
            parts.scheme not in ("https", "http")
            or (parts.scheme == "http" and not local)
            or not parts.hostname
            or parts.path
            or parts.query
            or parts.fragment
            or parts.username
            or parts.password
        ):
            raise ValueError(f"ALLOWED_ORIGINS: not an origin: {origin!r}")
        origins.append(origin)
    if "*" in origins and len(origins) > 1:
        raise ValueError("ALLOWED_ORIGINS: '*' cannot be combined with other origins")
    return tuple(origins)


class Settings(BaseSettings):
    """Loaded from environment variables / a local .env file (see .env.example).

    SUPABASE_SERVICE_ROLE_KEY is used (not the anon key) because this service
    runs server-side only and needs to read data regardless of the v1
    permissive-but-still-real RLS policies in supabase/schema.sql.

    POST /generate-plan-pdf always needs the caller's Supabase access token.
    The old PDF_REQUIRE_AUTH switch is gone: a value left in an environment
    is ignored and cannot turn the check off.
    """

    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    supabase_url: str = ""
    supabase_service_role_key: str = ""
    # Used only to look a plan up *as the caller* before exporting it
    # (app/access.py). The public anon key, not a secret.
    supabase_anon_key: str = ""

    # Browser origins allowed to call the service (CORS), comma-separated:
    # e.g. "https://app.example.com". Empty (the default) sends no CORS
    # headers at all, so no web page can read the service's answers — the
    # Android/iOS/desktop apps do not use CORS and are unaffected. "*" is
    # for a deployment that serves a web build from origins it cannot list;
    # auth is a bearer token, never a cookie, so even "*" lets no page ride
    # on a user's session.
    allowed_origins: str = ""

    # /docs, /redoc and /openapi.json. Off in production: the route list
    # and request shapes are no one's business but the app's.
    enable_api_docs: bool = False

    # PDF rendering runs in a child process that is killed after this many
    # seconds (the app gives up after 120). A full month of ordinary days
    # renders in ~5 s on a laptop, the largest plan the size limits allow
    # in ~25 s; a slow shared CPU takes several times that.
    pdf_render_timeout_seconds: float = 100.0
    # Renders at once across all accounts (each is a process of its own,
    # ~100-200 MB). Further exports wait for a slot, then get 503 pdf_busy.
    pdf_max_concurrent_renders: int = 2
    pdf_render_queue_seconds: float = 15.0

    @field_validator("allowed_origins")
    @classmethod
    def _check_origins(cls, v: str) -> str:
        _parse_origins(v)
        return v

    @field_validator("pdf_render_timeout_seconds", "pdf_render_queue_seconds")
    @classmethod
    def _positive_seconds(cls, v: float) -> float:
        if v <= 0:
            raise ValueError("must be > 0")
        return v

    @field_validator("pdf_max_concurrent_renders")
    @classmethod
    def _at_least_one(cls, v: int) -> int:
        if v < 1:
            raise ValueError("must be >= 1")
        return v

    @property
    def cors_origins(self) -> tuple[str, ...]:
        return _parse_origins(self.allowed_origins)

    @property
    def is_configured(self) -> bool:
        return bool(self.supabase_url and self.supabase_service_role_key)


@lru_cache
def get_settings() -> Settings:
    return Settings()
