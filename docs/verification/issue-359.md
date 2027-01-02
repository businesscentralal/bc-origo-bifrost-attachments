# Storage attachment path refusals (#359)

`Storage.Attachment.CreateForRecord` now catches a connector read failure through the same
`TryReadStorageFile` / `RespondStorageFailure` boundary used by CreateLinked. A successful
existence check that says the file is absent yields `RecordNotFound`; an existing file or a
failed existence check yields the existing localized `BusinessCentralError` on `path`.
The original request spelling, including outer slashes, is retained. No new labels or objects.

| Requirement | Dispatcher regression proof |
| --- | --- |
| AC1: missing path, exact fields, 1033/1039 | `CreateForRecord359_MissingPath_NoWrites` compares with File.Get; `CreateForRecord359_ExternalMissingPath` repeats through External File Storage and the platform fake. |
| AC2: no attachment, link or capture details | `AssertCreateRefusalWithoutWrites` snapshots all three table counts; the missing-path request includes capture metadata. |
| AC3: existing stored file and refusal order | `CreateForRecord359_ExistingFileAndRefusalOrder` checks a successful link, already-linked refusal even after file removal, validation before reading, and orphan refusal. Existing codeunit 96206 covers inline and copied sources. |
| AC4: English errors chapter | `CreateForRecord359_HelpEntries_EnglishInBothLocales` calls Help.Implementation.Get through the dispatcher and compares both entries verbatim with CreateLinked at both locales. |
| AC5: changelog and no warnings | CHANGELOG #359; product and test AL builds with CodeCop, AppSourceCop and UICop. |
| Clarification 2: all connectors, other read failures | Shared code has no provider-specific branch. `CreateForRecord359_ExternalProviderFailures` uses invalid fixture bytes with a successful existence probe, then a failed probe, and compares both localized responses to File.Get. No live providers. |
| Clarification 3: zero-byte file unchanged | `CreateForRecord359_EmptyFile_Unchanged` compares the previous response with CreateLinked at both locales. |
| Clarification 4: Restore excluded | No change to Restore; only LoadContent's read changes. |

The six new tests extend codeunit 96253. No object IDs are allocated. Targeted runs also include
96206 (content sources) and 96212 (structured errors). Existing codeunit 96253 includes a test
using the restricted `Storage Iface ori` permission set.

MCP verification uses Alvíss's worker-owned W1 tenant w129-14, a synthetic customer, a Mock storage
connection and an absent path. A temporary verification-only test app seeds and removes that
connection, because the generic data API correctly refuses internal storage setup writes.
The temporary app is not part of the shipped product or test package.

Screenshots: n/a (no page or action changes). Licence-path checks: NOT_RUN per standing ruling.
Full-suite evidence is supplied by paired CI at the published PR head. The PR Current state
comment records exact SHA, counts and CI URLs.

The existing README missing-path guidance already describes the corrected behaviour. Searches
covered CreateForRecord, CreateLinked, provider failure, missing files and LoadContent across
app contracts, sibling implementations, README and tests. Help-only labels remain English and
locked; existing catalogue/refusal/nextStep translations are reused without changes.
