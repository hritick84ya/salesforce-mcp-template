#!/usr/bin/env bash
# Deploys the template, activates both MCP servers, gives you access and loads sample data.
# Usage: scripts/setup.sh <org-alias> [--no-sample-data]
set -euo pipefail

ORG="${1:?Usage: scripts/setup.sh <org-alias> [--no-sample-data]}"
SAMPLE=true
[[ "${2:-}" == "--no-sample-data" ]] && SAMPLE=false

echo "==> Deploying tools, flow, permission set and MCP servers"
sf project deploy start --target-org "$ORG" --source-dir force-app \
  --test-level RunSpecifiedTests --tests McpToolsTests --wait 30

echo "==> Assigning MCP Sales Assistant and Manage Headless Toolkit to you"
sf org assign permset --target-org "$ORG" --name MCP_Sales_Assistant || true
sf org assign permset --target-org "$ORG" --name HeadlessToolkitManage || true

echo "==> Activating the MCP servers"
for SERVER in SalesAssistantRead SalesAssistantWrite; do
  SERVER_ID=$(sf data query --target-org "$ORG" --use-tooling-api --json \
    --query "SELECT Id FROM McpServerDefinition WHERE DeveloperName = '$SERVER'" |
    node -e "let s='';process.stdin.on('data',d=>s+=d).on('end',()=>console.log(JSON.parse(s).result.records[0].Id))")
  ACTIVE=$(sf data query --target-org "$ORG" --use-tooling-api --json \
    --query "SELECT COUNT() FROM McpServerAccess WHERE McpServerId = '$SERVER_ID' AND Active = true" |
    node -e "let s='';process.stdin.on('data',d=>s+=d).on('end',()=>console.log(JSON.parse(s).result.totalSize))")
  if [[ "$ACTIVE" == "0" ]]; then
    sf data create record --target-org "$ORG" --use-tooling-api --sobject McpServerAccess \
      --values "DeveloperName=$SERVER MasterLabel=$SERVER Active=true McpServerId=$SERVER_ID" > /dev/null
    echo "    $SERVER activated"
  else
    echo "    $SERVER already active"
  fi
done

if $SAMPLE; then
  echo "==> Loading sample accounts, contacts, opportunities and cases (all fictional)"
  node scripts/generate-sample-data.mjs
  sf data import tree --target-org "$ORG" --plan data/sample-data-plan.json
fi

cat <<'NEXT'

Done. Next, register the agent your MCP client will sign in as (Salesforce no longer
allows hand-made MCP apps):

  1. Log out of other Salesforce orgs in your default browser; log in to this one.
  2. App Launcher > Headless Toolkit > register an agent:
       runs on a user's local machine, Salesforce OAuth,
       redirect URL http://localhost:8765/callback, permission set MCP Sales Assistant
  3. Copy the consumer key of the AiAgent_... External Client App it creates.

Then connect a client or run the e2e check: see docs/connect-clients.md
NEXT
