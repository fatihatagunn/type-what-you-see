#!/usr/bin/env bash
# Smoke-test a deployment (spec §10.8.3).
#   smoke-test.sh --candidate   the revision tagged candidate
#   smoke-test.sh               the service URL
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=SCRIPTDIR/common.sh
source "$here/common.sh"

if [ "${1:-}" = --candidate ]; then
  url="$(gcloud run services describe "$SERVICE" --project "$PROJECT_ID" --region "$REGION" --format=json |
    jq -r '.status.traffic[] | select(.tag == "candidate") | .url')"
else
  url="$(service_url)"
fi
[ -n "$url" ] && [ "$url" != null ] || { echo "No URL to test." >&2; exit 1; }
echo "Smoke-testing $url"

fail() { echo "Smoke test failed: $*" >&2; exit 1; }
get() { curl -sS --retry 3 --retry-all-errors --max-time 20 "$@"; }

[ "$(get -o /dev/null -w '%{http_code}' "$url/api/health")" = 200 ] || fail "/api/health"

config="$(get "$url/api/public-config")" || fail "/api/public-config"
env="$(jq -r .environment <<<"$config")"
label="$(jq -r '.environmentLabel // ""' <<<"$config")"
[ "$env" = "$ENVIRONMENT" ] || fail "environment is '$env', expected '$ENVIRONMENT'"
if [ "$ENVIRONMENT" = production ] && [ -n "$label" ]; then fail "production has a label"; fi

[ "$(get -L -o /dev/null -w '%{http_code}' "$url/")" = 200 ] || fail "landing page"
echo "Smoke test passed."
