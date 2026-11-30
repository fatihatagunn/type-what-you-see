# Decisions

Each entry: date, decision, reason, alternatives considered.

## 2026-11-26 · Runtime versions

- **Decision:** Python 3.13 (`python:3.13-slim-bookworm`) and Node.js 24 (`node:24-bookworm-slim`).
- **Reason:** both are current, supported releases with wheels and binaries for every dependency. The spec asks for Python 3.12 or newer.
- **Alternatives:** Python 3.14 (newest, but some native wheels lag behind a new minor release).

## 2026-11-26 · TypeScript 5.9 instead of 7.0

- **Decision:** pin `typescript@5.9.3`.
- **Reason:** TypeScript 7 is the native (Go) port. `typescript-eslint`, used through `eslint-config-next`, relies on the TypeScript compiler API, so TS 5.x is the safe choice for typed lint rules.
- **Alternatives:** TS 7.0.2. Revisit when `typescript-eslint` officially supports it.

## 2026-11-26 · Fonts

- **Decision:** Google Sans Flex (UI), Google Sans Code (prompt box) and Unbounded (display: titles, scores, countdown), loaded with `next/font/google`.
- **Reason:** Google Sans, Google Sans Flex and Google Sans Code are on Google Fonts under the SIL Open Font License, so we may use and self-host them. `next/font` downloads them at build time and serves them from our origin (`font-src 'self'`). All three include `latin-ext` for Turkish.
- **Note:** Next.js warns that it has no fallback metrics for the two newer Google Sans fonts. This only means no size-adjusted fallback font is generated, so there may be a small layout shift while the font loads.
- **Alternatives:** Inter and JetBrains Mono (the spec's fallback).

## 2026-11-26 · CSP allows `'unsafe-inline'` scripts

- **Decision:** `script-src 'self' 'unsafe-inline' https://apis.google.com` (plus `'unsafe-eval'` only in `local`, for the dev server).
- **Reason:** the Next.js static export emits inline bootstrap scripts whose content changes with every build. Hashing them means rewriting the CSP after each build and keeping it in sync with FastAPI. The risk is limited: the app accepts no HTML from users, renders all user input as text, and never uses `dangerouslySetInnerHTML` (enforced by lint).
- **Alternatives:** build-time hashes collected from `out/**/*.html` into a generated file that FastAPI reads. Revisit in M2 if time allows.

## 2026-11-26 · Locale redirect in local development

- **Decision:** the Caddy proxy sends page loads *without* a locale prefix to FastAPI, which redirects to `/tr/…` or `/en/…`. Prefixed pages go straight to the Next.js dev server.
- **Reason:** the Next.js dev server has no middleware in a static export, so it can't pick the language itself. FastAPI uses the same code as in production.
- **Difference from production:** in production FastAPI also corrects a prefix that disagrees with the cookie (`/en/…` with `twys_locale=tr`). Locally that case reaches the dev server unchanged. Links the app creates never carry a prefix, and the language switcher sets the cookie before navigating, so this rarely matters.

## 2026-11-26 · Local emulator ports

- **Decision:** Auth 9299, Firestore 8281, Storage 9399, emulator UI 4200 (instead of the defaults 9099, 8080/8081, 9199 and 4000).
- **Reason:** another local project on Fatih's machine already uses the default ports, and the two stacks should be able to run side by side.

## 2026-11-26 · Emulator config file

- **Decision:** the emulators use `firebase.emulators.json` (one database). `firebase.json` keeps one entry per database for deploys.
- **Reason:** the Firestore emulator doesn't read the multi-database form, and without a rules file it allows every read and write. With the separate file, the local emulator enforces `firestore.rules`.

## 2026-11-26 · Repository and project ID

- **Decision:** the repository is `fatihatagunn/type-what-you-see`. The GCP project ID is `type-what-you-see`, or `twys-game` if that ID is taken.
- **Reason:** chosen by Fatih.

## 2026-11-30 · Terraform tooling and the shared root

- **Decision:** Terraform 1.17.2 (`hashicorp/terraform:1.17.2`) and the `google` and `google-beta` providers 8.12.0, all pinned exactly. Terraform runs through `scripts/gcp/terraform.sh`, which passes a short-lived `gcloud auth print-access-token` value as `GOOGLE_OAUTH_ACCESS_TOKEN` by name only. Both the provider and the GCS backend accept it. `plan` saves `tfplan` and `apply` applies only that saved plan.
- **Decision:** every `google_project_service` uses `disable_on_destroy = false` and `deletion_policy = "ABANDON"`, so Terraform can never disable an API (§1.3). The Workload Identity pool and provider use `deletion_policy = "PREVENT"`, because deleting them breaks every deploy and a deleted pool ID stays reserved for 30 days. The Firebase web app uses `ABANDON`, because both environments use it.
- **Decision:** the project number is a variable, not a `google_project` data source. Reading it needs the Cloud Resource Manager API, which this root enables, so a data source fails on the first plan.
- **Decision:** the providers set `user_project_override` with the app project as `billing_project`, because the Firebase APIs refuse user credentials without a quota project.
- **Alternatives:** Terraform 1.14 (the scaffold's first pick; 1.17 is current). Enabling the bootstrap APIs with `gcloud` instead of Terraform (more manual steps).

## 2026-11-30 · Default service accounts lose their grants

- **Decision:** the shared root removes `roles/editor` from the Compute Engine default service account and `roles/cloudbuild.builds.builder` from the legacy Cloud Build service account (`google_project_iam_member_remove`).
- **Reason:** the project's default Cloud Build account is the Compute Engine default account, which had Editor. A deployer with `roles/cloudbuild.builds.editor` could submit a build without `--service-account` and act with Editor on the whole project. The legacy account's builder role can write and delete objects in every bucket. Neither account is used: builds and services run as dedicated accounts. Without the grants, a build without `--service-account` fails.
- **Alternatives:** disabling the default accounts (stronger, but may break Google-managed flows; can be added later); an organisation policy (the project has no organisation).

## 2026-11-30 · Who owns which Cloud Run settings

- **Decision:** Terraform creates the service with a placeholder image and owns every static setting. `lifecycle.ignore_changes` covers what deploys and event mode change: the image, revision name, traffic, service and revision labels, `client` fields and the minimum instance count. `ENVIRONMENT_LABEL` stays in Terraform's env list; `scripts/gcp/terraform.sh` reads the running value from the test service and passes it back as a variable, so plans stay clean after deploys. Production always sets it to empty.
- **Reason:** ignoring the whole env list would hide changes to static settings. Ignoring one env entry isn't possible.
- **Decision:** secrets are mounted only after they have a version (`mounted_secrets` in each root's `terraform.tfvars`), because Cloud Run refuses a revision that references a secret without one. First apply: containers only; Fatih adds the values; then the names are added and applied again.
- **Alternatives:** a placeholder secret version (would put a fake value in Secret Manager); deploy scripts owning all env vars (spreads configuration across two places).

## 2026-11-30 · Host allowlist format

- **Decision:** `config/hosts` holds `emails`, an array of lower-case email addresses. `scripts/gcp/hosts.sh` (behind `make gcp-hosts`) adds and removes addresses with Firestore array transforms, so concurrent changes never overwrite each other. The address is a parameter and is never committed.
- **Alternatives:** one document per host (more reads per check); a map keyed by email (awkward to transform with dots in keys).

## 2026-11-30 · Deploy scripts use REST where gcloud has no command

- **Decision:** Firestore indexes and rules, Firebase Auth authorised domains, the allowlist and the service labels are changed with `curl` and `jq` against the REST APIs (`api` and `api_ok` in `scripts/gcp/common.sh`), so neither the runner nor a developer machine needs Node.js or the Firebase CLI. Service labels are patched with `updateMask=labels`, which records what runs without creating a revision.
- **Alternatives:** the Firebase CLI in a container (heavier, and it needs its own login on developer machines).

## 2026-11-30 · Production workflow details

- **Decision:** `deploy-production.yml` follows spec §10.8 with these choices:
  - `workflow_dispatch` takes `reason`. `manual` redeploys `main` if it differs; `hold` (used by the trigger workflow and after a failed hold deploy) only reconciles holds.
  - Scheduled runs deploy a `main` commit only if no push run for it completed, because a queued push run can be replaced by a newer run in the `production` concurrency group. An API error counts as "attempted", so the safe default is to deploy nothing.
  - `make rollback` targets the newest ready revision that runs the image tagged `previous`, swaps the tags and records `twys-source=rollback`; scheduled runs leave it alone. It is allowed during the freeze (the event-day fallback); `make deploy` is not.
  - Event mode sets the service-level minimum (`gcloud run services update --min`), which creates no revision. A revision-level minimum would create a revision that gets no traffic, because promotes pin traffic to a named revision. Terraform ignores the service-level `scaling` block.
- **Alternatives:** rollback to "the revision before the current one" (could pick a candidate that failed its smoke test); retrying failed `main` deploys on schedule (a broken build would loop every 10 minutes).
