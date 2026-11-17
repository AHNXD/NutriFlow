"""One error shape for every response: {"detail": {"code": str, "message": str}}.

Routes raise `api_error(...)` (an HTTPException with that detail). The
handlers installed here give the same shape to what FastAPI and Starlette
answer on their own: a body that fails validation (422, without echoing
the input back, which may be a password), an unknown route or method, and
any exception a route failed to map (500, logged, never its text).
"""

from __future__ import annotations

import logging

from fastapi import FastAPI, HTTPException, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from starlette.exceptions import HTTPException as StarletteHTTPException

from . import gotrue
from .supabase_rest import UNAVAILABLE, SupabaseRestError

logger = logging.getLogger(__name__)

# Answers Starlette gives with a plain-text detail, in the app's words.
_STATUS_MESSAGES: dict[int, tuple[str, str]] = {
    400: ("bad_request", "الطلب غير صالح"),
    401: ("not_authenticated", "يلزم تسجيل الدخول"),
    403: ("forbidden", "غير مسموح"),
    404: ("not_found", "غير موجود"),
    405: ("method_not_allowed", "الطريقة غير مدعومة لهذا العنوان"),
    413: ("too_large", "الطلب أكبر من المسموح"),
    415: ("unsupported_media_type", "نوع المحتوى غير مدعوم"),
    429: ("rate_limited", "محاولات كثيرة. انتظر قليلًا ثم أعد المحاولة"),
}


def api_error(status: int, code: str, message: str) -> HTTPException:
    return HTTPException(status_code=status, detail={"code": code, "message": message})


def database_error(e: SupabaseRestError) -> HTTPException:
    """A failed database call, as the caller should see it: 503 when the
    database could not be reached, 502 when it answered with an error."""
    if e.status_code == UNAVAILABLE:
        return api_error(503, "database_unavailable", "قاعدة البيانات غير متاحة الآن. أعد المحاولة بعد قليل")
    return api_error(502, "database_error", "تعذّر إتمام العملية على قاعدة البيانات. أعد المحاولة بعد قليل")


def auth_unavailable() -> HTTPException:
    return api_error(502, "auth_unavailable", "خدمة الحسابات غير متاحة")


def _body(code: str, message: str) -> dict:
    return {"detail": {"code": code, "message": message}}


def _is_shaped(detail) -> bool:
    return (
        isinstance(detail, dict)
        and isinstance(detail.get("code"), str)
        and isinstance(detail.get("message"), str)
        and set(detail) == {"code", "message"}
    )


async def _http_exception(request: Request, exc: StarletteHTTPException) -> JSONResponse:
    detail = exc.detail
    if not _is_shaped(detail):
        code, message = _STATUS_MESSAGES.get(exc.status_code, (f"http_{exc.status_code}", "تعذّر تنفيذ الطلب"))
        detail = {"code": code, "message": message}
    return JSONResponse({"detail": detail}, status_code=exc.status_code, headers=getattr(exc, "headers", None))


async def _validation(request: Request, exc: RequestValidationError) -> JSONResponse:
    # Field names only: pydantic's own messages quote the input.
    fields = sorted({".".join(str(p) for p in err.get("loc", ())[1:]) or "body" for err in exc.errors()})
    message = "بيانات الطلب غير صالحة"
    if fields:
        message += ": " + "، ".join(fields)
    return JSONResponse(_body("invalid_request", message), status_code=422)


async def _database(request: Request, exc: SupabaseRestError) -> JSONResponse:
    logger.error("unhandled database error on %s: status %s", request.url.path, exc.status_code)
    mapped = database_error(exc)
    return JSONResponse({"detail": mapped.detail}, status_code=mapped.status_code)


async def _auth(request: Request, exc: gotrue.AuthError) -> JSONResponse:
    logger.error("unhandled auth error on %s: status %s", request.url.path, exc.status)
    mapped = auth_unavailable()
    return JSONResponse({"detail": mapped.detail}, status_code=mapped.status_code)


async def _unexpected(request: Request, exc: Exception) -> JSONResponse:
    logger.exception("unhandled error on %s", request.url.path)
    return JSONResponse(_body("internal_error", "حدث خطأ غير متوقع. أعد المحاولة بعد قليل"), status_code=500)


def install(app: FastAPI) -> None:
    app.add_exception_handler(StarletteHTTPException, _http_exception)
    app.add_exception_handler(RequestValidationError, _validation)
    # Safety nets: routes map these themselves; one that slips through
    # still answers in the app's shape.
    app.add_exception_handler(SupabaseRestError, _database)
    app.add_exception_handler(gotrue.AuthError, _auth)
    app.add_exception_handler(Exception, _unexpected)
