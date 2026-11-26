"""Same-origin check and security headers (spec §7.6, §7.11).

State-changing requests must carry an `Origin` header that matches the request's host.
Together with `SameSite=Strict` cookies this blocks cross-site request forgery.
"""

from __future__ import annotations

from urllib.parse import urlsplit

from starlette.middleware.base import BaseHTTPMiddleware, RequestResponseEndpoint
from starlette.requests import Request
from starlette.responses import JSONResponse, Response
from starlette.types import ASGIApp

STATE_CHANGING_METHODS = frozenset({"POST", "PUT", "PATCH", "DELETE"})


def origin_matches_host(origin: str | None, host: str | None) -> bool:
    """True when `origin` names exactly the host (and port) the request was sent to."""
    if not origin or not host or origin == "null":
        return False
    parts = urlsplit(origin)
    if parts.scheme not in ("http", "https") or not parts.netloc:
        return False
    if parts.path not in ("", "/") or parts.query or parts.fragment:
        return False
    return parts.netloc.lower() == host.lower()


def _forwarded_host(request: Request) -> str | None:
    # Cloud Run's front end sets Host to the public hostname. The local proxy is
    # configured to preserve Host, so the header is authoritative in every environment.
    return request.headers.get("host")


class SameOriginMiddleware(BaseHTTPMiddleware):
    async def dispatch(self, request: Request, call_next: RequestResponseEndpoint) -> Response:
        if request.method in STATE_CHANGING_METHODS and not origin_matches_host(
            request.headers.get("origin"), _forwarded_host(request)
        ):
            return JSONResponse(status_code=403, content={"error": {"code": "originMismatch"}})
        return await call_next(request)


class SecurityHeadersMiddleware(BaseHTTPMiddleware):
    def __init__(self, app: ASGIApp, *, csp: str, hsts: bool) -> None:
        super().__init__(app)
        self._csp = csp
        self._hsts = hsts

    async def dispatch(self, request: Request, call_next: RequestResponseEndpoint) -> Response:
        response = await call_next(request)
        headers = response.headers
        headers.setdefault("X-Content-Type-Options", "nosniff")
        headers.setdefault("Referrer-Policy", "strict-origin-when-cross-origin")
        # Stricter values break the Google sign-in popup.
        headers.setdefault("Cross-Origin-Opener-Policy", "same-origin-allow-popups")
        headers.setdefault("Content-Security-Policy", self._csp)
        if self._hsts:
            headers.setdefault("Strict-Transport-Security", "max-age=31536000; includeSubDomains")
        return response


def build_csp(*, auth_domain: str, local: bool) -> str:
    """CSP allowing only what the app uses. See docs/decisions.md for 'unsafe-inline'."""
    connect = [
        "'self'",
        "https://identitytoolkit.googleapis.com",
        "https://securetoken.googleapis.com",
        "https://firestore.googleapis.com",
    ]
    frames = ["'self'"]
    if auth_domain:
        frames.append(f"https://{auth_domain}")
    scripts = ["'self'", "'unsafe-inline'", "https://apis.google.com"]
    if local:
        # Emulators and Next.js hot reload run on localhost.
        connect += ["http://localhost:*", "ws://localhost:*"]
        frames.append("http://localhost:*")
        scripts.append("'unsafe-eval'")
    img = [
        "'self'",
        "data:",
        "blob:",
        "https://images.unsplash.com",
        "https://images.pexels.com",
        "https://lh3.googleusercontent.com",
    ]
    directives = {
        "default-src": ["'self'"],
        "script-src": scripts,
        "style-src": ["'self'", "'unsafe-inline'"],
        "img-src": img,
        "font-src": ["'self'"],
        "connect-src": connect,
        "frame-src": frames,
        "object-src": ["'none'"],
        "base-uri": ["'self'"],
        "form-action": ["'self'"],
        "frame-ancestors": ["'none'"],
    }
    return "; ".join(f"{k} {' '.join(v)}" for k, v in directives.items())
