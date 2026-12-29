# Help.Apps.Get permissions (#336)

| Role as assigned | App subject | Language IDs | Assertion |
|---|---|---|---|
| BIFROST Read ori | Bifrost Attachments, Bifrost Foundation | 1033, 1039 | Success; setup read permission is false |
| BIFROST Full ori | Bifrost Attachments, Bifrost Foundation | 1033, 1039 | Success; setup read permission is true through the existing extension |
| BIFROST Read ori | overview | 1033, 1039 | Attachments uses app status, not ready, translated administrator guidance |

Codeunit 96254 calls Dispatcher after warming the Foundation session with
Help.Storage.Get. It never warms Help.Apps.Get before reducing rights. Permission
set 96254 grants execution of three test libraries only; it grants no Attachments
object, data access or wildcard. Product permission sets are unchanged.

Each test replaces Storage Setup with its own enabled Mock connection before
lowering permissions. Function isolation rolls back Dispatcher fixtures; explicit
cleanup deletes the setup. No external provider is called.

Unreadable detail retains the existing local-only and Data Exchange notes in the
requested language. It supplies neither a page link nor a next message type nor
CONNECTION/ACCOUNT/ENABLED steps. Overview omits detail notes and steps. The seeded
ready connection cannot leak through the permission check. Existing codeunit
96286 covers readable empty, missing-account, disabled, configured, mixed-row and
Mock setup states plus another/invalid subject, unchanged in both languages.

No new message type, input parameter, product object, page or action is added.
Screenshots: n/a (permission handling in Help.Apps.Get only; no UI change).
Public help's existing local-setup/provider statement remains accurate. No docs
impact outside this regression and permission note.
