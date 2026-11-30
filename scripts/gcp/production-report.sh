#!/usr/bin/env bash
# Report a production deploy on the PRs it concerns (spec §10.8.2). Runs in
# deploy-production.yml after every deploy attempt, from main.
#
# Inputs (environment): OUTCOME (job status), SHA, SOURCE (main | pr-N), PR,
# UNTIL, PREVIOUS_SOURCE, ENDED (why the previous hold ended), RUN_URL, MARKER.
# Every PR gets one hold comment, kept up to date. After a failed hold deploy it
# removes the label and dispatches the workflow again, so production returns to main.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=SCRIPTDIR/common.sh
source "$here/common.sh"

marker="${MARKER:-<!-- production-hold -->}"
short="${SHA:0:7}"
log="[Deploy log](${RUN_URL:-}) · $(TZ="$APP_TIME_ZONE" date '+%Y-%m-%d %H:%M %Z')"

# The PR that held production before this run, if the hold moved away from it.
previous=""
if [[ "${PREVIOUS_SOURCE:-}" == pr-* ]] && [ "$PREVIOUS_SOURCE" != "$SOURCE" ]; then
  previous="${PREVIOUS_SOURCE#pr-}"
fi

if [ "$OUTCOME" = success ]; then
  if [[ "$SOURCE" == pr-* ]]; then
    upsert_comment "$PR" "$marker" "🚀 **Production runs this PR** at ${short} until **${UNTIL}**.

New commits are deployed to production too while the \`${HOLD_LABEL}\` label is on, CI is green and the branch contains the latest \`main\`. When the hold ends, production returns to the latest \`main\` automatically.

${log}"
  fi
  if [ -n "$previous" ]; then
    upsert_comment "$previous" "$marker" "✅ **The production hold ended.** ${ENDED:-}

Production runs ${SOURCE} at ${short} again.

${log}"
  fi
  exit 0
fi

# The deploy failed; production keeps serving its previous revision.
if [[ "$SOURCE" == pr-* ]]; then
  gh pr edit "$PR" -R "$REPO" --remove-label "$HOLD_LABEL" >/dev/null || true
  upsert_comment "$PR" "$marker" "❌ **Deploying ${short} to production failed, so the hold ended.** Production keeps its previous revision and returns to \`main\` next.

${log}"
  # Events created with GITHUB_TOKEN don't start workflows, except workflow_dispatch.
  gh workflow run deploy-production.yml -R "$REPO" --ref main -f reason=hold
fi
if [ -n "$previous" ]; then
  upsert_comment "$previous" "$marker" "⚠️ **The production hold ended,** ${ENDED:-} but returning production to ${SOURCE} at ${short} failed. Production still runs this PR's last deployed commit; the next run tries again. Fatih: check the deploy log.

${log}"
fi
echo "::error::Deploying ${SOURCE} ${short} to production failed; production keeps its previous revision."
exit 1
