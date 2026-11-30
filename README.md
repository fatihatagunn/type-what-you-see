# Type What You See

A live, multiplayer prompt game for the GDG Trabzon developer community. A target image appears on screen, and every player has a few minutes to *type what they see* so that Gemini recreates it as closely as possible. An AI judge and the other players score the results, and a leaderboard builds up round by round.

Players bring their own Vertex AI API keys, so the app project never pays for, or has access to, Vertex AI.

> A GDG Trabzon community project · Not an official Google product

`PROJECT_SPEC.md` is the single source of truth for behaviour, architecture and operations.

## Stack

- **Frontend:** Next.js (App Router, static export), TypeScript, Tailwind CSS with design tokens, `next-intl` (Turkish and English), Firebase JS SDK (Auth, read-only Firestore listeners).
- **Backend:** Python 3.13, FastAPI, Pydantic v2, `google-genai`, Firestore, Cloud Storage, Firebase Admin.
- **Hosting:** one Cloud Run service per environment serves the API, the files route and the exported frontend from one container.
- **Infrastructure:** Terraform, Cloud Build and GitHub Actions with Workload Identity Federation.

## Local development

Everything runs in containers. You need Docker; you don't need Node.js or Python on your machine.

```bash
make up      # http://localhost:8080 (emulator UI: http://localhost:4200)
make test    # lint, typecheck and unit tests, exactly as CI runs them
make openapi # regenerate frontend/src/lib/api/schema.d.ts from the backend
make prod    # run the production image locally against the emulators
make down
make help    # every target
```

The stack runs a Caddy proxy on port 8080 (one origin, as in production), the Next.js dev server, FastAPI with reload, and the Firebase Auth, Firestore and Storage emulators with the offline project `demo-twys`. Vertex AI runs in `fake` mode by default.

Add dependencies inside the containers:

```bash
docker compose run --rm --no-deps frontend npm install <pkg>
docker compose run --rm --no-deps backend uv add <pkg>
```

## Configuration

All configuration is read at runtime from environment variables, so one image works in every environment. The frontend loads its runtime configuration from `GET /api/public-config`.

| Variable | Purpose | Default |
| --- | --- | --- |
| `ENVIRONMENT` | `production`, `test` or `local` | `local` |
| `ENVIRONMENT_LABEL` | Environment badge text; must be empty in production | empty |
| `GCP_PROJECT_ID` | App project | — |
| `FIRESTORE_DATABASE_ID` | Firestore database | `(default)` |
| `FILES_BUCKET` | Bucket for stored files | — |
| `FIREBASE_WEB_CONFIG` | Public Firebase web config (JSON) | — |
| `APP_TIME_ZONE` | Time zone for showing and entering times | `Europe/Istanbul` |
| `SESSION_TTL_DAYS` | Session cookie lifetime | `7` |
| `KEY_COOKIE_TTL_HOURS` | Vertex AI key cookie lifetime | `12` |
| `COOKIE_KEYS` | AES-256-GCM key set for the key cookie (Secret Manager) | — |
| `VERTEX_MODE` | `real` or `fake`; must be `real` in production | `real` |
| `VERTEX_LOCATION` | Vertex AI location | `global` |
| `IMAGE_MODEL`, `EMBEDDING_MODEL`, `COMMENTARY_MODEL`, `KEY_CHECK_MODEL` | Model IDs | set after the spike |
| `SIMILARITY_FLOOR`, `SIMILARITY_CEIL`, `CALIBRATION_VERSION` | AI score mapping | set after the spike |
| `UNSPLASH_ACCESS_KEY`, `PEXELS_API_KEY` | Photo search keys (Secret Manager); search is off without them | — |
| `MAX_MEMBERS_PER_ROOM`, `MAX_REFUSALS_PER_ROUND` | Limits | `50`, `5` |
| `IMAGE_COST_ESTIMATE_USD` | Cost hint shown next to the prompt box | `0.04` |
| `FIREBASE_AUTH_EMULATOR_HOST`, `FIRESTORE_EMULATOR_HOST`, `STORAGE_EMULATOR_HOST` | Emulators; `local` only | — |
| `STATIC_DIR` | Exported frontend; set in the production image | empty |

In `test` and `production` the backend refuses to start if a required setting is missing.

## Deployment

There are two environments, production and test, in one GCP project. Merging to `main` deploys production, and adding the `deploy:test` label to a pull request deploys it to test. See [docs/deployment.md](docs/deployment.md) for resources, provisioning and deploys.

## Licence

[MIT](LICENSE)
