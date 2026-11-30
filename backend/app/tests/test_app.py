from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from app.config import Settings
from app.main import create_app
from app.web_security import origin_matches_host


@pytest.fixture
def client(tmp_path: Path) -> TestClient:
    site = tmp_path / "out"
    for locale in ("tr", "en"):
        (site / locale / "room").mkdir(parents=True)
        (site / locale / "index.html").write_text(f"<html>{locale}</html>")
        (site / locale / "room" / "index.html").write_text(f"<html>room {locale}</html>")
        (site / locale / "404.html").write_text("nope")
    (site / "_next" / "static").mkdir(parents=True)
    (site / "_next" / "static" / "app.js").write_text("js")
    (site / "favicon.ico").write_bytes(b"ico")
    settings = Settings(environment="local", environment_label="local", static_dir=str(site))
    return TestClient(create_app(settings), base_url="http://localhost:8080")


def test_health(client: TestClient) -> None:
    assert client.get("/api/health").json() == {"status": "ok"}


def test_public_config_shape(client: TestClient) -> None:
    body = client.get("/api/public-config").json()
    assert body["environment"] == "local"
    assert body["environmentLabel"] == "local"
    assert body["timeZone"] == "Europe/Istanbul"
    assert set(body["firebase"]) == {"apiKey", "authDomain", "projectId", "appId"}
    assert "serverTime" in body
    assert body["emulators"]["auth"].startswith("http://localhost")


def test_unknown_api_path_is_json_404(client: TestClient) -> None:
    res = client.get("/api/nope")
    assert res.status_code == 404
    assert res.json() == {"error": {"code": "notFound"}}


def test_state_changing_request_needs_matching_origin(client: TestClient) -> None:
    assert client.post("/api/nope").status_code == 403
    assert client.post("/api/nope", headers={"Origin": "https://evil.example"}).status_code == 403
    res = client.post("/api/nope", headers={"Origin": "http://localhost:8080"})
    assert res.status_code == 404


@pytest.mark.parametrize(
    ("origin", "host", "ok"),
    [
        ("https://a.run.app", "a.run.app", True),
        ("https://A.run.app", "a.run.app", True),
        ("https://a.run.app/", "a.run.app", True),
        ("https://a.run.app.evil.com", "a.run.app", False),
        ("https://a.run.app/path", "a.run.app", False),
        ("null", "a.run.app", False),
        (None, "a.run.app", False),
        ("ftp://a.run.app", "a.run.app", False),
        ("http://localhost:8080", "localhost:8080", True),
        ("http://localhost:3000", "localhost:8080", False),
    ],
)
def test_origin_matches_host(origin: str | None, host: str, ok: bool) -> None:
    assert origin_matches_host(origin, host) is ok


def test_security_headers(client: TestClient) -> None:
    headers = client.get("/api/health").headers
    assert headers["x-content-type-options"] == "nosniff"
    assert headers["cross-origin-opener-policy"] == "same-origin-allow-popups"
    assert "frame-ancestors 'none'" in headers["content-security-policy"]


def test_pages_redirect_to_user_language(client: TestClient) -> None:
    res = client.get("/room/?id=abc", headers={"Accept-Language": "en"}, follow_redirects=False)
    assert res.status_code == 302
    assert res.headers["location"] == "/en/room/?id=abc"
    client.cookies.set("twys_locale", "tr")
    res = client.get("/en/room/", follow_redirects=False)
    assert res.headers["location"] == "/tr/room/"
    res = client.get("/tr/room/", follow_redirects=False)
    assert res.status_code == 200
    assert res.text == "<html>room tr</html>"
    assert res.headers["cache-control"] == "no-cache"


def test_static_assets_and_404(client: TestClient) -> None:
    res = client.get("/_next/static/app.js")
    assert "immutable" in res.headers["cache-control"]
    assert client.get("/favicon.ico").content == b"ico"
    assert client.get("/tr/missing/").status_code == 404
    assert client.get("/../../etc/passwd.txt").status_code == 404
