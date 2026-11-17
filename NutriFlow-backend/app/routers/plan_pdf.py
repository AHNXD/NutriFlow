"""POST /generate-plan-pdf. Errors use the service's shape,
{"detail": {"code", "message"}} (app/errors.py):

    401 not_authenticated       no token, or one Supabase refuses
    402/403 <gate code>         the database's request gate (subscription_expired, account_disabled, ...)
    404 plan_not_found          no such plan, or not the caller's
    422 invalid_request         plan_id is not a uuid
    429 rate_limited
    502 access_check_failed     Supabase did not answer the access check
    502/503 database_*          reading the plan failed
    503 access_check_unavailable  the service has no anon key to check tokens with
    503 pdf_render_failed       rendering failed (logged with the plan id)
"""

import hashlib
import logging
from urllib.parse import quote

from fastapi import APIRouter, Header, Response
from starlette.concurrency import run_in_threadpool

from .. import access, plan_repository
from ..errors import api_error, database_error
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


def _not_found():
    # Same answer for a missing plan and someone else's: existence is not revealed.
    return api_error(404, "plan_not_found", "الخطة غير موجودة")


@router.post("/generate-plan-pdf")
async def generate_plan_pdf(
    payload: GeneratePlanPdfRequest,
    authorization: str | None = Header(default=None),
) -> Response:
    plan_id = str(payload.plan_id)
    # Each export renders images and fonts: a brake per caller.
    pdf_limiter.hit(_caller_key(authorization))
    # Checked before anything is read with the service-role key.
    try:
        await access.check_plan_access(plan_id, authorization)
    except access.NotAuthenticated:
        raise api_error(401, "not_authenticated", "يلزم تسجيل الدخول") from None
    except access.AccessDenied:
        raise _not_found() from None
    except access.Refused as e:
        raise api_error(e.status, e.body["code"], e.body["message"]) from None
    except access.AccessCheckUnavailable:
        raise api_error(503, "access_check_unavailable", "التحقق من الصلاحية غير مُعدّ") from None
    except access.AccessCheckFailed:
        logger.error("plan access check failed upstream")
        raise api_error(502, "access_check_failed", "تعذّر التحقق من الصلاحية. أعد المحاولة بعد قليل") from None

    try:
        context = await plan_repository.get_plan_pdf_context(plan_id)
    except plan_repository.PlanNotFoundError:
        raise _not_found() from None
    except SupabaseRestError as e:
        logger.error("reading plan %s for PDF failed: status %s", plan_id, e.status_code)
        raise database_error(e) from None

    try:
        # WeasyPrint, Pillow and the logo/image fetches all block: run in a
        # worker thread so other requests (and /health) are served meanwhile.
        pdf_bytes = await run_in_threadpool(render_plan_pdf, context)
    except Exception:
        # WeasyPrint/Jinja failures (a font, an image, a template value):
        # the traceback stays in the log, the caller gets the code only.
        logger.exception("PDF rendering failed for plan_id=%s", plan_id)
        raise api_error(503, "pdf_render_failed", "تعذّر توليد ملف PDF. أعد المحاولة بعد قليل") from None

    # HTTP header values are Latin-1 only, but patient names are Arabic —
    # a plain `filename="nutriflow-<name>.pdf"` crashes Response's header
    # encoding outright (UnicodeEncodeError) rather than degrading. Send a
    # safe ASCII fallback for `filename=` plus the real name UTF-8/percent
    # -encoded in `filename*=`, per RFC 6266 — the standard way to have a
    # non-ASCII download name while staying spec-compliant.
    patient_name = str((context.get("plan") or {}).get("patient_name") or "plan").strip() or "plan"
    filename_utf8 = quote(f"nutriflow-{patient_name}.pdf", safe="")
    return Response(
        content=pdf_bytes,
        media_type="application/pdf",
        headers={
            "Content-Disposition": (f"attachment; filename=\"nutriflow-plan.pdf\"; filename*=UTF-8''{filename_utf8}")
        },
    )
