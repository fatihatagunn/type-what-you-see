#!/usr/bin/env bash
# Event mode for production (spec §13): `make event-mode-on` / `make event-mode-off`.
#   on   turns the deploy freeze on and keeps 1 instance warm; refuses while a PR holds production
#   off  lets production scale to zero and lifts the deploy freeze
# Uses the service-level minimum (`--min`), which changes no revision and no
# traffic. Terraform ignores it (infra/terraform/modules/environment/run.tf).
# Needs Fatih's approval: one warm instance costs money while it runs.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=SCRIPTDIR/common.sh
source "$here/common.sh"

mode="${1:?usage: event-mode.sh on|off}"
[ "$ENVIRONMENT" = production ] || { echo "Event mode is for production." >&2; exit 2; }
[ -z "${CI:-}" ] || { echo "Event mode runs from a developer machine, not CI." >&2; exit 1; }

case "$mode" in
  on)
    refuse_during_hold
    gh variable set PROD_DEPLOY_FREEZE -R "$REPO" --body true
    gcloud run services update "$SERVICE" --project "$PROJECT_ID" --region "$REGION" --quiet --min 1
    ;;
  off)
    gcloud run services update "$SERVICE" --project "$PROJECT_ID" --region "$REGION" --quiet --min 0
    gh variable set PROD_DEPLOY_FREEZE -R "$REPO" --body false
    ;;
  *)
    echo "Unknown mode: $mode" >&2
    exit 2
    ;;
esac

min="$(gcloud run services describe "$SERVICE" --project "$PROJECT_ID" --region "$REGION" --format=json |
  jq -r '.metadata.annotations["run.googleapis.com/minScale"] // "0"')"
echo "Event mode ${mode}: minimum instances ${min}, PROD_DEPLOY_FREEZE=$(gh variable get PROD_DEPLOY_FREEZE -R "$REPO")."
