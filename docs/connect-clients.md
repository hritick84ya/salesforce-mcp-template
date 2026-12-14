# Connect an MCP client

Salesforce hosted MCP servers sign users in with OAuth 2.0. Since GA you **cannot create an External Client App with the MCP scope by hand**: an MCP-scoped app made in Setup or deployed as metadata is refused (`mcp_api` is missing from the scope list, and a deploy fails with *"You can't add the MCP OAuth scope to this external client app"*). Instead you **register an agent in the Headless Toolkit app**, and Salesforce creates the OAuth app for you.

From **8 December 2027**, Salesforce accepts only registered agents on hosted MCP servers, so registration is the long-term path too.

## 1. Prepare the org

1. Run `scripts/setup.sh <org-alias>`. It deploys the tools and servers, activates both servers, assigns you **MCP Sales Assistant** and **Manage Headless Toolkit**, and loads sample data.
2. In your default browser, **log out of every other Salesforce org** and log in to this one. Hosted MCP signs in through `login.salesforce.com`, which uses whichever org session the browser already has.

## 2. Register the agent

App Launcher → **Headless Toolkit** → register a new agent.

| Step | Field | Value |
| --- | --- | --- |
| 1 | Agent Name | `Claude Code – Sales Assistant` |
| 1 | Managed By | you |
| 1 | Where does the agent run? | **On a user's local machine** (Claude Code is a public client: PKCE, no secret) |
| 2 | How do users authenticate? | **With Salesforce (OAuth)** |
| 2 | Redirect URL | `http://localhost:8765/callback` |
| 3 | Permission Set | **MCP Sales Assistant**, so only users with the tools can authorize the agent |
| 4 | Scope | **Don't assign a scope**: the tools already run with the user's own permissions |

For **claude.ai**, register a second agent that runs **on a provider's server** with redirect URL `https://claude.ai/api/mcp/auth_callback`.

The registration creates an External Client App named `AiAgent_<agent name>` with the MCP scope, PKCE and JWT tokens. Its **Consumer Key** is the client ID your MCP client needs: Setup → External Client App Manager → `AiAgent_Claude_Code_Sales_Assistant` → OAuth Settings. It is not a secret.

## 3. Connect a client

Server URLs (sandboxes and scratch orgs add `/sandbox` after `/v1`):

```
https://api.salesforce.com/platform/mcp/v1/custom/SalesAssistantRead
https://api.salesforce.com/platform/mcp/v1/custom/SalesAssistantWrite
```

### Claude Code

```bash
claude mcp add --transport http salesforce-read \
  https://api.salesforce.com/platform/mcp/v1/custom/SalesAssistantRead \
  --client-id <consumer key> --callback-port 8765
```

Run `/mcp` and choose **Authenticate**. Add the write server the same way, under another name, only when you want Claude Code to create records.

### claude.ai

**Settings → Connectors → Add custom connector**, paste the server URL, open **Advanced settings** and enter the consumer key of the claude.ai agent as **OAuth Client ID**.

## 4. Check it end to end

```bash
cd e2e && npm install
SF_LOGIN_URL=https://<your-domain>.my.salesforce.com SF_CLIENT_ID=<consumer key> npm test
```

The script signs you in (PKCE, on `localhost:8765`), connects to both servers, lists their tools and calls every read tool. Add `-- --write` to also log a call. Expected output:

```
PASS  read server lists 3 tools
PASS  search_accounts finds an account Id
PASS  get_account_brief returns contacts and opportunities
PASS  get_pipeline_summary returns totals
PASS  bad input returns guidance, not an exception
PASS  write server lists 2 tools
PASS  log_call creates a task
All checks passed.
```

## How tool arguments look

Salesforce exposes Apex and Flow tools with the shape of its invocable action REST API. Arguments are wrapped in an `inputs` array, and the result is an action result whose `outputValues` holds the tool's output variables:

```json
{ "inputs": [ { "query": "lumen" } ] }
```

```json
[ { "actionName": "McpSearchAccounts", "isSuccess": true,
    "outputValues": { "ok": true, "count": 1, "accounts": "- Lumen Retail Group | … | Id 001…",
                      "message": "Found 1 account(s). Use an Id with get_account_brief for details." } } ]
```

AI clients read the tool's input schema and send this shape themselves. Scripts calling the server directly must wrap arguments the same way, as `e2e/run.mjs` does. Calls sent without `inputs` fail with *"The HTTP entity body is required"*.
