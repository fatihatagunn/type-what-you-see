import pytest

from app.domain.locale import (
    localized_redirect_target,
    parse_accept_language,
    resolve_locale,
    split_locale_prefix,
)


@pytest.mark.parametrize(
    ("header", "expected"),
    [
        (None, None),
        ("", None),
        ("de-DE,de;q=0.9", None),
        ("en-US,en;q=0.9,tr;q=0.8", "en"),
        ("tr-TR,tr;q=0.9,en;q=0.8", "tr"),
        ("de;q=1, en;q=0.5, tr;q=0.7", "tr"),
        ("en;q=0, tr;q=0.1", "tr"),
        ("en;q=bad, tr", "tr"),
    ],
)
def test_parse_accept_language(header: str | None, expected: str | None) -> None:
    assert parse_accept_language(header) == expected


def test_cookie_wins_over_header() -> None:
    assert resolve_locale("en", "tr-TR") == "en"


def test_invalid_cookie_falls_back_to_header_then_turkish() -> None:
    assert resolve_locale("fr", "en-GB") == "en"
    assert resolve_locale(None, "fr") == "tr"


@pytest.mark.parametrize(
    ("path", "expected"),
    [
        ("/", (None, "/")),
        ("/en", ("en", "/")),
        ("/en/", ("en", "/")),
        ("/tr/room/", ("tr", "/room/")),
        ("/entry/", (None, "/entry/")),
    ],
)
def test_split_locale_prefix(path: str, expected: tuple[str | None, str]) -> None:
    assert split_locale_prefix(path) == expected


def test_redirect_target_keeps_query_and_fixes_wrong_prefix() -> None:
    assert localized_redirect_target("/join/", "code=K7QF2M", "tr") == "/tr/join/?code=K7QF2M"
    assert localized_redirect_target("/en/room/", "id=1", "tr") == "/tr/room/?id=1"
    assert localized_redirect_target("/tr/room/", "id=1", "tr") is None
