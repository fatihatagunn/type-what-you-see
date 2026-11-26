"""Language resolution (spec §8.4).

The language comes from the `twys_locale` cookie, then `Accept-Language`, and Turkish is
the default. The URL's locale prefix never decides: it exists only because of the
static export, so a full page load is redirected to the user's language.
"""

from __future__ import annotations

from typing import Literal

Locale = Literal["tr", "en"]
LOCALES: tuple[Locale, ...] = ("tr", "en")
DEFAULT_LOCALE: Locale = "tr"
LOCALE_COOKIE = "twys_locale"


def _as_locale(value: str | None) -> Locale | None:
    if not value:
        return None
    primary = value.strip().lower().split("-")[0].split("_")[0]
    if primary == "tr":
        return "tr"
    if primary == "en":
        return "en"
    return None


def parse_accept_language(header: str | None) -> Locale | None:
    """Best supported language from an Accept-Language header, honouring q-values."""
    if not header:
        return None
    candidates: list[tuple[float, int, Locale]] = []
    for index, part in enumerate(header.split(",")):
        tag, _, params = part.strip().partition(";")
        quality = 1.0
        params = params.strip()
        if params.startswith("q="):
            try:
                quality = float(params[2:])
            except ValueError:
                continue
        locale = _as_locale(tag)
        if locale and quality > 0:
            # Earlier entries win ties, as browsers list them by preference.
            candidates.append((-quality, index, locale))
    if not candidates:
        return None
    return min(candidates)[2]


def resolve_locale(cookie_value: str | None, accept_language: str | None) -> Locale:
    return _as_locale(cookie_value) or parse_accept_language(accept_language) or DEFAULT_LOCALE


def split_locale_prefix(path: str) -> tuple[Locale | None, str]:
    """`/en/room/` -> ("en", "/room/"); `/room/` -> (None, "/room/")."""
    for locale in LOCALES:
        prefix = f"/{locale}"
        if path == prefix:
            return locale, "/"
        if path.startswith(prefix + "/"):
            return locale, path[len(prefix) :]
    return None, path


def localized_redirect_target(path: str, query: str, locale: Locale) -> str | None:
    """Where a page load must be redirected, or None when the prefix already matches."""
    current, rest = split_locale_prefix(path)
    if current == locale:
        return None
    target = f"/{locale}{rest}"
    return f"{target}?{query}" if query else target
