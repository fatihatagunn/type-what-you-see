# Shared settings for the scripts in scripts/gcp (spec §10.9.2). Source, don't run.
# Every resource name is derived from ENVIRONMENT. Keep in sync with
# infra/terraform/modules/environment/main.tf.
# shellcheck shell=bash
PROJECT_ID="${PROJECT_ID:-type-what-you-see}"
REGION="${REGION:-europe-west1}"
APP="type-what-you-see"
ENVIRONMENT="${ENVIRONMENT:-production}"
case "$ENVIRONMENT" in
  production) suffix="" DEFAULT_DATABASE="(default)" ;;
  test) suffix="-test" DEFAULT_DATABASE="test" ;;
  *) echo "Unknown ENVIRONMENT: ${ENVIRONMENT} (use production or test)" >&2; exit 1 ;;
esac
SERVICE="${SERVICE:-${APP}${suffix}}"
REPOSITORY="${REPOSITORY:-${APP}${suffix}}"
SERVICE_ACCOUNT="${SERVICE_ACCOUNT:-${APP}${suffix}-run@${PROJECT_ID}.iam.gserviceaccount.com}"
BUILD_SERVICE_ACCOUNT="${BUILD_SERVICE_ACCOUNT:-${APP}${suffix}-build@${PROJECT_ID}.iam.gserviceaccount.com}"
DATABASE="${DATABASE:-$DEFAULT_DATABASE}"
FILES_BUCKET="${FILES_BUCKET:-${PROJECT_ID}-files${suffix}}"
BUILD_BUCKET="${BUILD_BUCKET:-${PROJECT_ID}-builds${suffix}}"
IMAGE_BASE="${IMAGE_BASE:-${REGION}-docker.pkg.dev/${PROJECT_ID}/${REPOSITORY}/app}"
TF_IMAGE="${TF_IMAGE:-hashicorp/terraform:1.17.2}"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
export PROJECT_ID REGION APP ENVIRONMENT SERVICE REPOSITORY SERVICE_ACCOUNT \
  BUILD_SERVICE_ACCOUNT DATABASE FILES_BUCKET BUILD_BUCKET IMAGE_BASE TF_IMAGE REPO_ROOT

secret_name() { printf '%s%s' "$1" "$suffix"; } # secret_name cookie-keys -> cookie-keys-test

# The deterministic <service>-<project-number>.<region>.run.app URL, read from
# the service's run.googleapis.com/urls annotation (spec §10.9.2).
service_url() {
  gcloud run services describe "$SERVICE" --project "$PROJECT_ID" --region "$REGION" --format=json |
    jq -r '.metadata.annotations["run.googleapis.com/urls"] | fromjson | .[0]'
}

# Every run.app hostname of the service, one per line.
service_hosts() {
  gcloud run services describe "$SERVICE" --project "$PROJECT_ID" --region "$REGION" --format=json |
    jq -r '.metadata.annotations["run.googleapis.com/urls"] | fromjson | .[] | sub("^https://"; "")'
}

# Authenticated REST call: api <method> <url> [json-body]. Bills the app project.
api() {
  local method="$1" url="$2" body="${3:-}"
  local args=(-sS -X "$method" -H "Authorization: Bearer $(gcloud auth print-access-token)"
    -H "X-Goog-User-Project: $PROJECT_ID" -H "Content-Type: application/json" -w '\n%{http_code}')
  [ -n "$body" ] && args+=(--data-binary "$body")
  curl "${args[@]}" "$url"
}

# Splits api output: prints the body, returns 0 for 2xx, otherwise prints the
# body to stderr and returns 1. Pass extra accepted codes, e.g. `api_ok 409`.
api_ok() {
  local out code body
  out="$(cat)"
  code="${out##*$'\n'}"
  body="${out%$'\n'*}"
  if [[ "$code" == 2* ]] || [[ " $* " == *" $code "* ]]; then
    printf '%s\n' "$body"
  else
    printf 'HTTP %s: %s\n' "$code" "$body" >&2
    return 1
  fi
}

# GitHub side of the production workflow (spec §10.8).
REPO="${GITHUB_REPOSITORY:-fatihatagunn/type-what-you-see}"
HOLD_LABEL="${HOLD_LABEL:-deploy:main}"
# Keep in sync with APP_TIME_ZONE in infra/terraform/modules/environment/settings.tf.
APP_TIME_ZONE="${APP_TIME_ZONE:-Europe/Istanbul}"
export REPO HOLD_LABEL APP_TIME_ZONE

# Keeps one comment per PR, found by its first line: upsert_comment <pr> <marker> <text>.
upsert_comment() {
  local pr="$1" marker="$2" body id
  body="$(printf '%s\n%s' "$marker" "$3")"
  id="$(MARKER="$marker" gh api "repos/${REPO}/issues/${pr}/comments" --paginate \
    --jq '.[] | select(.body | startswith(env.MARKER)) | .id' | tail -n 1)"
  if [ -n "$id" ]; then
    gh api -X PATCH "repos/${REPO}/issues/comments/${id}" -f body="$body" >/dev/null
  else
    gh pr comment "$pr" -R "$REPO" --body "$body" >/dev/null
  fi
}

# Open PRs that carry the deploy:main label, space separated. Empty means no hold.
held_prs() {
  gh pr list -R "$REPO" --label "$HOLD_LABEL" --state open --json number --jq '[.[].number] | join(" ")'
}

# Refuses manual production changes while a PR holds production (spec §10.8).
refuse_during_hold() {
  local held
  held="$(held_prs)"
  [ -z "$held" ] || { echo "PR #${held} carries ${HOLD_LABEL} and may hold production; refusing." >&2; exit 1; }
}

# Refuses production deploys while the event freeze is on (spec §10.8, §13).
refuse_during_freeze() {
  [ "$(gh variable get PROD_DEPLOY_FREEZE -R "$REPO" 2>/dev/null || true)" != true ] ||
    { echo "PROD_DEPLOY_FREEZE is on; refusing to deploy production." >&2; exit 1; }
}
