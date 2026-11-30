#!/usr/bin/env bash
# Decide what production should run (spec §10.8.1). Runs in deploy-production.yml,
# always from main, as prod-deployer.
#
# Inputs (environment): EVENT (push | schedule | workflow_dispatch), REASON
# (manual | hold, for workflow_dispatch), FREEZE (PROD_DEPLOY_FREEZE),
# HOLD_MAX_HOURS (PROD_HOLD_MAX_HOURS, may only lower the 4-hour limit), MARKER.
# Outputs ($GITHUB_OUTPUT): action (none | deploy), sha, source (main | pr-N), pr,
# until (hold end, in APP_TIME_ZONE), previous_source, ended (why a hold ended).
#
# It changes only GitHub: it removes deploy:main from PRs that can't hold
# production and comments on them. Deploying is left to the workflow.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=SCRIPTDIR/common.sh
source "$here/common.sh"

event="${EVENT:-workflow_dispatch}"
reason="${REASON:-manual}"
marker="${MARKER:-<!-- production-hold -->}"
out="${GITHUB_OUTPUT:-/dev/stdout}"
max_hours=4
if [[ "${HOLD_MAX_HOURS:-}" =~ ^[0-9]+$ ]] && [ "$HOLD_MAX_HOURS" -lt 4 ]; then
  max_hours="$HOLD_MAX_HOURS"
fi
now="$(date -u +%s)"

# Removes the hold label and says why, in the PR's single hold comment.
drop() {
  local pr="$1" why="$2"
  gh pr edit "$pr" -R "$REPO" --remove-label "$HOLD_LABEL" >/dev/null
  upsert_comment "$pr" "$marker" "🔓 **This PR doesn't hold production.** ${why}"
  echo "PR #${pr}: label removed. ${why}"
  ended+="${pr}|${why}"$'\n'
}
ended=""

# When the label was last added, from the PR's timeline (epoch seconds).
labelled_at() {
  local at
  at="$(LABEL="$HOLD_LABEL" gh api "repos/${REPO}/issues/$1/timeline" --paginate \
    --jq '.[] | select(.event == "labeled" and .label.name == env.LABEL) | .created_at' | tail -n 1)"
  [ -n "$at" ] && jq -rn --arg t "$at" '$t | fromdateiso8601'
}

# CI for a commit: success, failure or pending (no completed run of ci.yml yet).
ci_state() {
  local run
  run="$(gh run list -R "$REPO" --workflow ci.yml --commit "$1" --limit 1 --json status,conclusion \
    --jq '.[0] // {} | "\(.status // "none") \(.conclusion // "")"')"
  case "$run" in
    "completed success") echo success ;;
    completed*) echo failure ;;
    *) echo pending ;;
  esac
}

main_sha="$(gh api "repos/${REPO}/commits/main" --jq .sha)"
labels="$(gcloud run services describe "$SERVICE" --project "$PROJECT_ID" --region "$REGION" \
  --format=json | jq -c '.metadata.labels // {}')"
actual_source="$(jq -r '.["twys-source"] // ""' <<<"$labels")"
actual_sha="$(jq -r '.["twys-sha"] // ""' <<<"$labels")"
echo "Production runs: ${actual_source:-unknown} ${actual_sha:0:7}. main is ${main_sha:0:7}."

labelled="$(gh pr list -R "$REPO" --label "$HOLD_LABEL" --state open --limit 100 \
  --json number,headRefOid,isCrossRepository)"

emit() {
  printf 'action=%s\nsha=%s\nsource=%s\npr=%s\nuntil=%s\nprevious_source=%s\nended=%s\n' \
    "$1" "$2" "$3" "$4" "$5" "$actual_source" "$6" >>"$out"
}

# 1. Freeze: no PR may hold production, and nothing is deployed.
if [ "${FREEZE:-false}" = true ]; then
  for pr in $(jq -r '.[].number' <<<"$labelled"); do
    drop "$pr" "The production deploy freeze is on (event), so nothing is deployed."
  done
  emit none "" "" "" "" ""
  echo "Freeze is on: nothing deployed."
  if [ "$event" = push ]; then
    echo "::error::main moved to ${main_sha:0:7} during the production freeze and was not deployed."
    exit 1
  fi
  exit 0
fi

# 2 and 3. One hold at a time: the earliest-labelled PR that still qualifies.
candidates=""
while read -r pr head cross; do
  [ -n "$pr" ] || continue
  if [ "$cross" = true ]; then
    drop "$pr" "Only PRs from this repository can hold production."
    continue
  fi
  at="$(labelled_at "$pr")" || at=""
  [ -n "$at" ] || at="$now"
  candidates+="${at} ${pr} ${head}"$'\n'
done < <(jq -r '.[] | "\(.number) \(.headRefOid) \(.isCrossRepository)"' <<<"$labelled")

holder="" holder_sha="" holder_until="" pending=""
while read -r at pr head; do
  [ -n "$pr" ] || continue
  if [ -n "$holder" ] || [ -n "$pending" ]; then
    drop "$pr" "PR #${holder:-$pending} holds production, and only one PR can hold it at a time. Add the label again after that hold ends, with Fatih's approval."
    continue
  fi
  end=$((at + max_hours * 3600))
  if [ "$now" -ge "$end" ]; then
    drop "$pr" "The ${max_hours}-hour limit was reached."
    continue
  fi
  behind="$(gh api "repos/${REPO}/compare/${main_sha}...${head}" --jq .behind_by)"
  if [ "$behind" != 0 ]; then
    drop "$pr" "It doesn't contain the latest \`main\` (${main_sha:0:7}). Update the branch, check it on test, and ask Fatih before labelling it again."
    continue
  fi
  case "$(ci_state "$head")" in
    failure)
      drop "$pr" "CI failed for ${head:0:7}."
      continue
      ;;
    pending)
      echo "PR #${pr}: CI is still running for ${head:0:7}; waiting for the next run."
      pending="$pr"
      continue
      ;;
  esac
  holder="$pr" holder_sha="$head"
  holder_until="$(TZ="$APP_TIME_ZONE" jq -rn --argjson e "$end" '$e | strflocaltime("%Y-%m-%d %H:%M %Z")')"
done < <(sort -n <<<"$candidates")

# Why the previous hold ended, for the report on that PR.
why=""
if [[ "$actual_source" == pr-* ]]; then
  previous="${actual_source#pr-}"
  if [ "$previous" != "$holder" ] && [ "$previous" != "$pending" ]; then
    why="$(grep "^${previous}|" <<<"$ended" | head -n 1 | cut -d'|' -f2- || true)"
    [ -n "$why" ] || why="The \`${HOLD_LABEL}\` label was removed, or the PR was closed or merged."
  fi
fi

# 4. Desired state.
if [ -n "$holder" ]; then
  want_source="pr-${holder}" want_sha="$holder_sha"
elif [ -n "$pending" ] && [ "$actual_source" = "pr-${pending}" ]; then
  # Keep the held PR's last deployed commit until CI finishes for the new one.
  want_source="$actual_source" want_sha="$actual_sha"
else
  want_source=main want_sha="$main_sha"
fi

# Whether a push run already tried to deploy this main commit. A queued push run
# can be replaced by a later scheduled run (concurrency), and then never runs.
push_attempted() {
  local runs
  # On an API error, assume it was attempted: deploying nothing is the safe default.
  runs="$(gh run list -R "$REPO" --workflow deploy-production.yml --event push --commit "$1" \
    --status completed --limit 20 --json conclusion --jq '.[] | select(.conclusion != "cancelled") | .conclusion')" || return 0
  [ -n "$runs" ]
}

# 5 and 6. Deploy when they differ. Scheduled runs and hold triggers never move
# production from one main commit to another, so a failed main deploy (or a
# rollback) isn't undone every 10 minutes; they only deploy a main commit whose
# push run never got to try.
action=none
if [ "$want_source" != "$actual_source" ] || [ "$want_sha" != "$actual_sha" ]; then
  if [[ "$want_source" == pr-* ]] || [[ "$actual_source" == pr-* ]]; then
    action=deploy
  elif [ "$event" = push ] || { [ "$event" = workflow_dispatch ] && [ "$reason" = manual ]; }; then
    action=deploy
  elif ! push_attempted "$want_sha"; then
    echo "The push run for ${want_sha:0:7} never ran; deploying it now."
    action=deploy
  fi
fi

emit "$action" "$want_sha" "$want_source" "$holder" "$holder_until" "$why"
echo "Decision: ${action} (${want_source} ${want_sha:0:7})."
