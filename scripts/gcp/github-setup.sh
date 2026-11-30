#!/usr/bin/env bash
# Configure GitHub for ENVIRONMENT (spec §10.9.4): repository variables (not
# secrets; none of these values is sensitive) and the deploy label. Idempotent.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=SCRIPTDIR/common.sh
source "$here/common.sh"

provider="$("$here/terraform.sh" shared output -raw workload_identity_provider)"
deployer="$("$here/terraform.sh" "$ENVIRONMENT" output -raw deployer)"

gh variable set GCP_WORKLOAD_IDENTITY_PROVIDER -R "$REPO" --body "$provider"
if [ "$ENVIRONMENT" = test ]; then
  gh variable set GCP_TEST_DEPLOYER -R "$REPO" --body "$deployer"
  gh label create deploy:test -R "$REPO" --force --color FBCA04 \
    --description "Deploy this PR to the test environment (one PR at a time)"
else
  gh variable set GCP_PROD_DEPLOYER -R "$REPO" --body "$deployer"
  # Never overwrite a freeze that is on.
  if ! gh variable list -R "$REPO" --json name --jq '.[].name' | grep -qx PROD_DEPLOY_FREEZE; then
    gh variable set PROD_DEPLOY_FREEZE -R "$REPO" --body false
  fi
  gh label create deploy:main -R "$REPO" --force --color B60205 \
    --description "Temporary: puts this PR on production for at most 4 hours. Needs Fatih's approval every time."
fi
echo "GitHub configured for ${ENVIRONMENT}."
