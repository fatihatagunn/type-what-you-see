from typing import Any

import pytest
from pydantic import ValidationError

from app.config import Settings

COMPLETE: dict[str, Any] = {
    "gcp_project_id": "p",
    "files_bucket": "b",
    "firebase_web_config": '{"apiKey": "x", "authDomain": "p.firebaseapp.com"}',
    "cookie_keys": '{"k1": "secret"}',
}


def test_local_needs_nothing() -> None:
    assert Settings(environment="local").environment == "local"


@pytest.mark.parametrize("env", ["test", "production"])
def test_fails_closed_when_required_settings_missing(env: str) -> None:
    with pytest.raises(ValidationError, match="COOKIE_KEYS"):
        Settings(environment=env, **{**COMPLETE, "cookie_keys": ""})


def test_production_refuses_fake_vertex_and_label() -> None:
    with pytest.raises(ValidationError, match="VERTEX_MODE"):
        Settings(environment="production", vertex_mode="fake", **COMPLETE)
    with pytest.raises(ValidationError, match="ENVIRONMENT_LABEL"):
        Settings(environment="production", environment_label="PR #1", **COMPLETE)


def test_test_env_allows_fake_vertex_and_label() -> None:
    s = Settings(environment="test", vertex_mode="fake", environment_label="PR #1", **COMPLETE)
    assert s.firebase_web_config["apiKey"] == "x"


def test_emulators_refused_outside_local() -> None:
    with pytest.raises(ValidationError, match="Emulator"):
        Settings(environment="test", firestore_emulator_host="x:1", **COMPLETE)


def test_photo_search_disabled_without_keys() -> None:
    assert Settings().photo_search_enabled is False
    assert Settings(pexels_api_key="k").photo_search_enabled is True
