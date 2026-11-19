"""POST /generate-plan-pdf. Errors use the service's shape,
{"detail": {"code", "message"}} (app/errors.py):

    401 not_authenticated       no token, or one Supabase refuses
    402/403 <gate code>         the database's request gate (subscription_expired, account_disabled, ...)
    404 plan_not_found          no such plan, or not the caller's
    413 plan_too_large          the plan is past the render limits (app/plan_limits.py)
    422 invalid_request         plan_id is not a uuid
    429 rate_limited            too many exports from this token or account
    429 export_in_progress      this account's previous export is still rendering
    502 access_check_failed     Supabase did not answer the access check
    502/503 database_*          reading the plan failed
    503 access_check_unavailable  the service has no anon key to check tokens with
    503 pdf_busy                every render slot stayed taken
    503 pdf_render_failed       rendering failed (logged with the plan id)
    504 pdf_render_timeout      rendering ran past its time and was stopped
"""

import logging
from urllib.parse import quote

from fastapi import APIRouter, Header, Response
from starlette.concurrency import run_in_threadpool

from .. import access, plan_limits, plan_repository, render_sandbox
from ..errors import api_error, database_error
from ..ratelimit import RateLimiter
from ..schemas import GeneratePlanPdfRequest
from ..supabase_rest import SupabaseRestError

router = APIRouter()
logger = logging.getLogger(__name__)
# Keyed twice per export: by the token (before the access check, a brake
# on upstream checks) and by the account (after it: a refreshed session
# brings a new token, never a new account).
pdf_limiter = RateLimiter(limit=20, window_s=60)
# Accounts with an export rendering now: one at a time each.
_exporting: set[str] = set()

# The render itself (a child process with a time limit). A module-level
# name so tests can stand in for it.
render_plan_pdf = render_sandbox.render_plan_pdf


def _not_found():
    # Same answer for a missing plan and someone else's: existence is not revealed.
    return api_error(404, "plan_not_found", "الخطة غير موجودة")


@router.post("/generate-plan-pdf")
async def generate_plan_pdf(
    payload: GeneratePlanPdfRequest,
    authorization: str | None = Header(default=None),
) -> Response:
    plan_id = str(payload.plan_id)
    token = access.bearer_token(authorization)
    if token is None:
        raise api_error(401, "not_authenticated", "يلزم تسجيل الدخول")
    pdf_limiter.hit(access.token_key(token))
    # Checked before anything is read with the service-role key.
    try:
        caller = await access.check_plan_access(plan_id, token)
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

    # Per account from here on: each export renders images and fonts.
    pdf_limiter.hit(caller)
    if caller in _exporting:
        raise api_error(429, "export_in_progress", "يوجد تصدير جارٍ لهذا الحساب. انتظر حتى ينتهي ثم أعد المحاولة")
    _exporting.add(caller)
    try:
        pdf_bytes, context = await _export(plan_id)
    finally:
        _exporting.discard(caller)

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


async def _export(plan_id: str) -> tuple[bytes, dict]:
    try:
        context = await plan_repository.get_plan_pdf_context(plan_id)
    except plan_repository.PlanNotFoundError:
        raise _not_found() from None
    except SupabaseRestError as e:
        logger.error("reading plan %s for PDF failed: status %s", plan_id, e.status_code)
        raise database_error(e) from None

    reason = plan_limits.too_large(context)
    if reason:
        logger.warning("plan %s not rendered: too large (%s)", plan_id, reason)
        raise api_error(413, "plan_too_large", "الخطة أكبر من الحد المسموح لملف PDF. قلّل عدد الوجبات أو طول النصوص")

    try:
        # WeasyPrint, Pillow and the image fetches all block: the wait for
        # the child process runs in a worker thread so other requests (and
        # /health) are served meanwhile.
        pdf_bytes = await run_in_threadpool(render_plan_pdf, context)
    except render_sandbox.Busy:
        logger.warning("PDF for plan_id=%s refused: every render slot is taken", plan_id)
        raise api_error(503, "pdf_busy", "خدمة PDF مشغولة الآن. أعد المحاولة بعد قليل") from None
    except render_sandbox.RenderTimeout:
        logger.error("PDF rendering for plan_id=%s ran past its time and was stopped", plan_id)
        raise api_error(504, "pdf_render_timeout", "استغرق توليد ملف PDF وقتًا أطول من المسموح") from None
    except Exception:
        # WeasyPrint/Jinja failures (a font, an image, a template value):
        # the traceback stays in the log, the caller gets the code only.
        logger.exception("PDF rendering failed for plan_id=%s", plan_id)
        raise api_error(503, "pdf_render_failed", "تعذّر توليد ملف PDF. أعد المحاولة بعد قليل") from None
    return pdf_bytes, context
