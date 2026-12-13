# Connect an MCP client

Salesforce hosted MCP servers sign users in with OAuth 2.0 and PKCE through an **External Client App**. Classic Connected Apps are not supported, and clients cannot register themselves, so every client uses the consumer key of the app this template deploys (`Sales Assistant MCP`).

## Before you start

1. Run `scripts/setup.sh <org-alias>`.
2. In **Setup → External Client App Manager → Sales Assistant MCP → Edit → OAuth Settings**, add **Access Salesforce hosted MCP servers (mcp_api)** and save. Salesforce rejects this scope when it is deployed as metadata, so this one step is manual.
   > Redeploying `extlClntAppOauthSettings` later puts the scopes back to what the file says. Add `MCP` to `commaSeparatedOauthScopes` only after the app already has it, or deploy without that folder.
3. Copy the **Consumer Key** from the same page. It is not a secret: the app is a public client and every login is protected by PKCE.
4. Find the server URLs in **Setup → MCP Servers → Sales Assistant (read)**. They look like:
   ```
   https://api.salesforce.com/platform/mcp/v1/custom/SalesAssistantRead
   https://api.salesforce.com/platform/mcp/v1/custom/SalesAssistantWrite
   ```
   Sandboxes and scratch orgs use `.../mcp/v1/sandbox/custom/...`.

## Claude Code

```bash
claude mcp add --transport http salesforce-read \
  https://api.salesforce.com/platform/mcp/v1/custom/SalesAssistantRead \
  --client-id <consumer key> --callback-port 8765
```

Run `/mcp` in Claude Code and choose **Authenticate**. Add the write server the same way, under a different name, only when you want Claude Code to create records.

## Claude (claude.ai)

**Settings → Connectors → Add custom connector**, paste the server URL, open **Advanced settings** and put the consumer key in **OAuth Client ID**. Leave the secret empty. The callback `https://claude.ai/api/mcp/auth_callback` is already on the app.

## Any other client

The app allows these callbacks:

| Client | Callback |
| --- | --- |
| claude.ai | `https://claude.ai/api/mcp/auth_callback` |
| Claude Code and the e2e script | `http://localhost:8765/callback` |

To add a client, put its callback on a new line in `extlClntAppGlobalOauthSets/Sales_Assistant_MCP_glbloauth.ecaGlblOauth-meta.xml` and deploy that folder.

## Check it end to end

```bash
cd e2e && npm install
SF_LOGIN_URL=https://<your-domain>.my.salesforce.com SF_CLIENT_ID=<consumer key> npm test
```

The script opens the Salesforce sign-in page, then connects to both servers, lists their tools and calls every read tool. Add `-- --write` to also log a call.

## Who can use the tools

A user needs:

- the **MCP Sales Assistant** permission set, which grants the tool classes, the flow and API access
- normal access to the data. The tools run as that user, so sharing and field security apply.

The app's policy is **All users may self-authorize**. Change it to **Admin approved users are pre-authorized** in the app's policies to limit sign-in to selected profiles or permission sets.
