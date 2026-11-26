"""Runtime settings, read from environment variables (spec §7.4).

One image runs in every environment, so nothing environment-specific is baked in.
In `test` and `production` the app fails closed: it refuses to start when a required
setting is missing or unsafe.
"""

from __future__ import annotations

import json
from functools import lru_cache
from typing import Any, Literal

from pydantic import Field, SecretStr, field_validator, model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

Environment = Literal["production", "test", "local"]
VertexMode = Literal["real", "fake"]


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=None, extra="ignore", frozen=True)

    environment: Environment = "local"
    environment_label: str = ""
    gcp_project_id: str = ""
    firestore_database_id: str = "(default)"
    files_bucket: str = ""
    firebase_web_config: dict[str, Any] = Field(default_factory=dict)
    app_time_zone: str = "Europe/Istanbul"
    session_ttl_days: int = Field(default=7, ge=1, le=14)
    key_cookie_ttl_hours: int = Field(default=12, ge=1, le=24)
    cookie_keys: SecretStr = SecretStr("")

    vertex_mode: VertexMode = "real"
    vertex_location: str = "global"
    image_model: str = ""
    embedding_model: str = ""
    commentary_model: str = ""
    key_check_model: str = ""
    similarity_floor: float = 0.0
    similarity_ceil: float = 1.0
    calibration_version: str = "uncalibrated"

    unsplash_access_key: SecretStr = SecretStr("")
    pexels_api_key: SecretStr = SecretStr("")

    max_members_per_room: int = Field(default=50, ge=2, le=50)
    max_refusals_per_round: int = Field(default=5, ge=0)
    image_cost_estimate_usd: float = 0.04

    firebase_auth_emulator_host: str = ""
    firestore_emulator_host: str = ""
    storage_emulator_host: str = ""

    # Directory with the exported Next.js site; empty in dev (the proxy serves the dev server).
    static_dir: str = ""

    @field_validator("firebase_web_config", mode="before")
    @classmethod
    def _parse_web_config(cls, value: Any) -> Any:
        if isinstance(value, str):
            return json.loads(value) if value.strip() else {}
        return value

    @model_validator(mode="after")
    def _fail_closed(self) -> Settings:
        if self.environment == "local":
            return self
        missing = [
            name
            for name, present in (
                ("GCP_PROJECT_ID", bool(self.gcp_project_id)),
                ("FIRESTORE_DATABASE_ID", bool(self.firestore_database_id)),
                ("FILES_BUCKET", bool(self.files_bucket)),
                ("FIREBASE_WEB_CONFIG", bool(self.firebase_web_config)),
                ("COOKIE_KEYS", bool(self.cookie_keys.get_secret_value())),
            )
            if not present
        ]
        if missing:
            raise ValueError(f"Missing required settings: {', '.join(missing)}")
        emulators = [
            self.firebase_auth_emulator_host,
            self.firestore_emulator_host,
            self.storage_emulator_host,
        ]
        if any(emulators):
            raise ValueError("Emulator hosts are only allowed in the local environment")
        if self.environment == "production":
            if self.vertex_mode != "real":
                raise ValueError("VERTEX_MODE must be 'real' in production")
            if self.environment_label:
                raise ValueError("ENVIRONMENT_LABEL must be empty in production")
        return self

    @property
    def photo_search_enabled(self) -> bool:
        return bool(
            self.unsplash_access_key.get_secret_value() or self.pexels_api_key.get_secret_value()
        )


@lru_cache(maxsize=1)
def get_settings() -> Settings:
    return Settings()
