import io
import logging

from app.logging_setup import REDACTED, JsonFormatter, redact

FAKE_KEY = "AIzaSyFAKEFAKEFAKEFAKEFAKEFAKEFAKE12345"
FAKE_SA_KEY = "AQ.Ab8RN6FAKEFAKEFAKEFAKEFAKEFAKEFAKE"


def test_redacts_known_key_shapes() -> None:
    text = (
        f"key={FAKE_KEY} other {FAKE_SA_KEY} "
        "cookie __Host-twys_vk=abc.def; twys_session=xyz "
        "x-goog-api-key: secretvalue ?key=inurl&a=1"
    )
    out = redact(text)
    for secret in (FAKE_KEY, FAKE_SA_KEY, "abc.def", "xyz", "secretvalue", "inurl"):
        assert secret not in out
    assert REDACTED in out


def test_fake_key_never_reaches_captured_logs() -> None:
    stream = io.StringIO()
    handler = logging.StreamHandler(stream)
    handler.setFormatter(JsonFormatter())
    logger = logging.getLogger("twys.test-redaction")
    logger.addHandler(handler)
    logger.propagate = False
    try:
        logger.warning("calling with %s", FAKE_KEY, extra={"header": f"x-goog-api-key={FAKE_KEY}"})
        try:
            raise RuntimeError(f"provider said: bad key {FAKE_KEY}")
        except RuntimeError:
            logger.exception("failed")
    finally:
        logger.removeHandler(handler)
    captured = stream.getvalue()
    assert FAKE_KEY not in captured
    assert '"severity": "WARNING"' in captured
