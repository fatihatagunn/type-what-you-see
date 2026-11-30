#!/usr/bin/env bash
# Run Terraform for one root in a pinned container (spec §10.3).
#
#   scripts/gcp/terraform.sh <shared|production|test> plan
#   scripts/gcp/terraform.sh <shared|production|test> apply
#   scripts/gcp/terraform.sh <shared|production|test> output [args]
#
# `plan` writes <root>/tfplan. `apply` applies exactly that saved plan, so what
# was reviewed is what is applied. Credentials are a short-lived access token
# from gcloud, passed by name only so it never appears in the process list or
# in logs. Never run this from CI.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"

root="${1:?usage: terraform.sh <shared|production|test> <plan|apply|output|init>}"
action="${2:?usage: terraform.sh <root> <plan|apply|output|init>}"
case "$root" in
  shared) export ENVIRONMENT=production ;; # only for common.sh; shared has no environment
  production | test) export ENVIRONMENT="$root" ;;
  *) echo "Unknown root: $root" >&2; exit 2 ;;
esac
# shellcheck source=SCRIPTDIR/common.sh
source "$here/common.sh"
[ -n "${CI:-}" ] && { echo "Terraform never runs in CI (spec §10.3)." >&2; exit 1; }

GOOGLE_OAUTH_ACCESS_TOKEN="$(gcloud auth print-access-token)"
export GOOGLE_OAUTH_ACCESS_TOKEN

# Deploys own ENVIRONMENT_LABEL. Pass the running value back so that a plan
# after a deploy stays clean (spec §10.3).
TF_VAR_environment_label=""
if [ "$root" = test ]; then
  TF_VAR_environment_label="$(gcloud run services describe "$SERVICE" --project "$PROJECT_ID" \
    --region "$REGION" --format=json 2>/dev/null |
    jq -r '.spec.template.spec.containers[0].env[]? | select(.name == "ENVIRONMENT_LABEL") | .value' || true)"
fi
export TF_VAR_environment_label

tf() {
  docker run --rm -i \
    -e GOOGLE_OAUTH_ACCESS_TOKEN \
    -e TF_VAR_environment_label \
    -e TF_IN_AUTOMATION=1 \
    -v "$REPO_ROOT/infra/terraform:/tf" \
    -w "/tf/$root" \
    "$TF_IMAGE" "$@"
}

tf init -input=false -reconfigure >/dev/null
case "$action" in
  init) echo "Initialised $root." ;;
  plan) tf plan -input=false -lock-timeout=60s -out=tfplan ;;
  apply)
    [ -f "$REPO_ROOT/infra/terraform/$root/tfplan" ] || { echo "Run plan first." >&2; exit 1; }
    tf apply -input=false -lock-timeout=60s tfplan
    rm -f "$REPO_ROOT/infra/terraform/$root/tfplan"
    ;;
  output) tf output "${@:3}" ;;
  *) echo "Unknown action: $action" >&2; exit 2 ;;
esac
