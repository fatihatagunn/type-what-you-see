# ruff: noqa: E501 - prompts read better on one line
"""Similarity calibration for the AI judge (PROJECT_SPEC.md §5.5, §7.8.1).

    docker compose run --rm --no-deps backend python -m scripts.spike.calibration generate
    docker compose run --rm --no-deps backend python -m scripts.spike.calibration score

`generate` creates three images per subject (the original prompt, a close
rewording and a different style) and skips images that already exist, so it
can be re-run after a dropped connection. `score` embeds every image with
multimodalembedding@001 (cached on disk), compares the pair groups and
suggests SIMILARITY_FLOOR and SIMILARITY_CEIL.
"""

from __future__ import annotations

import argparse
import itertools
import json
import random
import statistics
import time
from pathlib import Path
from typing import Any

from google import genai
from google.genai import errors, types
from PIL import Image

from scripts.spike.vertex_spike import OUT, _predict_embedding, client, cosine, report

DIR = OUT / "calibration"
EMBEDDINGS = DIR / "embeddings.json"
IMAGE_MODEL = "gemini-3.1-flash-image"
EMBEDDING_MODEL = "multimodalembedding@001"

# Each subject: original prompt (a), close rewording (b), different style (c).
SUBJECTS: dict[str, tuple[str, str, str]] = {
    "cat": (
        "A ginger cat sleeping on a stack of old books next to a window, soft morning light, photo",
        "Photo of an orange cat napping on top of a pile of vintage books beside a sunny window",
        "A ginger cat sleeping on a stack of old books next to a window, flat vector illustration",
    ),
    "lighthouse": (
        "A white lighthouse on a rocky coast at sunset, big waves crashing, photo",
        "Photograph of a white lighthouse standing on rocks by the sea at sunset with crashing waves",
        "A white lighthouse on a rocky coast at sunset, big waves crashing, Japanese woodblock print",
    ),
    "ramen": (
        "Top-down photo of a bowl of ramen with a soft-boiled egg, green onions and chopsticks",
        "A bowl of noodle soup seen from above with a halved egg, scallions and a pair of chopsticks",
        "Top-down view of a bowl of ramen with a soft-boiled egg, green onions and chopsticks, "
        "pixel art",
    ),
    "astronaut": (
        "An astronaut riding a brown horse through a desert at noon, photo",
        "Photo of a person in a white spacesuit on horseback crossing sand dunes in bright daylight",
        "An astronaut riding a brown horse through a desert at noon, children's crayon drawing",
    ),
    "monastery": (
        "An old stone monastery built into a steep cliff above a misty green forest, photo",
        "Photograph of an ancient monastery carved into a rock face over a foggy, lush valley",
        "An old stone monastery built into a steep cliff above a misty green forest, oil painting",
    ),
    "bus": (
        "A red double-decker bus on a rainy city street at night, neon reflections, photo",
        "Night photo of a red two-storey bus driving down a wet street with glowing neon reflections",
        "A red double-decker bus on a rainy city street at night, neon reflections, 3D clay render",
    ),
    "balloons": (
        "Dozens of hot air balloons over a rocky valley at sunrise, photo",
        "Many colourful hot air balloons floating above rock formations in early morning light",
        "Dozens of hot air balloons over a rocky valley at sunrise, watercolour painting",
    ),
    "robot": (
        "A small friendly robot watering plants in a sunny greenhouse, photo",
        "Photo of a cute little robot using a watering can on plants inside a bright glasshouse",
        "A small friendly robot watering plants in a sunny greenhouse, black ink line drawing",
    ),
}
VARIANTS = ("a", "b", "c")


def _path(subject: str, variant: str) -> Path:
    return DIR / f"{subject}-{variant}.png"


def _small(path: Path) -> Path:
    """512 px JPEG copy: what the backend will send for embeddings."""
    small = path.with_suffix(".512.jpg")
    if not small.exists():
        with Image.open(path) as img:
            rgb = img.convert("RGB")
            rgb.thumbnail((512, 512))
            rgb.save(small, quality=85)
    return small


def _crop(path: Path) -> Path:
    """A near-duplicate: the original cropped by 8% on each side and re-encoded."""
    out = path.with_suffix(".crop.jpg")
    if not out.exists():
        with Image.open(path) as img:
            w, h = img.size
            dx, dy = int(w * 0.08), int(h * 0.08)
            rgb = img.convert("RGB").crop((dx, dy, w - dx, h - dy))
            rgb.thumbnail((512, 512))
            rgb.save(out, quality=70)
    return out


def _generate_with_retry(
    c: genai.Client, prompt: str, name: str, mode: str
) -> types.GenerateContentResponse:
    """At most two retries with jitter on 429, as the backend will do (§7.8)."""
    for attempt in range(3):
        started = time.monotonic()
        try:
            return c.models.generate_content(
                model=IMAGE_MODEL,
                contents=prompt,
                config=types.GenerateContentConfig(
                    response_modalities=["IMAGE"],
                    image_config=types.ImageConfig(aspect_ratio="1:1"),
                ),
            )
        except errors.APIError as exc:
            if exc.code != 429 or attempt == 2:
                raise
            report("cal-429", False, started, image=name, mode=mode, attempt=attempt + 1)
            time.sleep(2 ** (attempt + 1) + random.random())  # noqa: S311 - jitter, not security
    raise AssertionError("unreachable")


def cmd_generate(args: argparse.Namespace) -> None:
    DIR.mkdir(parents=True, exist_ok=True)
    (DIR / "prompts.json").write_text(json.dumps(SUBJECTS, indent=2))
    c = client(args.mode)
    started_any = False
    for subject, prompts in SUBJECTS.items():
        for variant, prompt in zip(VARIANTS, prompts, strict=True):
            path = _path(subject, variant)
            if path.exists():
                continue
            if args.pace and started_any:
                time.sleep(args.pace)
            started_any = True
            started = time.monotonic()
            try:
                resp = _generate_with_retry(c, prompt, path.name, args.mode)
                data = next(
                    (p.inline_data.data for p in resp.parts or [] if p.inline_data),
                    None,
                )
                if not data:
                    report(
                        "cal-image",
                        True,
                        started,
                        image=path.name,
                        ok=False,
                        finish=[x.finish_reason for x in resp.candidates or []],
                    )
                    continue
                path.write_bytes(data)
                report("cal-image", True, started, image=path.name, ok=True, bytes=len(data))
            except Exception as exc:
                report("cal-image", True, started, image=path.name, ok=False, message=str(exc))


def _embeddings() -> dict[str, list[float]]:
    cache: dict[str, list[float]] = (
        json.loads(EMBEDDINGS.read_text()) if EMBEDDINGS.exists() else {}
    )
    files = [_small(p) for p in sorted(DIR.glob("*-[abc].png"))]
    files += [_crop(_path(s, "a")) for s in SUBJECTS if _path(s, "a").exists()]
    for f in files:
        if f.name in cache:
            continue
        started = time.monotonic()
        try:
            cache[f.name] = _predict_embedding("key", EMBEDDING_MODEL, f)
            report("cal-embed", True, started, image=f.name, ok=True)
        except Exception as exc:
            report("cal-embed", True, started, image=f.name, ok=False, message=str(exc))
        EMBEDDINGS.write_text(json.dumps(cache))
    return cache


def _stats(values: list[float]) -> dict[str, float]:
    s = sorted(values)
    q = statistics.quantiles(s, n=20) if len(s) >= 2 else [s[0]] * 19
    return {
        "n": len(s),
        "min": round(s[0], 4),
        "p5": round(q[0], 4),
        "median": round(statistics.median(s), 4),
        "p95": round(q[-1], 4),
        "max": round(s[-1], 4),
    }


def cmd_score(_: argparse.Namespace) -> None:
    emb = _embeddings()

    def e(subject: str, variant: str) -> list[float] | None:
        return (
            emb.get(_small(_path(subject, variant)).name)
            if _path(subject, variant).exists()
            else None
        )

    groups: dict[str, list[float]] = {
        "near_duplicate": [],
        "rewording": [],
        "style": [],
        "unrelated": [],
    }
    pairs: list[dict[str, Any]] = []
    for s in SUBJECTS:
        a = e(s, "a")
        if a is None:
            continue
        crop = emb.get(_crop(_path(s, "a")).name)
        for group, other in (
            ("near_duplicate", crop),
            ("rewording", e(s, "b")),
            ("style", e(s, "c")),
        ):
            if other is not None:
                value = cosine(a, other)
                groups[group].append(value)
                pairs.append({"group": group, "subject": s, "cosine": round(value, 4)})
    for s1, s2 in itertools.combinations(SUBJECTS, 2):
        for v1, v2 in itertools.product(VARIANTS, VARIANTS):
            x, y = e(s1, v1), e(s2, v2)
            if x is not None and y is not None:
                groups["unrelated"].append(cosine(x, y))

    summary = {g: _stats(v) for g, v in groups.items() if v}
    floor = summary["unrelated"]["median"]
    ceil = summary["near_duplicate"]["min"]

    def score(value: float) -> int:
        return round(max(0.0, min(1.0, (value - floor) / (ceil - floor))) * 100)

    mapped = {
        g: {"median": score(v["median"]), "p5": score(v["p5"]), "p95": score(v["p95"])}
        for g, v in summary.items()
    }
    result = {
        "embedding_model": EMBEDDING_MODEL,
        "groups": summary,
        "suggested": {"SIMILARITY_FLOOR": round(floor, 3), "SIMILARITY_CEIL": round(ceil, 3)},
        "scores_with_suggestion": mapped,
        "pairs": pairs,
    }
    (DIR / "results.json").write_text(json.dumps(result, indent=2))
    print(json.dumps({k: v for k, v in result.items() if k != "pairs"}, indent=2))


def main() -> None:
    parser = argparse.ArgumentParser()
    sub = parser.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("generate")
    p.add_argument("--mode", choices=["key", "key+project"], default="key")
    p.add_argument("--pace", type=int, default=0, help="seconds between images")
    p.set_defaults(func=cmd_generate)
    sub.add_parser("score").set_defaults(func=cmd_score)
    args = parser.parse_args()
    args.func(args)


if __name__ == "__main__":
    main()
