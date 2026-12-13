# Designing Salesforce tools for AI clients

Salesforce can expose almost any Apex action, Flow or API as an MCP tool. That doesn't make it a good tool. These are the rules this template follows and the reasons for them. Most come from watching a model call the tools and noting where it went wrong.

## 1. One tool, one job a person would ask for

`get_account_brief` returns the account, contacts, open deals, open cases and recent activity in **one** call. The alternative, five generic "query object X" tools, makes the model plan five calls, spend context on five payloads and sometimes stop after two.

Name tools after the task (`log_call`), not the object (`create_task`).

## 2. Return text the model can read, plus the Ids it needs next

Each tool returns:

| Field | Purpose |
| --- | --- |
| `ok` | Did it work? The model branches on this. |
| A text block (`brief`, `summary`, `accounts`) | Compact, readable, already formatted. No raw JSON records. |
| Ids inline (`Id 001…`) | Exactly what the next tool needs. |
| `message` | What happened and **what to do next**. |

Raw records waste the context window on `attributes`, `null` fields and API names.

## 3. Never throw. Explain the way out instead.

An unhandled exception reaches the client as a generic error, and the model usually gives up or retries the same call. Every tool catches errors and returns `ok = false` with a hint:

- Bad Id → *"That is not an account Id. Call search_accounts first and use the Id it returns."*
- No results → *"No accounts match "acm". Try a shorter or different part of the name."*
- Empty pipeline → *"You own no open deals. Call again with mineOnly=false…"*
- Hidden field → *"You do not have access to some of this data in Salesforce. Ask your admin…"*

This is also why tests assert on the messages: they are part of the contract.

## 4. Run as the signed-in user

Hosted MCP signs every request in as a real Salesforce user. The tools keep that boundary:

- `with sharing` on every class
- `WITH USER_MODE` on every query and `insert as user` on every write, which enforce object and field security

While building this template, the org hid the Task `Type` field from admins, and `log_call` returned *"fields being inaccessible on Sobject Task"* rather than writing past field security. That is the intended behaviour. The fix was to stop writing that field, not to switch to system mode.

## 5. Split read and write servers

Write tools live on a separate server (`SalesAssistantWrite`). A client that only needs to look things up is connected to the read server and **cannot** change data, whatever a prompt says. Write tool descriptions also tell the model to confirm with the user before calling them.

## 6. Bound every input and output

- Strings are trimmed and clipped (`subject` 255, `notes` 4000, `query` 80).
- Result counts are capped (`maxResults` ≤ 10; 5 contacts, 5 deals, 5 cases).
- Long text is truncated with a visible `… (truncated)` marker.
- LIKE wildcards in user text are escaped, so searching for `%%` matches nothing instead of everything.

## 7. Descriptions are prompts

`descriptionOverride` in the server definition is what the model reads when choosing a tool. Each description says:

- **when** to use it ("Call this first whenever the user names a company")
- **what it needs** ("Needs an account Id from search_accounts")
- **what not to do** ("Never guess an Id")
- **side effects** ("Creates a record: confirm the details with the user first")

The Apex `@InvocableVariable` descriptions become the parameter descriptions, so they carry examples and defaults too.

## 8. Code or no code

`create_lead` is a Flow, not Apex, to show that an admin can ship an MCP tool without code. The same rules apply: input and output variables with descriptions, a fault path that sets `ok = false` and a message, and a duplicate check so a retried call does not create two leads.
