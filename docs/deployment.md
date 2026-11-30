# Deployment

Two environments, **production** and **test**, live in the GCP project `type-what-you-see` (`europe-west1`). They share no resources or data, except Firebase Auth and the Workload Identity pool, which belong to the project. `PROJECT_SPEC.md` §10 is the source of truth; this page is the operator's view.

## Resources

| Resource | Production | Test |
| --- | --- | --- |
| Cloud Run service | `type-what-you-see` | `type-what-you-see-test` |
| URL | https://type-what-you-see-719160066090.europe-west1.run.app | https://type-what-you-see-test-719160066090.europe-west1.run.app |
| Firestore database | `(default)` (delete protection on) | `test` |
| Runtime account | `type-what-you-see-run` | `type-what-you-see-test-run` |
| Build account | `type-what-you-see-build` | `type-what-you-see-test-build` |
| Deployer (GitHub Actions) | `prod-deployer`, only from `refs/heads/main` | `test-deployer`, any workflow of the repository |
| Artifact Registry | `type-what-you-see` | `type-what-you-see-test` |
| Files bucket | `type-what-you-see-files` | `type-what-you-see-files-test` |
| Build bucket | `type-what-you-see-builds` | `type-what-you-see-builds-test` |
| Secrets | `cookie-keys`, `unsplash-access-key`, `pexels-api-key` | the same names ending in `-test` |
| Host allowlist | `config/hosts` in `(default)` | `config/hosts` in `test` |

Every name is derived from `ENVIRONMENT` in `scripts/gcp/common.sh` and in `infra/terraform/modules/environment/main.tf`; keep them in sync.

## Infrastructure (Terraform)

Three roots with separate state in `gs://type-what-you-see-tfstate`: `shared` (APIs without Vertex AI, Firebase, the Workload Identity pool, the `twysFirebaseSessions` role, and the removal of the default accounts' broad roles), `production` and `test`.

Terraform never runs in CI. It runs in a pinned container with a short-lived token from `gcloud auth print-access-token`:

```bash
scripts/gcp/terraform.sh test plan     # writes infra/terraform/test/tfplan
scripts/gcp/terraform.sh test apply    # applies exactly that plan
```

Every apply needs Fatih's approval (spec §1.2). Terraform owns every static setting of the Cloud Run services; deploys own the image, `ENVIRONMENT_LABEL`, the traffic split and the `twys-source` and `twys-sha` labels, and event mode owns the minimum instances. A plan after a deploy is clean.

Secrets are containers in Terraform. Fatih adds every value; a secret is mounted only after it has a version (`mounted_secrets` in the root's `terraform.tfvars`).

## Provisioning

`make gcp-test-setup` and `make gcp-prod-setup` plan, ask, apply, then deploy Firestore rules and indexes, add the service hostnames to the Firebase Auth authorised domains, set the GitHub variables and the deploy label, and list the allowlist. Every step is idempotent.

```bash
ENVIRONMENT=test make gcp-hosts ACTION=add EMAIL=<address>   # list | add | remove
ENVIRONMENT=test make gcp-firestore-rules                    # rules: test first, production with approval
```

## Deploys

Every image is built by Cloud Build from `cloudbuild.yaml` (`runner` target) as the environment's build account and tagged with the full commit SHA. An existing image for a commit is reused. The `serving` and `previous` tags follow the running and the rollback image, so the cleanup policy (keep 3 most recent) never deletes them.

### Test: label-driven PR deploys

| Action on the PR page | Result |
| --- | --- |
| Add `deploy:test` | The PR is built and deployed. The label is removed from any other open PR, with a comment there. |
| Push to a labelled PR | Each new commit is deployed. |
| Merge a labelled PR | The base branch is deployed. |
| Remove the label | The PR is no longer followed; the current deployment stays. |

The PR gets one comment with the URL, kept up to date. The test header shows `Test environment · PR #N · sha`.

### Production

`.github/workflows/deploy-production.yml` is the only automated path to production. It runs from `main` only, as `prod-deployer` (whose identity can be used only from `refs/heads/main`), one run at a time: on every push to `main`, on manual dispatch, when `production-hold-trigger.yml` asks, and every 10 minutes. Each run first asks `scripts/gcp/production-target.sh` what production should run:

1. With `PROD_DEPLOY_FREEZE=true`, nothing is deployed and `deploy:main` is removed from every PR. A push during the freeze fails the run, so it doesn't go unnoticed.
2. Otherwise the earliest-labelled `deploy:main` PR that qualifies holds production; anything else runs the latest `main`.
3. It deploys when that differs from the service labels `twys-source` and `twys-sha`.

Every deploy builds the image (or reuses it), creates indexes, deploys a candidate revision without traffic, smoke-tests the candidate URL and only then moves all traffic. A failed smoke test leaves production on the previous revision. Scripts always come from `main` (`trusted/`); a held PR's code is only uploaded to Cloud Build.

Scheduled runs and hold triggers never move production from one `main` commit to another, so a failed deploy or a rollback isn't undone every 10 minutes. Re-run with **Actions → Deploy production → Run workflow** (`reason: manual`). The exception: a `main` commit whose push run never got to try (it was queued and replaced) is deployed by the next run.

### The temporary `deploy:main` hold

Discouraged, and only with Fatih's approval each time (spec §10.8.2). It puts an unmerged PR on production for at most 4 hours (`PROD_HOLD_MAX_HOURS` may lower it).

| Situation | Result |
| --- | --- |
| Label added to a PR with green CI that contains the latest `main` | The PR is deployed to production; its comment shows the end time |
| CI still running for the PR's head | Nothing changes yet; the next run checks again |
| A push to the held PR | The new commit is deployed once its CI is green |
| A second PR is labelled | It loses the label, with a comment naming the PR that holds production |
| Time is up, label removed, PR closed or merged, anything merged to `main`, CI fails, or the PR falls behind `main` | The label is removed (with the reason) and production returns to the latest `main` |
| The hold deploy fails | The hold ends and production returns to `main` |
| `PROD_DEPLOY_FREEZE=true` | The label is removed and nothing is deployed |
| A PR from a fork | The label is removed |

Each PR gets one comment (`<!-- production-hold -->`), kept up to date.

### From a developer machine

```bash
ENVIRONMENT=test make deploy   # current commit to test, labelled "<branch> · <sha>"
make deploy                    # production: needs approval, only from a clean, pushed main;
                               # refused during a hold and during the freeze
```

## Smoke test

`scripts/gcp/smoke-test.sh` checks `/api/health`, `/api/public-config` (the right environment, no label in production) and the landing page. Cloud Run reserves `/healthz`, so the app doesn't use it.

## Rollback

```bash
make rollback   # needs approval; refused while a PR carries deploy:main
```

Sends all production traffic to the newest ready revision that runs the image tagged `previous`, swaps the `serving` and `previous` tags, records `twys-source=rollback` and smoke-tests the service. Running it twice undoes it. It works during the event freeze. Production stays rolled back until the next merge to `main` or a manual run of the workflow.

## Event mode

```bash
make event-mode-on    # two hours before the event; needs approval; refused during a hold
make event-mode-off   # after the event
```

`on` sets `PROD_DEPLOY_FREEZE=true` and keeps one instance warm, using the service-level minimum (`--min 1`), which creates no revision and doesn't touch traffic. `off` sets the minimum back to 0 and lifts the freeze. Terraform ignores the service-level minimum.

## Resetting test data

```bash
CONFIRM=test make gcp-test-reset
```

Deletes every document in the `test` database except `config/hosts`, and every object in the test files bucket. It refuses without `CONFIRM=test`, or if the database or bucket isn't the test one. Afterwards testers sign in again, re-create their pools and, if their key cookies expired, re-enter their keys. Tell Fatih before running it.
