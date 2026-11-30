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
