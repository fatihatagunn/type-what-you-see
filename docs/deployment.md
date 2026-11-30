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

Merging to `main` deploys production through `.github/workflows/deploy-production.yml`: a candidate revision without traffic, a smoke test, then all traffic to the candidate. (The workflow and the temporary `deploy:main` hold are added in a follow-up PR.)

### From a developer machine

```bash
ENVIRONMENT=test make deploy   # current commit to test, labelled "<branch> · <sha>"
make deploy                    # production: needs approval, only from a clean, pushed main
```

## Smoke test

`scripts/gcp/smoke-test.sh` checks `/api/health`, `/api/public-config` (the right environment, no label in production) and the landing page. Cloud Run reserves `/healthz`, so the app doesn't use it.

## Not yet written

Reset (`CONFIRM=test make gcp-test-reset`), rollback and event mode arrive with the production workflow.
