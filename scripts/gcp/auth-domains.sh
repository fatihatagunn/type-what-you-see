#!/usr/bin/env bash
# Add ENVIRONMENT's Cloud Run hostnames to the Firebase Auth authorised domains
# (spec §10.9.4). Existing domains are kept. Idempotent.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=SCRIPTDIR/common.sh
source "$here/common.sh"

url="https://identitytoolkit.googleapis.com/admin/v2/projects/${PROJECT_ID}/config"
current="$(api GET "$url" | api_ok | jq -c '.authorizedDomains // []')"
wanted="$(service_hosts | jq -R . | jq -sc --argjson cur "$current" '($cur + .) | unique')"
if [ "$(jq -c 'sort' <<<"$current")" = "$(jq -c 'sort' <<<"$wanted")" ]; then
  echo "Authorised domains already include ${SERVICE}."
  exit 0
fi
api PATCH "${url}?updateMask=authorizedDomains" "{\"authorizedDomains\": ${wanted}}" | api_ok >/dev/null
echo "Authorised domains: $(jq -r 'join(", ")' <<<"$wanted")"
