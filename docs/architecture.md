# Architecture and limits

```mermaid
flowchart LR
    subgraph Clients
        CC[Claude Code]
        CA[claude.ai]
        E2E[e2e/run.mjs]
    end
    subgraph Salesforce
        ECA[Registered agent<br/>Headless Toolkit<br/>PKCE · mcp_api · JWT]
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

1. The client signs the user in through the registered agent's OAuth app (authorization code + PKCE) and receives a JWT access token with the `mcp_api` scope.
2. It calls the server URL with that token. Salesforce resolves the tool to its target (`/actions/custom/apex/<Class>` or `/actions/custom/flow/<Flow>`) and passes the `inputs` array through.
3. The action runs **as the user**. `with sharing`, `WITH USER_MODE` and `insert as user` apply their record and field access.
4. The tool returns `ok`, a text block and a `message`. Salesforce passes them to the client as the tool result.

## What is in the metadata

| Piece | Files |
| --- | --- |
| Tools | `classes/Mcp*.cls`, `flows/Mcp_Create_Lead.flow-meta.xml` |
| Servers | `mcpServerDefinitions/*.mcpServerDefinition-meta.xml`: tool name, title, description and target |
| Access | `permissionsets/MCP_Sales_Assistant.permissionset-meta.xml` |

Server activation is not part of the definition. It is a Tooling API `McpServerAccess` record with `Active = true`, which `scripts/setup.sh` creates.

## Known limits (December 2026)

- **MCP OAuth apps can't be built by hand.** Since GA, an External Client App with the MCP scope can be created only by registering an agent in the Headless Toolkit app. A hand-made or deployed app never offers `mcp_api`, and tokens with other scopes (including the beta set `api sfap_api refresh_token`) are refused with `403 OAuth invalid scope`. That is why this repo ships no External Client App metadata. Registration needs the **Manage Headless Toolkit** permission set; `setup.sh` assigns it.
- **Registered agents only from 8 December 2027.** Salesforce will then block MCP connections from any app that isn't a registered agent.
- **Tool arguments use the action REST shape.** Apex and Flow tools take `{"inputs": [{...}]}` and return action results with `outputValues`. See [connect-clients.md](connect-clients.md#how-tool-arguments-look).
- **Named Query tools reject standard objects in this org.** A named-query tool over `Account` or `Lead` fails validation with *"sObject type … is not supported"*. This template uses Apex for search for that reason.
- **Sample data is fictional.** `scripts/setup.sh` regenerates it so close dates are relative to the day you run it; all domains are `example.com`.
