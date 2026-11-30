#!/usr/bin/env bash
# Roll out an image built by build-image.sh (spec §10.8.3, §10.9.5).
#
#   deploy.sh --direct <sha> <label>      test: deploy and send all traffic
#   deploy.sh --candidate <sha>           deploy a revision without traffic, tagged candidate
#   deploy.sh --promote <sha> <source>    send all traffic to the candidate and record it
#   deploy.sh --record <sha> <source>     record what runs (labels, image tags); used by rollback.sh
#
# Only the image (and ENVIRONMENT_LABEL in test) changes. Every other setting
# belongs to Terraform.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=SCRIPTDIR/common.sh
source "$here/common.sh"

mode="${1:?usage: deploy.sh --direct|--candidate|--promote|--record <sha> [...]}"
sha="${2:?missing sha}"
[[ "$sha" =~ ^[0-9a-f]{40}$ ]] || { echo "Use the full commit SHA." >&2; exit 2; }
image="${IMAGE_BASE}:${sha}"
run=(--project "$PROJECT_ID" --region "$REGION" --quiet)

# Records what runs in the service labels without creating a revision.
set_labels() {
  local source="$1"
  local url="https://run.googleapis.com/v2/projects/${PROJECT_ID}/locations/${REGION}/services/${SERVICE}"
  local labels
  labels="$(api GET "$url" | api_ok | jq -c --arg src "$source" --arg sha "$sha" \
    '(.labels // {}) + {"twys-source": $src, "twys-sha": $sha}')"
  api PATCH "${url}?updateMask=labels" "{\"labels\": ${labels}}" | api_ok >/dev/null
}

# Points a tag at a version, creating it if needed. Uses the REST API because
# `gcloud artifacts docker tags add` deletes and re-creates an existing tag,
# and the deployer may update tags but not delete them.
set_tag() {
  local tag="$1" version="$2" out
  out="$(api GET "${packages}/tags/${tag}")"
  if [ "${out##*$'\n'}" = 404 ]; then
    api POST "${packages}/tags?tagId=${tag}" "{\"version\": \"${version}\"}" | api_ok >/dev/null
  else
    api_ok <<<"$out" >/dev/null
    api PATCH "${packages}/tags/${tag}?updateMask=version" "{\"version\": \"${version}\"}" | api_ok >/dev/null
  fi
}

# Moves the image tags: the old serving image becomes previous, so the
# cleanup policy never deletes a running or rollback image (spec §10.3).
move_tags() {
  packages="https://artifactregistry.googleapis.com/v1/projects/${PROJECT_ID}/locations/${REGION}/repositories/${REPOSITORY}/packages/app"
  local digest current
  digest="$(gcloud artifacts docker images describe "$image" --project "$PROJECT_ID" \
    --format='value(image_summary.digest)')"
  local version="projects/${PROJECT_ID}/locations/${REGION}/repositories/${REPOSITORY}/packages/app/versions/${digest}"
  current="$(api GET "${packages}/tags/serving" | api_ok 404 | jq -r '.version // empty')"
  [ "$current" = "$version" ] && return 0
  [ -n "$current" ] && set_tag previous "$current"
  set_tag serving "$version"
}

case "$mode" in
  --direct)
    [ "$ENVIRONMENT" = test ] || { echo "--direct is for test only; production uses --candidate and --promote." >&2; exit 2; }
    label="${3:?missing label}"
    # ^|^ switches gcloud's list separator so the label may contain commas.
    gcloud run deploy "$SERVICE" --image "$image" "${run[@]}" \
      --update-env-vars "^|^ENVIRONMENT_LABEL=${label}"
    move_tags
    set_labels "${4:-manual}"
    ;;
  --candidate)
    gcloud run deploy "$SERVICE" --image "$image" "${run[@]}" --no-traffic --tag candidate
    ;;
  --promote)
    source="${3:?missing source (main or pr-N)}"
    revision="$(gcloud run services describe "$SERVICE" --project "$PROJECT_ID" --region "$REGION" --format=json |
      jq -r '.status.traffic[] | select(.tag == "candidate") | .revisionName')"
    [ -n "$revision" ] || { echo "No candidate revision." >&2; exit 1; }
    gcloud run services update-traffic "$SERVICE" "${run[@]}" --to-revisions "${revision}=100"
    move_tags
    set_labels "$source"
    ;;
  --record)
    move_tags
    set_labels "${3:?missing source}"
    ;;
  *)
    echo "Unknown mode: $mode" >&2
    exit 2
    ;;
esac
echo "Deployed ${sha:0:7} to ${SERVICE}: $(service_url)"
