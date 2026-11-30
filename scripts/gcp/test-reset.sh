#!/usr/bin/env bash
# Wipe test data (spec §10.9.6): `CONFIRM=test make gcp-test-reset`.
# Deletes every document in the test database except config/hosts, and every
# object in the test files bucket. Refuses unless ENVIRONMENT=test, the database
# is `test` and CONFIRM=test, so it can't be pointed at production by mistake.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=SCRIPTDIR/common.sh
source "$here/common.sh"

if [ "$ENVIRONMENT" != test ] || [ "$DATABASE" != test ] || [ "${CONFIRM:-}" != test ] ||
  [ "$FILES_BUCKET" != "${PROJECT_ID}-files-test" ]; then
  echo "Refusing: this wipes test data only. Run: CONFIRM=test make gcp-test-reset" >&2
  exit 1
fi
[ -z "${CI:-}" ] || { echo "The reset runs from a developer machine, not CI." >&2; exit 1; }

base="https://firestore.googleapis.com/v1/projects/${PROJECT_ID}/databases/${DATABASE}/documents"

# Keep the allowlist: bulk delete removes every collection, then it is written back.
# The saved copy stays in a private temporary file, never on screen.
saved="$(mktemp)"
trap 'rm -f "$saved"' EXIT
out="$(api GET "${base}/config/hosts")"
if [ "${out##*$'\n'}" = 404 ]; then
  echo '{}' >"$saved"
else
  api_ok <<<"$out" | jq -c '{fields: (.fields // {})}' >"$saved"
fi

echo "Deleting every document in database ${DATABASE}..."
gcloud firestore bulk-delete --project "$PROJECT_ID" --database "$DATABASE" --quiet

if [ "$(jq -r '.fields | length // 0' "$saved")" != 0 ]; then
  api PATCH "${base}/config/hosts" "$(cat "$saved")" | api_ok >/dev/null
fi
echo "Hosts kept: $("$here/hosts.sh" list | wc -l | tr -d ' ')"

echo "Deleting every object in gs://${FILES_BUCKET}..."
if [ -n "$(gcloud storage ls "gs://${FILES_BUCKET}/" --project "$PROJECT_ID" | head -n 1)" ]; then
  gcloud storage rm --recursive "gs://${FILES_BUCKET}/**" --project "$PROJECT_ID" --quiet
fi

cat <<'EOF'
Test data reset. Testers now need to:
  - sign in again,
  - re-create their pools,
  - re-enter their keys if their key cookies have expired.
EOF
