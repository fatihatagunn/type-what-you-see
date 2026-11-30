#!/usr/bin/env bash
# Send production traffic back to the previous revision (spec §10.8, §13).
# `make rollback`; needs Fatih's approval, and refuses while a PR holds production.
#
# "Previous" is the image tagged `previous` in Artifact Registry: what served
# before the last promote. The newest ready revision running that image gets
# all traffic, and the tags swap, so running rollback twice undoes itself.
# Allowed during the event freeze: it is the event-day fallback.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=SCRIPTDIR/common.sh
source "$here/common.sh"

[ "$ENVIRONMENT" = production ] || { echo "Rollback is for production." >&2; exit 2; }
[ -z "${CI:-}" ] || { echo "Rollback runs from a developer machine, not CI." >&2; exit 1; }
refuse_during_hold

packages="https://artifactregistry.googleapis.com/v1/projects/${PROJECT_ID}/locations/${REGION}/repositories/${REPOSITORY}/packages/app"
version="$(api GET "${packages}/tags/previous" | api_ok | jq -r '.version')"
digest="${version##*/versions/}"

current="$(gcloud run services describe "$SERVICE" --project "$PROJECT_ID" --region "$REGION" --format=json |
  jq -r '[.status.traffic[] | select((.percent // 0) > 0)] | if length == 1 then .[0].revisionName else "" end')"
[ -n "$current" ] || { echo "Traffic is split or unknown; fix it by hand in the console." >&2; exit 1; }

target="$(gcloud run revisions list --service "$SERVICE" --project "$PROJECT_ID" --region "$REGION" --format=json |
  jq -r --arg d "@${digest}" --arg cur "$current" '
    [.[] | select(.metadata.name != $cur)
         | select(.status.imageDigest // "" | endswith($d))
         | select(any(.status.conditions[]?; .type == "Ready" and .status == "True"))]
    | sort_by(.metadata.creationTimestamp) | last
    | if . == null then "" else "\(.metadata.name) \(.spec.containers[0].image)" end')"
[ -n "$target" ] || { echo "No ready revision runs the previous image (${digest})." >&2; exit 1; }
revision="${target%% *}"
sha="${target##*:}"
[[ "$sha" =~ ^[0-9a-f]{40}$ ]] || { echo "Can't tell the commit of ${revision}." >&2; exit 1; }

echo "Production serves ${current}."
echo "Roll back to ${revision} (commit ${sha:0:7})?"
read -r -p "Type 'rollback' to continue: " answer
[ "$answer" = rollback ] || { echo "Nothing changed."; exit 1; }

gcloud run services update-traffic "$SERVICE" --project "$PROJECT_ID" --region "$REGION" --quiet \
  --to-revisions "${revision}=100"
"$here/deploy.sh" --record "$sha" rollback
"$here/smoke-test.sh"
echo "Rolled back. The next merge to main deploys main again; scheduled runs leave the rollback alone."
