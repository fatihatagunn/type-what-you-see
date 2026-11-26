# Type What You See — agent rules

`PROJECT_SPEC.md` is the single source of truth. **Read it (at least the sections the task touches, plus §1) before every task.** If code and spec disagree, fix the code or propose a spec update; never silently diverge.

## Talking to Fatih

- Reply in **Turkish**. Everything committed is in **English**.
- Notes for Fatih (setup steps, checklists, status) go in `.claude/notes/` in Turkish. It is gitignored; committed files never link into it.
- Ask instead of guessing. Record decisions in `docs/decisions.md` (date, decision, reason, alternatives).

## Approvals (§1.2) — ask first, every time

- Any `terraform apply` or any create/change/delete of a cloud resource (show the plan, resources, IAM, cost).
- Anything touching production; merging PRs; anything costing > ~$1 or recurring.
- New API keys, paid APIs, IAM roles not listed in the spec.
- Using Fatih's personal Vertex AI key (say how many calls; max 20 per session).
- `CONFIRM=test make gcp-test-reset`; adding the `deploy:main` label.

## Never (§1.3)

- Delete/reset production data, bucket, secrets or service; run data scripts against production.
- Touch billing, budgets, org policies, project ownership or human IAM; disable APIs; delete projects.
- Print, log, commit or store any secret or participant API key (code, tests, logs, PRs, chat).
- Create service-account key files. Give runtime SAs any Vertex AI permission, or enable Vertex AI in the app project.
- Call Vertex AI with someone's key except as the direct result of their own action.
- Weaken security rules, IAM conditions, fork guard, same-origin check or cookie flags.
- Deploy to production during the event freeze; use `deploy:main` to skip test.
- Bypass CI, force-push shared branches, or add signature/trailer lines (no `Co-Authored-By`, no "Generated with").

## Commands

- Always pass the project explicitly (`--project <PROJECT_ID>`, `-R <OWNER>/<REPO>`). Never `gcloud config set`.
- Secrets: Fatih enters every value himself. Give him the exact command; check existence with `gcloud secrets versions list`, never read values.

## Docker everywhere (§9.2)

- Never run Node.js, Python or uv on the host. Host tools: `docker`, `gcloud`, `gh`, `git`.
- Use `make …` / `docker compose …`. Add deps inside containers:
  `docker compose run --rm --no-deps frontend npm install <pkg>` / `docker compose run --rm --no-deps backend uv add <pkg>`.
- Read the installed version's docs before writing framework code (e.g. `node_modules/next/dist/docs/`). Pin exact versions.

## Git and PRs (§1.6)

- Never commit or push to `main`. Branches: `feature/*`, `fix/*`, `chore/*`. Squash merge only.
- Conventional Commits in English; detailed body when needed. PR title = squash subject.
- PR description: Summary, Changes, Testing (with numbers and test-env URL), Notes.
- Every PR that changes the running app is verified on test (`deploy:test`) before merge. Merging to `main` deploys production.

## Definition of done (§1.5)

`make test` green (plus `make test-integration` / `make e2e` when relevant), new logic tested, OpenAPI types regenerated, docs updated in the same PR, checked in the real app.
