"""Vertex AI API-key spike (PROJECT_SPEC.md §7.8.1).

Run inside the backend container, for example:

    docker compose run --rm --no-deps backend python -m scripts.spike.vertex_spike list-models

Reads SPIKE_VERTEX_API_KEY and SPIKE_VERTEX_PROJECT from the environment
(backend/.env.local). The key is never printed: every message goes through
`redact()`, and the key value itself is also masked explicitly.

Every call that may be billed is appended to .spike-output/ledger.jsonl so the
session's call count can be checked against the approved budget.
"""

from __future__ import annotations

import argparse
import json
import math
import os
import sys
import time
from datetime import UTC, datetime
from pathlib import Path
from typing import Any

from google import genai
from google.genai import errors, types

from app.logging_setup import redact

OUT = Path(__file__).resolve().parents[2] / ".spike-output"
LEDGER = OUT / "ledger.jsonl"


def _key() -> str:
    key = os.environ.get("SPIKE_VERTEX_API_KEY", "")
    if not key:
        sys.exit("SPIKE_VERTEX_API_KEY is not set")
    return key


def _project() -> str:
    return os.environ.get("SPIKE_VERTEX_PROJECT", "")


def _mask(text: str) -> str:
    key = os.environ.get("SPIKE_VERTEX_API_KEY", "")
    if key:
        text = text.replace(key, "[REDACTED]")
    return redact(text)


_CLIENTS: list[genai.Client] = []  # keep clients alive; a collected client closes its transport


LOCATION = os.environ.get("SPIKE_LOCATION", "global")
API_VERSION = os.environ.get("SPIKE_API_VERSION", "")


def client(mode: str, key: str | None = None, location: str | None = None) -> genai.Client:
    c = _new_client(mode, key, location or LOCATION)
    _CLIENTS.append(c)
    return c


def _new_client(mode: str, key: str | None, location: str) -> genai.Client:
    api_key = key if key is not None else _key()
    http = types.HttpOptions(api_version=API_VERSION) if API_VERSION else None
    if mode == "key":
        return genai.Client(vertexai=True, api_key=api_key, http_options=http)
    if mode == "key+project":
        return genai.Client(
            vertexai=True, api_key=api_key, project=_project(), location=location, http_options=http
        )
    raise ValueError(mode)


def report(cmd: str, billed: bool, started: float, **fields: Any) -> None:
    record = {
        "at": datetime.now(UTC).isoformat(timespec="seconds"),
        "cmd": cmd,
        "billed": billed,
        "latency_ms": round((time.monotonic() - started) * 1000),
        **fields,
    }
    line = _mask(json.dumps(record, ensure_ascii=False))
    print(line)
    OUT.mkdir(exist_ok=True)
    with LEDGER.open("a") as fh:
        fh.write(line + "\n")


def error_fields(exc: Exception) -> dict[str, Any]:
    if isinstance(exc, errors.APIError):
        return {
            "ok": False,
            "http": exc.code,
            "status": exc.status,
            "message": exc.message,
            "details": exc.details,
        }
    return {"ok": False, "exception": type(exc).__name__, "message": str(exc)}


def cmd_list_models(args: argparse.Namespace) -> None:
    started = time.monotonic()
    try:
        names = [m.name for m in client(args.mode).models.list(config={"page_size": 200})]
        wanted = [n for n in names if n and any(s in n for s in args.filter.split(","))]
        report(
            "list-models", False, started, mode=args.mode, ok=True, count=len(names), models=wanted
        )
    except Exception as exc:
        report("list-models", False, started, mode=args.mode, **error_fields(exc))


def cmd_text(args: argparse.Namespace) -> None:
    started = time.monotonic()
    key = "invalid-key-for-spike" if args.invalid_key else None
    try:
        resp = client(args.mode, key).models.generate_content(
            model=args.model,
            contents="Reply with the single word: ok",
            config=types.GenerateContentConfig(max_output_tokens=args.max_tokens, temperature=0),
        )
        usage = resp.usage_metadata
        report(
            "text",
            True,
            started,
            mode=args.mode,
            model=args.model,
            ok=True,
            text=(resp.text or "")[:40],
            usage=usage.model_dump(exclude_none=True) if usage else None,
        )
    except Exception as exc:
        report("text", True, started, mode=args.mode, model=args.model, **error_fields(exc))


def cmd_count_tokens(args: argparse.Namespace) -> None:
    started = time.monotonic()
    key = "invalid-key-for-spike" if args.invalid_key else None
    try:
        resp = client(args.mode, key).models.count_tokens(model=args.model, contents="ok")
        report(
            "count-tokens",
            False,
            started,
            mode=args.mode,
            model=args.model,
            ok=True,
            total_tokens=resp.total_tokens,
        )
    except Exception as exc:
        report(
            "count-tokens", False, started, mode=args.mode, model=args.model, **error_fields(exc)
        )


def cmd_image(args: argparse.Namespace) -> None:
    started = time.monotonic()
    try:
        resp = client(args.mode).models.generate_content(
            model=args.model,
            contents=args.prompt,
            config=types.GenerateContentConfig(
                response_modalities=["IMAGE"],
                image_config=types.ImageConfig(aspect_ratio=args.aspect),
            ),
        )
        saved: list[dict[str, Any]] = []
        for i, part in enumerate(resp.parts or []):
            if part.inline_data and part.inline_data.data:
                ext = (part.inline_data.mime_type or "image/png").split("/")[-1]
                path = OUT / f"{args.name}-{i}.{ext}"
                OUT.mkdir(exist_ok=True)
                path.write_bytes(part.inline_data.data)
                saved.append(
                    {
                        "file": path.name,
                        "bytes": len(part.inline_data.data),
                        "size": _image_size(path),
                    }
                )
        usage = resp.usage_metadata
        report(
            "image",
            True,
            started,
            mode=args.mode,
            model=args.model,
            aspect=args.aspect,
            ok=bool(saved),
            images=saved,
            finish=[c.finish_reason for c in resp.candidates or []],
            usage=usage.model_dump(exclude_none=True) if usage else None,
        )
    except Exception as exc:
        report(
            "image",
            True,
            started,
            mode=args.mode,
            model=args.model,
            aspect=args.aspect,
            **error_fields(exc),
        )


def _image_size(path: Path) -> list[int] | None:
    try:
        from PIL import Image

        with Image.open(path) as img:
            return [img.width, img.height]
    except Exception:
        return None


def _part(path: Path) -> types.Part:
    mime = "image/png" if path.suffix == ".png" else "image/jpeg"
    return types.Part.from_bytes(data=path.read_bytes(), mime_type=mime)


def _embed(c: genai.Client, model: str, path: Path) -> list[float]:
    resp = c.models.embed_content(model=model, contents=_part(path))
    if not resp.embeddings or not resp.embeddings[0].values:
        raise RuntimeError("no embedding returned")
    return list(resp.embeddings[0].values)


def cosine(a: list[float], b: list[float]) -> float:
    dot = sum(x * y for x, y in zip(a, b, strict=True))
    return dot / (math.sqrt(sum(x * x for x in a)) * math.sqrt(sum(y * y for y in b)))


def cmd_embed(args: argparse.Namespace) -> None:
    c = client(args.mode)
    vectors: list[list[float]] = []
    for name in args.images:
        started = time.monotonic()
        try:
            vec = _embed(c, args.model, OUT / name)
            vectors.append(vec)
            report(
                "embed",
                True,
                started,
                mode=args.mode,
                model=args.model,
                image=name,
                ok=True,
                dims=len(vec),
            )
        except Exception as exc:
            report(
                "embed",
                True,
                started,
                mode=args.mode,
                model=args.model,
                image=name,
                **error_fields(exc),
            )
            return
    if len(vectors) == 2:
        print(json.dumps({"cosine": round(cosine(vectors[0], vectors[1]), 4)}))


def _predict_embedding(mode: str, model: str, path: Path) -> list[float]:
    import base64

    import httpx

    if mode == "key":
        url = f"https://aiplatform.googleapis.com/v1/publishers/google/models/{model}:predict"
    else:
        host = (
            "aiplatform.googleapis.com"
            if LOCATION == "global"
            else f"{LOCATION}-aiplatform.googleapis.com"
        )
        url = (
            f"https://{host}/v1/projects/{_project()}/locations/{LOCATION}"
            f"/publishers/google/models/{model}:predict"
        )
    body = {
        "instances": [
            {"image": {"bytesBase64Encoded": base64.b64encode(path.read_bytes()).decode()}}
        ]
    }
    resp = httpx.post(url, json=body, headers={"x-goog-api-key": _key()}, timeout=60)
    if resp.status_code != 200:
        raise RuntimeError(f"HTTP {resp.status_code}: {resp.text[:600]}")
    return list(resp.json()["predictions"][0]["imageEmbedding"])


def cmd_embed_predict(args: argparse.Namespace) -> None:
    vectors: list[list[float]] = []
    for name in args.images:
        started = time.monotonic()
        try:
            vec = _predict_embedding(args.mode, args.model, OUT / name)
            vectors.append(vec)
            report(
                "embed-predict",
                True,
                started,
                mode=args.mode,
                model=args.model,
                image=name,
                location=LOCATION,
                ok=True,
                dims=len(vec),
            )
        except Exception as exc:
            report(
                "embed-predict",
                True,
                started,
                mode=args.mode,
                model=args.model,
                image=name,
                location=LOCATION,
                **error_fields(exc),
            )
            return
    if len(vectors) == 2:
        print(json.dumps({"cosine": round(cosine(vectors[0], vectors[1]), 4)}))


def cmd_comment(args: argparse.Namespace) -> None:
    started = time.monotonic()
    try:
        resp = client(args.mode).models.generate_content(
            model=args.model,
            contents=types.Content(
                role="user",
                parts=[
                    types.Part.from_text(
                        text="The first image is the target. The second image was generated from a "
                        "player's prompt. In one short, friendly sentence, say how close it is."
                    ),
                    _part(OUT / args.target),
                    _part(OUT / args.entry),
                ],
            ),
            config=types.GenerateContentConfig(max_output_tokens=120, temperature=0.7),
        )
        usage = resp.usage_metadata
        report(
            "comment",
            True,
            started,
            mode=args.mode,
            model=args.model,
            ok=True,
            text=(resp.text or "")[:300],
            usage=usage.model_dump(exclude_none=True) if usage else None,
        )
    except Exception as exc:
        report("comment", True, started, mode=args.mode, model=args.model, **error_fields(exc))


def _probe_once(model: str) -> dict[str, Any]:
    """countTokens (free), then a one-token generation if countTokens passes."""
    result: dict[str, Any] = {}
    for name in ("count_tokens", "generate"):
        started = time.monotonic()
        try:
            c = client("key")
            if name == "count_tokens":
                c.models.count_tokens(model=model, contents="ok")
            else:
                c.models.generate_content(
                    model=model,
                    contents="ok",
                    config=types.GenerateContentConfig(max_output_tokens=1, temperature=0),
                )
            result[name] = {"ok": True}
        except Exception as exc:
            fields = error_fields(exc)
            details = fields.get("details") or {}
            err = details.get("error", {}) if isinstance(details, dict) else {}
            reasons = [d.get("reason") for d in err.get("details", []) if isinstance(d, dict)]
            result[name] = {
                "ok": False,
                "http": fields.get("http"),
                "status": fields.get("status"),
                "reason": [r for r in reasons if r],
                "message": (fields.get("message") or "")[:300],
            }
        result[name]["latency_ms"] = round((time.monotonic() - started) * 1000)
    return result


def cmd_watch(args: argparse.Namespace) -> None:
    """Probe repeatedly until the outcome differs from --until-not, or time runs out."""
    deadline = time.monotonic() + args.max_seconds
    last = None
    while True:
        result = _probe_once(args.model)
        summary = {k: (v["ok"], v.get("http"), v.get("status")) for k, v in result.items()}
        if summary != last:
            started = time.monotonic()
            report("watch", True, started, model=args.model, label=args.label, result=result)
            last = summary
        both_ok = result["count_tokens"]["ok"] and result["generate"]["ok"]
        if both_ok == (args.expect == "ok"):
            return
        if time.monotonic() > deadline:
            print(json.dumps({"timeout": True, "label": args.label}))
            return
        time.sleep(args.interval)


def cmd_ledger(_: argparse.Namespace) -> None:
    if not LEDGER.exists():
        print("no calls yet")
        return
    lines = [json.loads(line) for line in LEDGER.read_text().splitlines() if line]
    billed = [r for r in lines if r["billed"] and r.get("ok")]
    print(
        json.dumps(
            {
                "calls": len(lines),
                "billed_ok": len(billed),
                "billed_attempted": sum(1 for r in lines if r["billed"]),
            }
        )
    )


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--mode", choices=["key", "key+project"], default="key")
    sub = parser.add_subparsers(dest="cmd", required=True)

    p = sub.add_parser("list-models")
    p.add_argument("--filter", default="image,embedding,flash-lite")
    p.set_defaults(func=cmd_list_models)

    for name, func in (("text", cmd_text), ("count-tokens", cmd_count_tokens)):
        p = sub.add_parser(name)
        p.add_argument("--model", required=True)
        p.add_argument("--invalid-key", action="store_true")
        p.add_argument("--max-tokens", type=int, default=1)
        p.set_defaults(func=func)

    p = sub.add_parser("image")
    p.add_argument("--model", required=True)
    p.add_argument("--aspect", default="1:1")
    p.add_argument("--prompt", required=True)
    p.add_argument("--name", required=True)
    p.set_defaults(func=cmd_image)

    p = sub.add_parser("embed")
    p.add_argument("--model", required=True)
    p.add_argument("images", nargs="+")
    p.set_defaults(func=cmd_embed)

    p = sub.add_parser("comment")
    p.add_argument("--model", required=True)
    p.add_argument("--target", required=True)
    p.add_argument("--entry", required=True)
    p.set_defaults(func=cmd_comment)

    p = sub.add_parser("embed-predict")
    p.add_argument("--model", default="multimodalembedding@001")
    p.add_argument("images", nargs="+")
    p.set_defaults(func=cmd_embed_predict)

    p = sub.add_parser("watch")
    p.add_argument("--model", default="gemini-3.1-flash-lite")
    p.add_argument("--label", required=True)
    p.add_argument("--expect", choices=["ok", "error"], required=True)
    p.add_argument("--interval", type=int, default=20)
    p.add_argument("--max-seconds", type=int, default=600)
    p.set_defaults(func=cmd_watch)

    sub.add_parser("ledger").set_defaults(func=cmd_ledger)

    args = parser.parse_args()
    args.func(args)


if __name__ == "__main__":
    main()
