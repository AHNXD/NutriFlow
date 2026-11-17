from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from . import errors
from .routers.account import router as account_router
from .routers.admin import router as admin_router
from .routers.plan_pdf import router as plan_pdf_router

app = FastAPI(title="NutriFlow PDF Service", version="0.1.0")
errors.install(app)

# The Flutter app calls this from mobile + desktop builds under different
# origins (no origin at all on native), so a wildcard is the pragmatic
# choice. Auth is a bearer token (never a cookie), so a wildcard origin
# cannot ride on a user's session.
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.middleware("http")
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


app.include_router(plan_pdf_router)
app.include_router(account_router)
app.include_router(admin_router)


@app.get("/")
@app.get("/health")
def health() -> dict:
    """Also the endpoint n8n pings every 24-48h to keep the Render free
    instance warm (spec §2, §7)."""
    return {"status": "ok"}
