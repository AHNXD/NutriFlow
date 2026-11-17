"""Supabase Auth's admin API as the admin routes use it: which refusals
mean "email taken", and finding a user by email."""

import asyncio

import httpx
import pytest

from app import gotrue
from app.config import Settings


@pytest.fixture
def auth_answers(monkeypatch):
    s = Settings(supabase_url="http://supabase.test", supabase_service_role_key="x", supabase_anon_key="anon")
    monkeypatch.setattr(gotrue, "get_settings", lambda: s)
    seen = []
    real = httpx.AsyncClient

    def answer_with(handler):

        def recording(request):
            seen.append(request)
            return handler(request)

        def factory(*args, **kwargs):
            return real(*args, transport=httpx.MockTransport(recording), **kwargs)

        monkeypatch.setattr(gotrue.httpx, "AsyncClient", factory)
        return seen

    return answer_with


def run(coro):
    return asyncio.new_event_loop().run_until_complete(coro)


@pytest.mark.parametrize(
    "answer",
    [
        httpx.Response(422, json={"code": 422, "error_code": "email_exists", "msg": "already registered"}),
        httpx.Response(422, json={"code": 422, "msg": "A user with this email address has already been registered"}),
        httpx.Response(400, json={"msg": "User already registered"}),
    ],
)
def test_a_registered_email_is_409(auth_answers, answer):
    auth_answers(lambda request: answer)
    with pytest.raises(gotrue.AuthError) as e:
        run(gotrue.admin_create_user("a@x.io", "pw-123456789"))
    assert e.value.status == 409


@pytest.mark.parametrize(
    "answer",
    [
        httpx.Response(422, json={"code": 422, "error_code": "weak_password", "msg": "Password should contain"}),
        httpx.Response(422, json={"code": 422, "error_code": "validation_failed", "msg": "Unable to validate"}),
    ],
)
def test_other_refusals_are_not_a_taken_email(auth_answers, answer):
    auth_answers(lambda request: answer)
    with pytest.raises(gotrue.AuthError) as e:
        run(gotrue.admin_create_user("a@x.io", "pw-123456789"))
    assert e.value.status != 409


def test_find_user_by_email_matches_exactly_across_pages(auth_answers):
    def handler(request):
        page = int(request.url.params.get("page", "1"))
        per_page = int(request.url.params["per_page"])
        assert request.url.params["filter"] == "a@x.io"
        if page == 1:
            users = [{"id": f"u{i}", "email": f"xa@x.io{i}"} for i in range(per_page)]
        elif page == 2:
            users = [{"id": "u-x", "email": "ba@x.io"}, {"id": "u-a", "email": "A@x.io"}]
        else:
            users = []
        return httpx.Response(200, json={"users": users, "aud": "authenticated"})

    seen = auth_answers(handler)
    assert run(gotrue.admin_find_user_by_email("a@x.io"))["id"] == "u-a"
    assert all(r.headers["apikey"] == "x" for r in seen)


def test_find_user_by_email_none_and_failures(auth_answers):
    auth_answers(lambda request: httpx.Response(200, json={"users": []}))
    assert run(gotrue.admin_find_user_by_email("a@x.io")) is None
    for answer in (httpx.Response(500, text="boom"), httpx.Response(200, text="nope"), httpx.Response(200, json=[1])):
        auth_answers(lambda request, a=answer: a)
        with pytest.raises(gotrue.AuthError) as e:
            run(gotrue.admin_find_user_by_email("a@x.io"))
        assert e.value.status == 502
