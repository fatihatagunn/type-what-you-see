#!/usr/bin/env bash
# Run Terraform for one root in a pinned container (spec §10.3).
#
#   scripts/gcp/terraform.sh <shared|production|test> plan
#   scripts/gcp/terraform.sh <shared|production|test> apply
#
# `plan` writes <root>/tfplan. `apply` applies exactly that saved plan, so what
# was reviewed is what is applied. Credentials are a short-lived access token
# from gcloud, passed by name only so it never appears in the process list or
# in logs. Never run this from CI.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=common.sh
source "$here/common.sh"

root="${1:?usage: terraform.sh <shared|production|test> <plan|apply|output|init>}"
action="${2:?usage: terraform.sh <root> <plan|apply|output|init>}"
case "$root" in shared | production | test) ;; *) echo "Unknown root: $root" >&2; exit 2 ;; esac
[ -n "${CI:-}" ] && { echo "Terraform never runs in CI (spec §10.3)." >&2; exit 1; }

GOOGLE_OAUTH_ACCESS_TOKEN="$(gcloud auth print-access-token)"
export GOOGLE_OAUTH_ACCESS_TOKEN

tf() {
  docker run --rm -i \
    -e GOOGLE_OAUTH_ACCESS_TOKEN \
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
