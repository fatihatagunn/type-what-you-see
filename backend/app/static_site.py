"""Serves the exported Next.js site with locale redirects and cache headers (spec §7.2)."""

from __future__ import annotations

from pathlib import Path

from starlette.requests import Request
from starlette.responses import FileResponse, RedirectResponse, Response
from starlette.types import Receive, Scope, Send

from app.domain.locale import LOCALE_COOKIE, localized_redirect_target, resolve_locale

IMMUTABLE = "public, max-age=31536000, immutable"
NO_CACHE = "no-cache"


class StaticSite:
    """ASGI app: `/_next/static/*` and assets as files, pages under `/{locale}/…`."""

    def __init__(self, root: str | Path | None) -> None:
        # Without a root (local dev) it only redirects; the dev server serves the pages.
        self.root = Path(root).resolve() if root else None

    def _file(self, rel: str) -> Path | None:
        if self.root is None:
            return None
        candidate = (self.root / rel.lstrip("/")).resolve()
        if not candidate.is_relative_to(self.root):
            return None
        return candidate if candidate.is_file() else None

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        request = Request(scope)
        response = self._respond(request)
        await response(scope, receive, send)

    def _respond(self, request: Request) -> Response:
        if request.method not in ("GET", "HEAD"):
            return Response(status_code=405)
        path = request.url.path
        if path.startswith("/_next/static/"):
            found = self._file(path)
            if found is None:
                return Response(status_code=404)
            return FileResponse(found, headers={"Cache-Control": IMMUTABLE})

        last = path.rsplit("/", 1)[-1]
        if "." in last and not last.endswith(".html"):
            # Plain assets (favicon, logo, fonts, RSC payloads); no locale logic.
            found = self._file(path)
            if found is None:
                return Response(status_code=404)
            return FileResponse(found, headers={"Cache-Control": NO_CACHE})

        locale = resolve_locale(
            request.cookies.get(LOCALE_COOKIE), request.headers.get("accept-language")
        )
        target = localized_redirect_target(path, request.url.query, locale)
        if target is not None:
            return RedirectResponse(target, status_code=302, headers={"Cache-Control": NO_CACHE})

        page = self._file(path.rstrip("/") + "/index.html") or self._file(path)
        if page is not None:
            return FileResponse(page, headers={"Cache-Control": NO_CACHE})
        not_found = self._file(f"{locale}/404.html") or self._file("404.html")
        if not_found is not None:
            return FileResponse(not_found, status_code=404, headers={"Cache-Control": NO_CACHE})
        return Response(status_code=404)
