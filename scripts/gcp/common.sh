# Shared settings for the scripts in scripts/gcp (spec §10). Source, don't run.
# shellcheck shell=bash
PROJECT_ID="${PROJECT_ID:-type-what-you-see}"
REGION="${REGION:-europe-west1}"
TF_IMAGE="${TF_IMAGE:-hashicorp/terraform:1.17.2}"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
export PROJECT_ID REGION TF_IMAGE REPO_ROOT
