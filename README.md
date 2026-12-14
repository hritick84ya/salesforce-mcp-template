<div align="center">

<img src="docs/assets/hero.svg" alt="salesforce-mcp-template: Salesforce hosted MCP servers with custom Apex and Flow tools" width="100%"/>

[![CI](https://github.com/hritick84ya/salesforce-mcp-template/actions/workflows/ci.yml/badge.svg)](https://github.com/hritick84ya/salesforce-mcp-template/actions/workflows/ci.yml)
![Salesforce API](https://img.shields.io/badge/Salesforce%20API-66.0-00A1E0?logo=salesforce&logoColor=white)
![MCP](https://img.shields.io/badge/MCP-Streamable%20HTTP-6E56CF)
![Apex tests](https://img.shields.io/badge/Apex%20tests-11%20passing-2E844A)
![Coverage](https://img.shields.io/badge/coverage-84--95%25-2E844A)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

**Your own Salesforce MCP servers, with tools designed for AI, running as the signed-in user, deployable in one command.**

[Quick start](#-quick-start) · [The tools](#-the-tools) · [Design rules](#-design-rules) · [Architecture](docs/architecture.md) · [Connect a client](docs/connect-clients.md)

</div>

---

> [!IMPORTANT]
> **Project status.** The tools, both MCP server definitions, the OAuth app, permissions and tests deploy and pass in a Developer Edition org, and every tool has been run there through the same action endpoints the servers call. The **live client connection has not been verified yet**. Hosted MCP sign-in needs the `mcp_api` OAuth scope, which Salesforce offers only when the org has the **`MCPService`** permission. The org used to build this doesn't have it yet, and the server rejects tokens without that scope (`403 OAuth invalid scope`). See [Known limits](docs/architecture.md#known-limits-december-2026). A recorded Claude session will be added once the scope is available.

## ✨ Why this template

Salesforce now hosts MCP servers for you. The standard ones expose generic object and API access. That works, but it makes an AI client plan many small calls, read raw records, and guess at Ids. This template shows how to build **custom** hosted MCP servers whose tools match the jobs people actually ask for:

- 🎯 **Task-shaped tools.** "Brief me on Lumen before my call" is **one** tool call, not five queries.
- 🔒 **Runs as the user.** `with sharing`, `WITH USER_MODE` and `insert as user` everywhere. An AI client sees exactly what the person could see in Salesforce, and nothing more.
- ✋ **Read and write are separate servers.** Connect a client to the read server and it *cannot* change data, whatever a prompt says.
- 🧭 **Errors that guide.** Tools never throw. A bad Id gets *"Call search_accounts first and use the Id it returns"*, not a stack trace.
- 🛠️ **Code and no-code.** Four tools in Apex and one in Flow, so admins can see how to ship a tool without code.
- 📦 **Everything is metadata.** Servers, tools, the OAuth client app and permissions deploy with `sf project deploy`. One Setup click is needed for the MCP scope (Salesforce blocks it in metadata, [see why](docs/architecture.md#known-limits-december-2026)).

## 🧰 The tools

| Server | Tool | Built with | What it does |
| --- | --- | --- | --- |
| **Read** | `search_accounts` | Apex | Find accounts by name; returns one line each with the Id for the next call |
| | `get_account_brief` | Apex | Account, contacts, open deals, open cases and recent activity in one call |
| | `get_pipeline_summary` | Apex | Open pipeline by stage with totals; deals closing soon, overdue flagged |
| **Write** | `log_call` | Apex | Log a completed call as a Task on an account, contact, opportunity or lead |
| | `create_lead` | Flow | Create a lead, or return the existing one when the email already exists |

## 🎬 What the AI client gets back

Real output of `get_account_brief` against the sample data, taken from the tool's action endpoint in the org (the same call the MCP server makes):

```text
# Lumen Retail Group
Retail · Customer - Channel · Bengaluru, India
Owner: Hritick Chourasia | Revenue: $86,000,000 | Employees: 2100 | Web: https://lumenretail.example.com

## Contacts
- Priya Nair | VP Digital | priya.nair@lumenretail.example.com | Id 003fj000020FEg0AAG
- Arjun Mehta | Procurement Lead | arjun.mehta@lumenretail.example.com | Id 003fj000020FEg1AAG

## Open opportunities
- Lumen – store analytics add-on | Prospecting | $60,000 | closes 10 Dec 2026 | Id 006fj00000S6OcHAAV
- Lumen – loyalty platform | Proposal/Price Quote | $310,000 | closes 22 Jan 2027 | Id 006fj00000S6OcGAAV

## Open cases
- #00001027 SSO login fails for store managers | Medium | New

## Recent activity
- none
```

The same data through a generic object API is three to five calls and several kilobytes of JSON per record.

## 🚀 Quick start

**You need:** a Salesforce org with hosted MCP servers available (Developer Edition works), the [Salesforce CLI](https://developer.salesforce.com/tools/salesforcecli) and Node 20+.

```bash
git clone https://github.com/hritick84ya/salesforce-mcp-template.git
cd salesforce-mcp-template
sf org login web --alias mcp-org
scripts/setup.sh mcp-org          # deploy, run tests, activate servers, load sample data
```

Then do the one manual step the script prints. If **Access Salesforce hosted MCP servers (mcp_api)** is not in the scope list, the org lacks the `MCPService` permission: ask Salesforce Support to enable it (see [Known limits](docs/architecture.md#known-limits-december-2026)):

> **Setup → External Client App Manager → Sales Assistant MCP → Edit → OAuth Settings** → add **Access Salesforce hosted MCP servers (mcp_api)** → Save. Copy the **Consumer Key**.

Connect Claude Code:

```bash
claude mcp add --transport http salesforce-read \
  https://api.salesforce.com/platform/mcp/v1/custom/SalesAssistantRead \
  --client-id <consumer key> --callback-port 8765
```

Run `/mcp` → **Authenticate**, then ask: *"Brief me on Lumen Retail before my call, and what in my pipeline closes this month?"*

claude.ai, other clients and the end-to-end check are in [docs/connect-clients.md](docs/connect-clients.md).

## 📐 Design rules

The full reasoning is in [docs/tool-design-guide.md](docs/tool-design-guide.md). In short:

1. **One tool per job a person would ask for**, named after the task, not the object.
2. **Return readable text plus the Ids needed next.** No raw records.
3. **Never throw.** Return `ok = false` and a message that says what to do next.
4. **Run as the signed-in user.** Sharing and field security always apply.
5. **Split read and write servers.** Write tools also tell the model to confirm first.
6. **Bound everything.** Clip inputs, cap result counts, escape LIKE wildcards.
7. **Treat descriptions as prompts.** Say when to use the tool, what it needs and what it changes.

## 🏗️ How it fits together

```mermaid
flowchart LR
    C[AI client] -- OAuth + PKCE --> ECA[External Client App]
    C -- MCP over HTTP --> R[Read server] & W[Write server]
    R --> S[search_accounts] & B[get_account_brief] & P[get_pipeline_summary]
    W --> L[log_call] & F[create_lead · Flow]
    S & B & P & L & F -- as the signed-in user --> D[(Salesforce data)]
```

More in [docs/architecture.md](docs/architecture.md), including the known platform limits.

## 🧩 Add your own tool

1. Write an invocable Apex class (copy `McpSearchAccounts`) or an autolaunched Flow with input and output variables.
2. Add a `<tools>` block to a server in `force-app/main/default/mcpServerDefinitions/`:
   ```xml
   <tools>
       <apiDefinition>
           <apiIdentifier>/actions/custom/apex/MyNewTool</apiIdentifier>
           <apiSource>CLASSIC</apiSource>
           <operation>MyNewTool</operation>
       </apiDefinition>
       <descriptionOverride>When to use it, what it needs, what it changes.</descriptionOverride>
       <toolName>my_new_tool</toolName>
       <toolTitle>My new tool</toolTitle>
   </tools>
   ```
   For a Flow, use `/actions/custom/flow/<FlowApiName>` and the flow name as `operation`.
3. Grant the class or flow in `MCP_Sales_Assistant.permissionset-meta.xml`, deploy, and reconnect your client to see the new tool.

## 📁 Project layout

```
force-app/main/default/
├── classes/                  McpToolSupport + one class per tool + McpToolsTests
├── flows/                    Mcp_Create_Lead (no-code tool)
├── mcpServerDefinitions/     SalesAssistantRead, SalesAssistantWrite
├── externalClientApps/ …     OAuth client: PKCE, JWT tokens, callbacks
└── permissionsets/           MCP_Sales_Assistant
e2e/run.mjs                   Signs in with PKCE and calls every tool over MCP
scripts/setup.sh              One-command setup
scripts/generate-sample-data.mjs
docs/                         Design guide, client setup, architecture and limits
```

## 📄 License

[MIT](LICENSE). Sample data is fictional and uses `example.com` domains.
