# Bifrost Attachments: big picture for story writers

> Draft 05.12.2026. Read with the portfolio page kept in the private support repository. Lines marked
> `UNVERIFIED (from architect memory, <date>)` were not found in this repo's `.claude/CLAUDE.md`, `AGENTS.md` or
> `README.md` on 05.12.2026.

## Purpose
Connects Business Central file accounts (Azure Blob, Azure File Share, SharePoint) to Bifröst for file operations,
chunked uploads, attachment offloading and data exchange (README, public docs data).

## In scope
- Storage message types, file account setup, take-over from the legacy storage app (CLAUDE.md "Install and Take-over").

## Out of scope
- Message types that delete data (e.g. `DataExchange.Type.Delete`, attachments#199/#203 cancelled).
  UNVERIFIED (from architect memory, 05.11.2026).

## Neighbours and ownership
- Depends on Foundation 28.0.19 (app.json); secrets in Foundation's store; setup surface per Foundation platform rules.

## Standing design rules
| Rule | Date | Source |
|---|---|---|
| No delete message types for data | 05.11.2026 | UNVERIFIED (memory) |
| Help chapters English-only; catalogue texts, refusals, next steps translated (attachments#126 AC02 dropped) | 16.10.2026 | UNVERIFIED (memory) |
| Three-part names; new types need Gunnar's decision; `irreversible` only for posting | 16.10 / 06.11 / 21.11.2026 | UNVERIFIED in this repo |
| Single object range 10035135–10035234 | 20.10.2026 | app.json (verified) |
| `application` 28.0.0.0 | 26.11.2026 | app.json (verified) |

## Current direction and sequencing
- Released on AppSource (28.3.4 public).

## A story here must always state
1. Storage provider(s) affected, affected message types with effect, and whether any is new (Gunnar decision link).
2. Secret codes and file-account settings touched.
3. Large-file behaviour (chunking, limits) and the error returned when the provider refuses.
4. Permission sets touched; take-over/upgrade impact.
