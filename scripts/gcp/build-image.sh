#!/usr/bin/env bash
# Build the app image with Cloud Build (spec §10.6), or reuse an existing one.
# Usage: build-image.sh <git-sha> [source-dir]
# The script and cloudbuild.yaml come from this checkout. source-dir may be
# another checkout (a held PR in the production workflow), so that code never
# runs with deploy credentials.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=SCRIPTDIR/common.sh
source "$here/common.sh"
sha="${1:?usage: build-image.sh <git-sha> [source-dir]}"
source_dir="${2:-$REPO_ROOT}"
[[ "$sha" =~ ^[0-9a-f]{40}$ ]] || { echo "Use the full commit SHA." >&2; exit 2; }
image="${IMAGE_BASE}:${sha}"

if gcloud artifacts docker images describe "$image" --project "$PROJECT_ID" >/dev/null 2>&1; then
  echo "Reusing existing image ${image}"
  exit 0
fi

gcloud builds submit "$source_dir" \
  --project "$PROJECT_ID" --region "$REGION" \
  --config "$here/../../cloudbuild.yaml" \
  --substitutions "_IMAGE=${image},_CACHE_IMAGE=${IMAGE_BASE}:serving" \
  --service-account "projects/${PROJECT_ID}/serviceAccounts/${BUILD_SERVICE_ACCOUNT}" \
  --gcs-source-staging-dir "gs://${BUILD_BUCKET}/source" \
  --gcs-log-dir "gs://${BUILD_BUCKET}/logs"
