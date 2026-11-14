import hashlib
import logging
from urllib.parse import quote

from fastapi import APIRouter, Header, HTTPException, Response

from .. import access, plan_repository
from ..pdf_renderer import render_plan_pdf
from ..ratelimit import RateLimiter
from ..schemas import GeneratePlanPdfRequest
from ..supabase_rest import SupabaseRestError

router = APIRouter()
logger = logging.getLogger(__name__)
pdf_limiter = RateLimiter(limit=20, window_s=60)


def _caller_key(authorization: str | None) -> str:
    # A hash, so the limiter never holds a token.
    token = access.bearer_token(authorization) or "anonymous"
    return hashlib.sha256(token.encode()).hexdigest()


@router.post("/generate-plan-pdf")
async def generate_plan_pdf(
    payload: GeneratePlanPdfRequest,
    authorization: str | None = Header(default=None),
) -> Response:
    # Each export renders images and fonts: a brake per caller.
    pdf_limiter.hit(_caller_key(authorization))
    # Checked before anything is read with the service-role key.
    try:
        await access.check_plan_access(payload.plan_id, authorization)
    except access.NotAuthenticated:
        raise HTTPException(status_code=401, detail="يلزم تسجيل الدخول")
    except access.AccessDenied:
        # Same answer as a missing plan: existence is not revealed.
        raise HTTPException(status_code=404, detail="الخطة غير موجودة")
    except access.Refused as e:
        raise HTTPException(status_code=e.status, detail=e.body)
    except access.AccessCheckUnavailable:
        raise HTTPException(status_code=503, detail="التحقق من الصلاحية غير مُعدّ")

    try:
        context = await plan_repository.get_plan_pdf_context(payload.plan_id)
    except plan_repository.PlanNotFoundError:
        raise HTTPException(status_code=404, detail="الخطة غير موجودة")
    except SupabaseRestError:
        logger.exception("reading plan for PDF failed")
        raise HTTPException(status_code=502, detail="تعذّر قراءة الخطة. أعد المحاولة بعد قليل")

    context["palette"] = payload.palette
    try:
        pdf_bytes = render_plan_pdf(context)
    except Exception:
        # Was previously unguarded, so any WeasyPrint/Jinja failure (bad
        # image fetch, font issue, etc.) surfaced as Starlette's opaque
        # generic 500 with no detail at all. Log the full traceback server
        # side and return at least the exception message to the client.
        logger.exception("PDF rendering failed for plan_id=%s", payload.plan_id)
        raise HTTPException(status_code=500, detail="فشل توليد ملف PDF")

    # HTTP header values are Latin-1 only, but patient names are Arabic —
    # a plain `filename="nutriflow-<name>.pdf"` crashes Response's header
    # encoding outright (UnicodeEncodeError) rather than degrading. Send a
    # safe ASCII fallback for `filename=` plus the real name UTF-8/percent
    # -encoded in `filename*=`, per RFC 6266 — the standard way to have a
    # non-ASCII download name while staying spec-compliant.
    filename_utf8 = quote(f"nutriflow-{context['plan']['patient_name']}.pdf")
    return Response(
        content=pdf_bytes,
        media_type="application/pdf",
        headers={
            "Content-Disposition": (
                f'attachment; filename="nutriflow-plan.pdf"; '
                f"filename*=UTF-8''{filename_utf8}"
            )
        },
    )
