"""Audit findings M2 (render limits, per-account limits), M4 (the fetch
policy and fetcher), L3 (API docs) and L7 (CORS), at the service."""

import base64
import copy
import io
import json
import threading
import time
import urllib.request

import httpx
import pytest
from fastapi.testclient import TestClient
from PIL import Image

from app import access, fetch_policy, logo_image, main, plan_limits
from app.config import Settings
from app.pdf_renderer import render_plan_pdf
from app.routers import plan_pdf

PLAN_ID = "6f1c2a3e-1111-4c4c-9a9a-000000000001"
BASE = {
    "plan": {
        "id": PLAN_ID,
        "patient_name": "سارة",
        "dietitian_name": "د",
        "pdf_layout": "fresh_ink",
        "duration_days": 1,
    },
    "dietitian": {},
    "days": [],
    "drinks": [],
    "supplements": [],
    "allowed_foods": [],
    "forbidden_foods": [],
}


def jwt(sub: str, nonce: str = "") -> str:
    """A token shaped like Supabase's (header.payload.signature). The
    service never checks the signature itself: Supabase did, in the access
    check, before the claims are read."""

    def part(obj):
        return base64.urlsafe_b64encode(json.dumps(obj).encode()).decode().rstrip("=")

    return f"{part({'alg': 'HS256'})}.{part({'sub': sub, 'role': 'authenticated', 'n': nonce})}.sig"


@pytest.fixture
def api(monkeypatch):
    s = Settings(supabase_url="http://supabase.test", supabase_service_role_key="x", supabase_anon_key="anon")
    monkeypatch.setattr(access, "get_settings", lambda: s)
    state = {"context": copy.deepcopy(BASE), "rendered": 0}

    async def visible(plan_id, token):
        return [plan_id]

    async def fake_context(plan_id):
        return copy.deepcopy(state["context"])

    def fake_render(context):
        state["rendered"] += 1
        return b"%PDF-1.7 fake"

    monkeypatch.setattr(access, "_visible_plan_ids", visible)
    monkeypatch.setattr(plan_pdf.plan_repository, "get_plan_pdf_context", fake_context)
    monkeypatch.setattr(plan_pdf, "render_plan_pdf", fake_render)
    plan_pdf.pdf_limiter.reset()
    plan_pdf._exporting.clear()
    yield monkeypatch, state
    plan_pdf.pdf_limiter.reset()
    plan_pdf._exporting.clear()


def post(client, token):
    return client.post("/generate-plan-pdf", json={"plan_id": PLAN_ID}, headers={"Authorization": f"Bearer {token}"})


# ------------------------------------------------- M2: per-account limits


def test_a_fresh_token_does_not_reset_the_accounts_limit(api):
    # The auditor's bypass: the limiter was keyed on the token, so a
    # refreshed session (a new token) started from zero.
    client = TestClient(main.app)
    codes = [post(client, jwt("user-a", nonce=str(i))).status_code for i in range(20)]
    assert codes == [200] * 20
    r = post(client, jwt("user-a", nonce="brand-new"))
    assert r.status_code == 429 and r.json()["detail"]["code"] == "rate_limited"
    # Another account is not affected.
    assert post(client, jwt("user-b")).status_code == 200


def test_one_export_at_a_time_per_account(api):
    monkeypatch, _ = api
    started, release = threading.Event(), threading.Event()

    def slow_render(context):
        started.set()
        release.wait(10)
        return b"%PDF-1.7 slow"

    monkeypatch.setattr(plan_pdf, "render_plan_pdf", slow_render)
    first = {}
    t = threading.Thread(target=lambda: first.setdefault("r", post(TestClient(main.app), jwt("user-a", "1"))))
    t.start()
    assert started.wait(10)
    try:
        second = post(TestClient(main.app), jwt("user-a", "2"))
        assert second.status_code == 429
        assert second.json()["detail"]["code"] == "export_in_progress"
    finally:
        release.set()
        t.join(10)
    assert first["r"].status_code == 200
    # Once it is done, the account can export again.
    assert post(TestClient(main.app), jwt("user-a", "3")).status_code == 200


def test_another_account_is_not_held_by_a_running_export(api):
    monkeypatch, _ = api
    started, release = threading.Event(), threading.Event()

    def slow_render(context):
        started.set()
        release.wait(10)
        return b"%PDF-1.7 slow"

    monkeypatch.setattr(plan_pdf, "render_plan_pdf", slow_render)
    t = threading.Thread(target=lambda: post(TestClient(main.app), jwt("user-a")))
    t.start()
    assert started.wait(10)
    try:
        monkeypatch.setattr(plan_pdf, "render_plan_pdf", lambda ctx: b"%PDF-1.7 fast")
        assert post(TestClient(main.app), jwt("user-b")).status_code == 200
    finally:
        release.set()
        t.join(10)


def test_the_caller_key_is_the_token_subject():
    assert access.caller_key(jwt("abc")) == "user:abc"
    assert access.caller_key(jwt("abc", "x")) == access.caller_key(jwt("abc", "y"))
    # Not a JWT: the token's hash, never the token.
    key = access.caller_key("opaque-token")
    assert key.startswith("token:") and "opaque-token" not in key


# ------------------------------------------------- M2: size before render


def _day(n, meals=0, foods=0):
    return {
        "id": f"d{n}",
        "day_number": n,
        "meals": [{"meal_type": "lunch", "custom_name": f"m{i}"} for i in range(meals)],
        "foods": [{"meal_type": "lunch", "name": f"f{i}"} for i in range(foods)],
    }


@pytest.mark.parametrize(
    "change",
    [
        lambda c: c.update(days=[_day(1, meals=5000)]),  # the auditor's 5,000 meals
        lambda c: c.update(days=[_day(1, meals=41)]),
        lambda c: c.update(days=[_day(1, foods=61)]),
        lambda c: c.update(days=[_day(n) for n in range(1, 33)]),
        lambda c: c.update(drinks=[{"name": "d"}] * 51),
        lambda c: c.update(allowed_foods=[{"item": "x"}] * 301),
        lambda c: c["plan"].update(general_notes="x" * (20 * 1024 * 1024)),  # the auditor's 20 MB note
    ],
)
def test_an_oversized_plan_is_refused_before_rendering(api, change):
    _, state = api
    change(state["context"])
    r = post(TestClient(main.app), jwt("user-a"))
    assert r.status_code == 413
    assert r.json()["detail"]["code"] == "plan_too_large"
    assert state["rendered"] == 0
    assert "xxxx" not in r.text


def test_a_full_month_plan_is_within_the_limits():
    ctx = copy.deepcopy(BASE)
    ctx["days"] = [_day(n, meals=40, foods=60) for n in range(1, 32)]
    for day in ctx["days"]:
        for meal in day["meals"]:
            meal["custom_ingredients"] = [{"item": "مكوّن " * 5, "amount": "100", "unit": "غ"}] * 8
    assert plan_limits.too_large(ctx) is None


def test_a_render_timeout_is_504_and_a_busy_service_503(api):
    monkeypatch, _ = api
    from app import render_sandbox

    def timeout(ctx):
        raise render_sandbox.RenderTimeout()

    def busy(ctx):
        raise render_sandbox.Busy()

    client = TestClient(main.app)
    monkeypatch.setattr(plan_pdf, "render_plan_pdf", timeout)
    r = post(client, jwt("user-a"))
    assert r.status_code == 504 and r.json()["detail"]["code"] == "pdf_render_timeout"
    monkeypatch.setattr(plan_pdf, "render_plan_pdf", busy)
    r = post(client, jwt("user-a"))
    assert r.status_code == 503 and r.json()["detail"]["code"] == "pdf_busy"
    # The account is free again after a failed export.
    assert plan_pdf._exporting == set()


def test_the_route_renders_through_the_sandbox_by_default():
    from app import render_sandbox

    assert plan_pdf.render_plan_pdf is render_sandbox.render_plan_pdf


# ------------------------------------------------- M4: the fetch policy


@pytest.fixture
def project(monkeypatch):
    s = Settings(supabase_url="https://proj.supabase.co", supabase_service_role_key="x")
    monkeypatch.setattr(fetch_policy, "get_settings", lambda: s)


P = "https://proj.supabase.co/storage/v1/object/public/"


@pytest.mark.parametrize(
    "url",
    [
        P + "../../../auth/v1/settings",
        P + "%2e%2e/%2e%2e/%2e%2e/rest/v1/plans",
        P + "recipe-images/../../sign/x",
        P + "recipe-images/u/./r.jpg",
        P + "recipe-images/u/%2E%2E/r.jpg",
        P + "recipe-images/u%2fr.jpg",
        P + "recipe-images/u%5cr.jpg",
        P + "recipe-images/%252e%252e/x",
        P + "recipe-images//r.jpg",
        P + "recipe-images/u/r.jpg#frag",
        P + "other-bucket/u/r.jpg",
        P + "recipe-images",
        "https://proj.supabase.co@evil.com/storage/v1/object/public/recipe-images/x.jpg",
        "https://proj.supabase.co\\@evil.com/storage/v1/object/public/recipe-images/x.jpg",
        "https://proj.supabase.co:8443/storage/v1/object/public/recipe-images/x.jpg",
        "https://proj.supabase.co:bad/storage/v1/object/public/recipe-images/x.jpg",
        "https://proj.supabase.co/storage/v1/object/public/recipe-images/u/r .jpg",
    ],
)
def test_the_auditors_paths_are_refused(project, url):
    assert fetch_policy.allowed_image_url(url) is False


@pytest.mark.parametrize(
    "url",
    [
        P + "recipe-images/u/r.jpg",
        P + "recipe-images/u/r.jpg?t=17",
        P + "dietitian-logo/u/logo.png",
        "https://proj.supabase.co:443/storage/v1/object/public/recipe-images/x.jpg",
        "https://PROJ.supabase.co/storage/v1/object/public/recipe-images/x.jpg",
        P + "recipe-images/u/%D8%B5%D9%88%D8%B1%D8%A9.jpg",  # an Arabic file name
    ],
)
def test_storage_images_are_still_allowed(project, url):
    assert fetch_policy.allowed_image_url(url) is True


def _png(size=(4, 4)):
    buf = io.BytesIO()
    Image.new("RGB", size, (200, 10, 10)).save(buf, format="PNG")
    return buf.getvalue()


def serve(monkeypatch, handler):
    """httpx.stream answered by [handler]; records the requests."""
    seen = []
    real_client = httpx.Client

    def stream(method, url, **kw):
        def recorded(request):
            seen.append(request)
            return handler(request)

        follow = kw.pop("follow_redirects", False)
        client = real_client(transport=httpx.MockTransport(recorded), follow_redirects=follow)
        return client.stream(method, url, **kw)

    monkeypatch.setattr(fetch_policy.httpx, "stream", stream)
    return seen


GOOD = P + "recipe-images/u/r.jpg"


def test_a_redirect_is_not_followed(project, monkeypatch):
    seen = serve(
        monkeypatch,
        lambda req: httpx.Response(302, headers={"Location": "http://169.254.169.254/latest/meta-data/"}),
    )
    with pytest.raises(httpx.HTTPStatusError):
        fetch_policy.fetch_image(GOOD)
    assert [str(r.url) for r in seen] == [GOOD]


def test_only_image_bytes_get_through(project, monkeypatch):
    serve(monkeypatch, lambda req: httpx.Response(200, headers={"content-type": "text/html"}, content=b"<h1>x</h1>"))
    with pytest.raises(ValueError):
        fetch_policy.fetch_image(GOOD)
    # Says it is an image, is not one (e.g. a TIFF/EPS/PSD for another decoder).
    serve(monkeypatch, lambda req: httpx.Response(200, headers={"content-type": "image/png"}, content=b"II*\x00rest"))
    with pytest.raises(ValueError):
        fetch_policy.fetch_image(GOOD)
    png = _png()
    serve(monkeypatch, lambda req: httpx.Response(200, headers={"content-type": "image/jpeg"}, content=png))
    assert fetch_policy.fetch_image(GOOD) == (png, "image/png")  # the type comes from the bytes


def test_an_oversized_image_is_cut_off(project, monkeypatch):
    big = _png() + b"\x00" * (fetch_policy.MAX_IMAGE_BYTES + 1)
    serve(monkeypatch, lambda req: httpx.Response(200, headers={"content-type": "image/png"}, content=big))
    with pytest.raises(ValueError):
        fetch_policy.fetch_image(GOOD)


def test_the_fetcher_never_asks_a_refused_url(project, monkeypatch):
    seen = serve(monkeypatch, lambda req: httpx.Response(200, headers={"content-type": "image/png"}, content=_png()))
    for url in (P + "recipe-images/../../sign/x", "http://169.254.169.254/", "file:///etc/passwd"):
        with pytest.raises(ValueError):
            fetch_policy.safe_url_fetcher(url)
    assert seen == []


def test_data_uris_must_be_raster_images(project):
    good = "data:image/png;base64," + base64.b64encode(_png()).decode()
    assert fetch_policy.safe_url_fetcher(good).content_type == "image/png"
    for bad in (
        "data:text/html;base64," + base64.b64encode(b"<script>").decode(),
        "data:image/svg+xml;base64," + base64.b64encode(b"<svg/>").decode(),
        "data:image/png;base64," + base64.b64encode(b"II*\x00tiff").decode(),
        "data:image/png,rawbytes",
    ):
        with pytest.raises(ValueError):
            fetch_policy.safe_url_fetcher(bad)


def test_local_files_stay_inside_the_app(project):
    css = (fetch_policy.APP_DIR / "templates" / "shared.css").as_uri()
    answer = fetch_policy.safe_url_fetcher(css)
    assert answer.content_type == "text/css" and answer.read()
    for url in (
        "file:///etc/passwd",
        (fetch_policy.APP_DIR / "templates").as_uri() + "/../../../../etc/passwd",
        (fetch_policy.APP_DIR / "templates").as_uri() + "/%2e%2e/%2e%2e/%2e%2e/%2e%2e/etc/passwd",
    ):
        with pytest.raises(ValueError):
            fetch_policy.safe_url_fetcher(url)


def test_one_document_has_an_image_budget(project, monkeypatch):
    serve(monkeypatch, lambda req: httpx.Response(200, headers={"content-type": "image/png"}, content=_png()))
    fetcher = fetch_policy.SafeURLFetcher()
    monkeypatch.setattr(fetch_policy, "MAX_RENDER_IMAGES", 3)
    for i in range(3):
        fetcher.fetch(P + f"recipe-images/u/{i}.png")
    with pytest.raises(ValueError):
        fetcher.fetch(P + "recipe-images/u/4.png")


def test_weasyprint_loads_images_through_the_policy_only(project, monkeypatch):
    # WeasyPrint's own fetcher (urllib, redirects followed) must never run.
    def forbidden(*a, **k):
        raise AssertionError("WeasyPrint's urllib fetcher was used")

    monkeypatch.setattr(urllib.request.OpenerDirector, "open", forbidden)
    seen = serve(monkeypatch, lambda req: httpx.Response(200, headers={"content-type": "image/png"}, content=_png()))
    ctx = copy.deepcopy(BASE)
    ctx["plan"]["pdf_layout"] = "aurora"
    ctx["days"] = [
        {
            "id": "d1",
            "day_number": 1,
            "meals": [
                {"meal_type": "lunch", "custom_name": "غداء", "custom_image_url": GOOD},
                {"meal_type": "dinner", "custom_name": "عشاء", "custom_image_url": P + "recipe-images/../../sign/x"},
            ],
        }
    ]
    pdf = render_plan_pdf(ctx)
    assert pdf.startswith(b"%PDF-")
    assert [str(r.url) for r in seen] == [GOOD]


def test_the_logo_is_decoded_only_as_jpeg_png_or_webp(project, monkeypatch):
    buf = io.BytesIO()
    Image.new("RGB", (4, 4)).save(buf, format="GIF")
    serve(monkeypatch, lambda req: httpx.Response(200, headers={"content-type": "image/gif"}, content=buf.getvalue()))
    logo_image._fetch_transparent_logo.cache_clear()
    url = P + "dietitian-logo/u/logo.gif"
    # Refused before any decoder: the export falls back to the plain URL,
    # which the renderer's fetcher refuses the same way.
    assert logo_image.transparent_logo_uri(url) == url
    with pytest.raises(ValueError):
        fetch_policy.safe_url_fetcher(url)
    logo_image._fetch_transparent_logo.cache_clear()


# ------------------------------------------------- L3: API docs


@pytest.mark.parametrize("path", ["/docs", "/redoc", "/openapi.json"])
def test_the_api_docs_are_off_by_default(path):
    assert Settings.model_fields["enable_api_docs"].default is False
    assert TestClient(main.create_app(Settings())).get(path).status_code == 404
    assert TestClient(main.app).get(path).status_code == 404


def test_the_api_docs_can_be_turned_on_for_development():
    client = TestClient(main.create_app(Settings(enable_api_docs=True)))
    assert client.get("/openapi.json").status_code == 200
    assert client.get("/docs").status_code == 200


# ------------------------------------------------- L7: CORS


def preflight(app, origin):
    return TestClient(app).options(
        "/admin/dietitians",
        headers={
            "Origin": origin,
            "Access-Control-Request-Method": "POST",
            "Access-Control-Request-Headers": "authorization",
        },
    )


def test_no_browser_origin_is_allowed_by_default():
    assert Settings.model_fields["allowed_origins"].default == ""
    r = preflight(main.create_app(Settings()), "https://evil.example")
    assert "access-control-allow-origin" not in r.headers
    r = TestClient(main.create_app(Settings())).get("/health", headers={"Origin": "https://evil.example"})
    assert r.status_code == 200 and "access-control-allow-origin" not in r.headers


def test_listed_origins_only(monkeypatch):
    monkeypatch.setenv("ALLOWED_ORIGINS", "https://app.example.com, http://localhost:5000")
    app = main.create_app(Settings())
    assert preflight(app, "https://app.example.com").headers["access-control-allow-origin"] == "https://app.example.com"
    assert preflight(app, "http://localhost:5000").headers["access-control-allow-origin"] == "http://localhost:5000"
    assert "access-control-allow-origin" not in preflight(app, "https://evil.example").headers
    r = TestClient(app).get("/health", headers={"Origin": "https://app.example.com"})
    assert r.headers["access-control-allow-origin"] == "https://app.example.com"
    assert "access-control-allow-credentials" not in r.headers


def test_a_wildcard_must_be_asked_for():
    app = main.create_app(Settings(allowed_origins="*"))
    assert preflight(app, "https://anything.example").headers["access-control-allow-origin"] == "*"


@pytest.mark.parametrize(
    "value",
    ["app.example.com", "http://app.example.com", "https://app.example.com/path", "*, https://a.example", "ftp://x"],
)
def test_a_mistyped_origin_stops_the_start(value):
    with pytest.raises(ValueError):
        Settings(allowed_origins=value)


def test_a_slow_export_does_not_block_health(api):
    monkeypatch, _ = api
    release = threading.Event()
    monkeypatch.setattr(plan_pdf, "render_plan_pdf", lambda ctx: release.wait(10) and b"%PDF-1.7")
    client = TestClient(main.app)
    t = threading.Thread(target=lambda: post(client, jwt("user-a")))
    t.start()
    time.sleep(0.2)
    try:
        assert client.get("/health").status_code == 200
    finally:
        release.set()
        t.join(10)
