#!/usr/bin/env bash
# Deploy Firestore indexes or security rules for ENVIRONMENT's database
# (spec §10.9.5) with the REST APIs, so the runner needs no Node.js.
#
#   deploy-firestore.sh --indexes-only [--from <firestore.indexes.json>]
#   deploy-firestore.sh --rules        (Fatih or Claude Code only; never CI, §9.4)
#
# Indexes are additive: existing ones are kept, missing ones are created.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=SCRIPTDIR/common.sh
source "$here/common.sh"

mode="${1:?usage: deploy-firestore.sh --indexes-only [--from file] | --rules}"
indexes_file="$REPO_ROOT/firestore.indexes.json"
[ "${2:-}" = --from ] && indexes_file="${3:?missing file}"
firestore="https://firestore.googleapis.com/v1/projects/${PROJECT_ID}/databases/${DATABASE}"

deploy_indexes() {
  local count=0 index group body
  while IFS= read -r index; do
    group="$(jq -r .collectionGroup <<<"$index")"
    body="$(jq -c '{queryScope, fields}' <<<"$index")"
    api POST "${firestore}/collectionGroups/${group}/indexes" "$body" | api_ok 409 >/dev/null
    count=$((count + 1))
  done < <(jq -c '.indexes[]' "$indexes_file")
  echo "Indexes checked for database ${DATABASE}: ${count} (new ones build in the background)."
}

deploy_rules() {
  [ -z "${CI:-}" ] || { echo "Rules are never deployed from CI (spec §9.4)." >&2; exit 1; }
  local rules="https://firebaserules.googleapis.com/v1/projects/${PROJECT_ID}"
  local release="cloud.firestore"
  [ "$DATABASE" = "(default)" ] || release="cloud.firestore/${DATABASE}"
  local body ruleset
  body="$(jq -n --rawfile src "$REPO_ROOT/firestore.rules" \
    '{source: {files: [{name: "firestore.rules", content: $src}]}}')"
  ruleset="$(api POST "${rules}/rulesets" "$body" | api_ok | jq -r .name)"
  local release_name="projects/${PROJECT_ID}/releases/${release}"
  if api GET "${rules}/releases/${release}" | api_ok >/dev/null 2>&1; then
    api PATCH "${rules}/releases/${release}" \
      "$(jq -nc --arg n "$release_name" --arg r "$ruleset" '{release: {name: $n, rulesetName: $r}}')" | api_ok >/dev/null
  else
    api POST "${rules}/releases" \
      "$(jq -nc --arg n "$release_name" --arg r "$ruleset" '{name: $n, rulesetName: $r}')" | api_ok >/dev/null
  fi
  echo "Rules released for database ${DATABASE}: ${ruleset}"
}

case "$mode" in
  --indexes-only) deploy_indexes ;;
  --rules) deploy_rules ;;
  *) echo "Unknown mode: $mode" >&2; exit 2 ;;
esac
