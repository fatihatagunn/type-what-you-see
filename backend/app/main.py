"""Application factory: API routers, then the static site (spec §7.2)."""

from __future__ import annotations

import logging

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse

from app.api import system
from app.config import Settings, get_settings
from app.logging_setup import configure_logging
from app.static_site import StaticSite
from app.web_security import SameOriginMiddleware, SecurityHeadersMiddleware, build_csp

logger = logging.getLogger("twys")


def _validation_fields(exc: RequestValidationError) -> dict[str, str]:
    """422 bodies carry error keys only, never text (spec §7.5.1)."""
    fields: dict[str, str] = {}
    for err in exc.errors():
        loc = [str(p) for p in err.get("loc", ()) if p not in ("body", "query", "path")]
        key = ".".join(loc) or "_"
        ctx = err.get("ctx") or {}
        fields[key] = str(ctx.get("error_key") or err.get("type", "invalid"))
    return fields


def create_app(settings: Settings | None = None) -> FastAPI:
    settings = settings or get_settings()
    configure_logging()

    app = FastAPI(
        title="Type What You See API",
        version="0.1.0",
        docs_url="/api/docs" if settings.environment == "local" else None,
        redoc_url=None,
        openapi_url="/api/openapi.json" if settings.environment == "local" else None,
    )
    app.dependency_overrides[get_settings] = lambda: settings

    auth_domain = str(settings.firebase_web_config.get("authDomain", ""))
    app.add_middleware(SameOriginMiddleware)
    app.add_middleware(
        SecurityHeadersMiddleware,
        csp=build_csp(auth_domain=auth_domain, local=settings.environment == "local"),
        hsts=settings.environment != "local",
    )

    @app.exception_handler(RequestValidationError)
    async def _on_validation(_: Request, exc: RequestValidationError) -> JSONResponse:
        return JSONResponse(
            status_code=422,
            content={"error": {"code": "validation", "fields": _validation_fields(exc)}},
        )

    app.include_router(system.router)

    @app.api_route(
        "/api/{rest:path}",
        methods=["GET", "POST", "PUT", "PATCH", "DELETE"],
        include_in_schema=False,
    )
    async def _api_not_found(rest: str) -> JSONResponse:
        return JSONResponse(status_code=404, content={"error": {"code": "notFound"}})

    if settings.static_dir or settings.environment == "local":
        app.mount("/", StaticSite(settings.static_dir or None), name="site")

    logger.info(
        "app started",
        extra={"environment": settings.environment, "vertexMode": settings.vertex_mode},
    )
    return app
