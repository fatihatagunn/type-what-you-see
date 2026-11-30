#!/usr/bin/env bash
# Configure GitHub for ENVIRONMENT (spec §10.9.4): repository variables (not
# secrets; none of these values is sensitive) and the deploy label. Idempotent.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=SCRIPTDIR/common.sh
source "$here/common.sh"
repo="${GITHUB_REPOSITORY:-fatihatagunn/type-what-you-see}"

provider="$("$here/terraform.sh" shared output -raw workload_identity_provider)"
deployer="$("$here/terraform.sh" "$ENVIRONMENT" output -raw deployer)"

gh variable set GCP_WORKLOAD_IDENTITY_PROVIDER -R "$repo" --body "$provider"
if [ "$ENVIRONMENT" = test ]; then
  gh variable set GCP_TEST_DEPLOYER -R "$repo" --body "$deployer"
  gh label create deploy:test -R "$repo" --force --color FBCA04 \
    --description "Deploy this PR to the test environment (one PR at a time)"
else
  gh variable set GCP_PROD_DEPLOYER -R "$repo" --body "$deployer"
  # Never overwrite a freeze that is on.
  if ! gh variable list -R "$repo" --json name --jq '.[].name' | grep -qx PROD_DEPLOY_FREEZE; then
    gh variable set PROD_DEPLOY_FREEZE -R "$repo" --body false
  fi
  gh label create deploy:main -R "$repo" --force --color B60205 \
    --description "Temporary: puts this PR on production for at most 4 hours. Needs Fatih's approval every time."
fi
echo "GitHub configured for ${ENVIRONMENT}."
