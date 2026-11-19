from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from . import errors
from .config import Settings, get_settings
from .routers.account import router as account_router
from .routers.admin import router as admin_router
from .routers.plan_pdf import router as plan_pdf_router


async def security_headers(request, call_next):
    """An API that serves JSON and PDFs: nothing to frame, sniff or cache."""
    response = await call_next(request)
    h = response.headers
    h.setdefault("X-Content-Type-Options", "nosniff")
    h.setdefault("X-Frame-Options", "DENY")
    h.setdefault("Referrer-Policy", "no-referrer")
    h.setdefault("Content-Security-Policy", "default-src 'none'; frame-ancestors 'none'")
    h.setdefault("Strict-Transport-Security", "max-age=31536000; includeSubDomains")
    if request.url.path not in ("/", "/health"):
        h.setdefault("Cache-Control", "no-store")
    return response


def health() -> dict:
    """Also the endpoint n8n pings every 24-48h to keep the Render free
    instance warm (spec §2, §7)."""
    return {"status": "ok"}


def create_app(settings: Settings | None = None) -> FastAPI:
    settings = settings or get_settings()
    docs = settings.enable_api_docs
    # The interactive docs and the schema are off unless ENABLE_API_DOCS
    # is set (local development): a deployed service does not publish its
    # route list and request shapes.
    app = FastAPI(
        title="NutriFlow PDF Service",
        version="0.1.0",
        docs_url="/docs" if docs else None,
        redoc_url="/redoc" if docs else None,
        openapi_url="/openapi.json" if docs else None,
    )
    errors.install(app)

    # CORS only matters to browsers: the Android/iOS/desktop builds send no
    # Origin and read every answer whatever these headers say. So the
    # default (ALLOWED_ORIGINS empty) adds no CORS headers and no web page
    # can read the service; a web build's origin is listed explicitly.
    # Auth is a bearer token (never a cookie), so not even "*" lets a page
    # act on a user's session — but listing origins keeps the surface to
    # what is deployed.
    origins = settings.cors_origins
    if origins:
        app.add_middleware(
            CORSMiddleware,
            allow_origins=list(origins),
            allow_methods=["GET", "POST"],
            allow_headers=["Authorization", "Content-Type"],
            expose_headers=["Content-Disposition"],
            max_age=600,
        )

    app.middleware("http")(security_headers)

    app.include_router(plan_pdf_router)
    app.include_router(account_router)
    app.include_router(admin_router)

    app.get("/")(health)
    app.get("/health")(health)
    return app


app = create_app()
