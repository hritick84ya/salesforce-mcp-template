# Architecture and limits

```mermaid
flowchart LR
    subgraph Clients
        CC[Claude Code]
        CA[claude.ai]
        E2E[e2e/run.mjs]
    end
    subgraph Salesforce
        ECA[External Client App<br/>Sales Assistant MCP<br/>PKCE · mcp_api · JWT]
        subgraph Hosted MCP
            R[SalesAssistantRead]
            W[SalesAssistantWrite]
        end
        subgraph Tools
            S[McpSearchAccounts]
            B[McpAccountBrief]
            P[McpPipelineSummary]
            L[McpLogCall]
            F[Mcp_Create_Lead flow]
        end
        D[(Accounts · Contacts<br/>Opportunities · Cases<br/>Tasks · Leads)]
    end
    CC & CA & E2E -- OAuth + PKCE --> ECA
    CC & CA & E2E -- Streamable HTTP + Bearer --> R & W
    R --> S & B & P
    W --> L & F
    S & B & P & L & F -- as the signed-in user --> D
```

## How a call flows

1. The client signs the user in through the External Client App (authorization code + PKCE) and receives a JWT access token with the `mcp_api` scope.
2. It calls the server URL with that token. Salesforce resolves the tool to its target: `/actions/custom/apex/<Class>` or `/actions/custom/flow/<Flow>`.
3. The action runs **as the user**. `with sharing`, `WITH USER_MODE` and `insert as user` apply their record and field access.
4. The tool returns `ok`, a text block and a `message`. Salesforce passes them to the client as the tool result.

## What is in the metadata

| Piece | Files |
| --- | --- |
| Tools | `classes/Mcp*.cls`, `flows/Mcp_Create_Lead.flow-meta.xml` |
| Servers | `mcpServerDefinitions/*.mcpServerDefinition-meta.xml`: tool name, title, description and target |
| OAuth client | `externalClientApps`, `extlClntAppOauthSettings`, `extlClntAppGlobalOauthSets`, `extlClntAppOauthPolicies` |
| Access | `permissionsets/MCP_Sales_Assistant.permissionset-meta.xml` |

Server activation is not part of the definition. It is a Tooling API `McpServerAccess` record with `Active = true`, which `scripts/setup.sh` creates.

## Known limits (December 2026)

- **The org needs the `MCPService` permission.** Without it, `mcp_api` is missing from every External Client App's scope list, even though Setup → MCP Servers is visible and servers can be activated. Tokens with other scopes (including the beta set `api sfap_api refresh_token`) are refused with `403 OAuth invalid scope`. Salesforce says eligible orgs get it automatically, and orgs that opted out of auto-enabled features must ask Support to enable `MCPService` ([forcedotcom/mcp-hosted wiki](https://github.com/forcedotcom/mcp-hosted/wiki/Confirming-Availability)).

- **The MCP scope cannot be deployed.** Deploying `MCP` in `commaSeparatedOauthScopes` fails with *"You can't add the MCP OAuth scope to this external client app"*, even with PKCE and JWT tokens enabled. Add it in Setup once (see [connect-clients.md](connect-clients.md)).
- **Named Query tools reject standard objects in this org.** A named-query tool over `Account` or `Lead` fails validation with *"sObject type … is not supported"*. This template uses Apex for search for that reason.
- **No dynamic client registration.** Every client needs the consumer key and an allowed callback URL.
- **Registered agents only from 8 December 2027.** Salesforce has announced that hosted MCP servers will then accept only registered agents. Expect a registration step for each client after that date.
- **Sample data is fictional.** `scripts/setup.sh` regenerates it so close dates are relative to the day you run it; all domains are `example.com`.
