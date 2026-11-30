#!/usr/bin/env bash
# Deploy the current commit from a developer machine (spec §10.9.7).
#   ENVIRONMENT=test make deploy    test, labelled "<branch> · <short sha>"
#   make deploy                     production (approval required), from main only
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=SCRIPTDIR/common.sh
source "$here/common.sh"
repo="${GITHUB_REPOSITORY:-fatihatagunn/type-what-you-see}"

if ! git -C "$REPO_ROOT" diff --quiet || ! git -C "$REPO_ROOT" diff --cached --quiet; then
  echo "Commit or stash your changes first." >&2
  exit 1
fi
sha="$(git -C "$REPO_ROOT" rev-parse HEAD)"
branch="$(git -C "$REPO_ROOT" rev-parse --abbrev-ref HEAD)"

if [ "$ENVIRONMENT" = production ]; then
  [ "$branch" = main ] || { echo "Production deploys only from main." >&2; exit 1; }
  [ "$sha" = "$(git -C "$REPO_ROOT" ls-remote origin refs/heads/main | cut -f1)" ] ||
    { echo "Local main differs from origin/main." >&2; exit 1; }
  held="$(gh pr list -R "$repo" --label deploy:main --state open --json number --jq '.[].number')"
  [ -z "$held" ] || { echo "PR #$held holds production (deploy:main); refusing." >&2; exit 1; }
fi

"$here/build-image.sh" "$sha"
"$here/deploy-firestore.sh" --indexes-only
if [ "$ENVIRONMENT" = test ]; then
  "$here/deploy.sh" --direct "$sha" "${branch} · ${sha:0:7}" manual
  "$here/smoke-test.sh"
else
  "$here/deploy.sh" --candidate "$sha"
  "$here/smoke-test.sh" --candidate
  "$here/deploy.sh" --promote "$sha" main
fi
