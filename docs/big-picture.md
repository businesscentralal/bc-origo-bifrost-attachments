# Bifrost Attachments: big picture for story writers

> Draft 05.12.2026. Read with the portfolio page kept in the private support repository. Any source marked `UNVERIFIED`
> is an architect-memory claim awaiting confirmation; it was not found in this repo's `.claude/CLAUDE.md`,
> `AGENTS.md` or `README.md` on 05.12.2026.

## Purpose
Connects Business Central file accounts (Azure Blob, Azure File Share, SharePoint) to Bifröst for file operations,
chunked uploads, attachment offloading and data exchange (README, public docs data).

## In scope
- Storage message types, file account setup, take-over from the legacy storage app (CLAUDE.md "Install and Take-over").
- Existing `Storage.File.Delete`, `Storage.Directory.Delete` and `DataExchange.Entry.Delete` message types
  remain in scope (registered in `StorageMsgType.EnumExt.al` and `DataExchPipelineMsgType.EnumExt.al`).

## Out of scope
- New message types that delete data. The proposed `DataExchange.Type.Delete` was cancelled
  ([Gunnar's decision in #199](https://github.com/businesscentralal/bc-origo-bifrost-attachments/issues/199#issuecomment-6667266943);
  [#203](https://github.com/businesscentralal/bc-origo-bifrost-attachments/pull/203), closed unmerged).
  This does not exclude maintenance of the existing delete types listed above.

## Neighbours and ownership
- Depends on Foundation 28.0.19 (`app/app.json`); setup surface per Foundation platform rules.
- BC connector apps (Azure Blob Storage, Azure File Share or SharePoint) own provider credentials and limits.
  Attachments stores only a registered File Account ID in `Storage Setup ori` and accesses storage through
  the registered connector interface; it must not inspect connector-owned account tables or depend on
  specific connector apps (`AGENTS.md`, "Key Design Rules"; `.claude/CLAUDE.md`, "Dependencies").

## Standing design rules
| Rule | Date | Source |
|---|---|---|
| No new delete message types; existing delete types remain supported | 05.11.2026 | [Gunnar's decision in #199](https://github.com/businesscentralal/bc-origo-bifrost-attachments/issues/199#issuecomment-6667266943); shipped registrations in `StorageMsgType.EnumExt.al` / `DataExchPipelineMsgType.EnumExt.al` |
| Public help chapters stay English; #126 AC02 is superseded by D7 | 19.10.2026 | [Gunnar's recorded D7 clarification in #126](https://github.com/businesscentralal/bc-origo-bifrost-attachments/issues/126#issuecomment-6267109420) |
| Catalogue texts, refusals and next steps are translated | 16.10.2026 | UNVERIFIED (from architect memory, 16.10.2026) |
| Three-part names; new types need Gunnar's decision; `irreversible` only for posting | 16.10 / 06.11 / 21.11.2026 | UNVERIFIED (from architect memory, 16.10 / 06.11 / 21.11.2026) |
| Single object range 10035135–10035234 | 20.10.2026 | app.json (verified) |
| `application` 28.0.0.0 | 26.11.2026 | app.json (verified) |

## Current direction and sequencing
- Released on AppSource (28.3.4 public).

## A story here must always state
1. Storage provider(s) affected, affected message types with effect, and whether any is new (Gunnar decision link).
2. Registered File Account IDs and Attachments setup settings touched; which connector owns provider
   credentials and limits. Keep credentials in the connector app and use the registered connector interface;
   do not inspect connector-owned account tables or add dependencies on specific connector apps.
3. Large-file behaviour (chunking, limits) and the error returned when the provider refuses.
4. Permission sets touched; take-over/upgrade impact.
