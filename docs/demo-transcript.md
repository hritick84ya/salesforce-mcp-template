# Demo: Claude Code + the Sales Assistant read server

A real, unedited session on 14 December 2026. Claude Code was connected to the hosted `SalesAssistantRead` server through a Headless Toolkit registered agent, against the fictional sample data. Claude could use only the three read tools.

**Prompt**

> Brief me on Lumen Retail before my call, and what in my pipeline closes this month?

**Tool calls** (5 turns, 17 seconds end to end)

1. `search_accounts` `{"inputs": [{"query": "Lumen Retail"}]}`
2. `get_pipeline_summary` `{"inputs": [{"closingWithinDays": 17, "mineOnly": true}]}`
3. `get_account_brief` `{"inputs": [{"accountId": "001fj00002Q8B4lAAF"}]}`

The first two ran in parallel. `get_account_brief` used the Id returned by `search_accounts`.

**Claude's answer**

## Lumen Retail Group: call brief

**Account:** Retail channel customer in Bengaluru. About $86M revenue and 2,100 employees. You own the account.

**Contacts**
- **Priya Nair**, VP Digital. She's your champion on the loyalty deal.
- **Arjun Mehta**, Procurement Lead. He'll likely be involved once pricing firms up.

**Open deals: $370K**
- **Loyalty platform**: $310K, Proposal/Price Quote, closes 22 Jan 2027. At the scoping call on 13 Dec, Priya asked for a **phased rollout starting with 40 stores**. You agreed to **send a revised quote by Friday (18 Dec)**. Have that ready or confirm the timing on this call.
- **Store analytics add-on**: $60K, still at Prospecting, but its close date (10 Dec) has passed. Either move the date or decide whether it belongs inside the phased loyalty proposal.

**Open issue:** Case #00001027, "SSO login fails for store managers" (Medium, still New). Store managers are the people a 40-store pilot depends on, so get a status update before Priya brings it up.

## Closing this month (rest of December)

| Close date | Deal | Stage | Amount |
|---|---|---|---|
| 10 Dec ⚠️ overdue | Lumen: store analytics add-on | Prospecting | $60,000 |
| 20 Dec | Orbit: starter licence | Value Proposition | $18,000 |
| 25 Dec | Northwind: fleet tracking rollout | Negotiation/Review | $120,000 |

That's $198K of your $703K open pipeline. **Northwind is the only realistic December close.** Orbit is still at Value Proposition with 6 days left, and the Lumen add-on is overdue at Prospecting, so both probably need new close dates.

I can log this call against Lumen afterwards if you give me the notes.
