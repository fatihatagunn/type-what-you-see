"""Public system endpoints: liveness and runtime configuration (spec §7.4, §7.9)."""

from __future__ import annotations

from datetime import UTC, datetime
from typing import Annotated

from fastapi import APIRouter, Depends
from pydantic import BaseModel, ConfigDict, Field
from pydantic.alias_generators import to_camel

from app.config import Settings, get_settings

router = APIRouter()


class CamelModel(BaseModel):
    model_config = ConfigDict(alias_generator=to_camel, populate_by_name=True)


class FirebaseWebConfig(CamelModel):
    api_key: str = ""
    auth_domain: str = ""
    project_id: str = ""
    app_id: str = ""


class EmulatorHosts(CamelModel):
    auth: str
    firestore: str
    storage: str


class PublicConfig(CamelModel):
    environment: str
    environment_label: str
    firebase: FirebaseWebConfig
    firestore_database_id: str
    time_zone: str
    server_time: datetime
    photo_search_enabled: bool
    image_cost_estimate_usd: float
    emulators: EmulatorHosts | None = Field(default=None)


class Health(BaseModel):
    status: str


@router.get("/api/health", response_model=Health, tags=["system"])
async def health() -> Health:
    return Health(status="ok")


@router.get(
    "/api/public-config",
    response_model=PublicConfig,
    response_model_by_alias=True,
    response_model_exclude_none=True,
    tags=["system"],
)
async def public_config(settings: Annotated[Settings, Depends(get_settings)]) -> PublicConfig:
    web = settings.firebase_web_config
    emulators = None
    if settings.environment == "local":
        # Browsers reach the emulators through the published localhost ports.
        emulators = EmulatorHosts(
            auth="http://localhost:9299",
            firestore="localhost:8281",
            storage="localhost:9399",
        )
    return PublicConfig(
        environment=settings.environment,
        environment_label=settings.environment_label,
        firebase=FirebaseWebConfig(
            api_key=str(web.get("apiKey", "")),
            auth_domain=str(web.get("authDomain", "")),
            project_id=str(web.get("projectId", settings.gcp_project_id)),
            app_id=str(web.get("appId", "")),
        ),
        firestore_database_id=settings.firestore_database_id,
        time_zone=settings.app_time_zone,
        server_time=datetime.now(UTC),
        photo_search_enabled=settings.photo_search_enabled,
        image_cost_estimate_usd=settings.image_cost_estimate_usd,
        emulators=emulators,
    )
