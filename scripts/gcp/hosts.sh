#!/usr/bin/env bash
# Manage the host allowlist, config/hosts in ENVIRONMENT's database (spec §3.2).
#   hosts.sh list
#   hosts.sh add <email>
#   hosts.sh remove <email>
# The document holds `emails`, an array of lower-case addresses. A missing or
# empty list gives nobody host features (fail closed).
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=SCRIPTDIR/common.sh
source "$here/common.sh"

action="${1:?usage: hosts.sh list|add <email>|remove <email>}"
doc="projects/${PROJECT_ID}/databases/${DATABASE}/documents/config/hosts"
base="https://firestore.googleapis.com/v1/projects/${PROJECT_ID}/databases/${DATABASE}/documents"

list() {
  local out
  out="$(api GET "${base}/config/hosts")"
  if [ "${out##*$'\n'}" = 404 ]; then return 0; fi
  api_ok <<<"$out" | jq -r '.fields.emails.arrayValue.values // [] | .[].stringValue'
}

change() {
  local transform="$1" email
  email="$(tr '[:upper:]' '[:lower:]' <<<"${2:?missing email}")"
  [[ "$email" =~ ^[^@[:space:]]+@[^@[:space:]]+$ ]] || { echo "Not an email address." >&2; exit 2; }
  local body
  body="$(jq -nc --arg doc "$doc" --arg t "$transform" --arg e "$email" \
    '{writes: [{transform: {document: $doc, fieldTransforms: [{fieldPath: "emails", ($t): {values: [{stringValue: $e}]}}]}}]}')"
  api POST "${base}:commit" "$body" | api_ok >/dev/null
  echo "Hosts in ${DATABASE}: $(list | paste -sd, -)"
}

case "$action" in
  list) list ;;
  add) change appendMissingElements "${2:-}" ;;
  remove) change removeAllFromArray "${2:-}" ;;
  *) echo "Unknown action: $action" >&2; exit 2 ;;
esac
