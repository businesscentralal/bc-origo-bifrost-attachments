# Permission refusals — issue #314

Dvalinn / worker-1. Binding ruling: [8118047250](https://github.com/businesscentralal/bc-origo-bifrost-attachments/issues/314#issuecomment-8118047250).

The worker-1 tenant binding overrides the story's worker-27 tenant numbers: local proof uses **is29-10**, BC 29 IS, Foundation **28.0.26.0**, Attachments and tests **28.3.5.0**, own compiled packages. No live connector call. The exact source SHA and paired full-suite CI URL are recorded in the PR's Current state comment and delivery evidence.

## Acceptance criteria

| AC | Proof |
|---|---|
| AC1: guarded types refuse the isolated missing table right | Codeunit 96251, the named dispatcher tests below; eight separate omissions for the three Data Exchange lists, and a separate Restore link-write test. |
| AC2: no returned data | `AssertRefusal` rejects a data payload and the seeded storage code, definition code, path, plain/base64 content and entry payload. |
| AC3: no effect | `CaptureState` compares all owned setup, attachment, link, session, chunk, incoming-document and entry rows, mock files/folders/bytes; explicit native-content, chunk-byte and Data Exchange graph/blob assertions. Each denial is followed by the same request with the missing right granted. |
| AC4: open uploads stay open | Five `Scenario_AC04_Upload*_OpenByDesign` tests; own flow succeeds without Attach or setup read, unknown Append/Status/Abort/CommitToStaging id returns RecordNotFound without data or effect. |
| AC5: disabled definition deletion | Existing codeunit 96281 `DataExch Def Del211 Tests ori`, both languages; errors chapter keeps its single refusal. |
| AC6: localized read/write refusals | `Scenario_AC06_ReadAndWrite_English` and `..._Icelandic` check exact shared read/write error and nextStep texts through queued public dispatch in 1033 and 1039. |

## Per-type coverage

All named tests are in codeunit 96251 and call Foundation's public dispatcher through `Storage Test Confirmation ori`. The exact role setup is the existing 96218 pattern (`SetExactPermissionSet`, API baseline, case-specific roles). `HasChangedPermissions` and the Customer-write canary must both prove lowering is effective. Shipped roles and `IsEnabled` do not change.

| Type | Missing right / design | Named test |
|---|---|---|
| Storage.Account.List | Storage Setup read | `Scenario_AC01_AccountList_MissingSetupRead` |
| Storage.Attachment.CreateFromStaging | Storage Setup read | `Scenario_AC01_AttachmentCreateFromStaging_MissingSetupRead` |
| Storage.Attachment.CreateLinked | Storage Setup read | `Scenario_AC01_AttachmentCreateLinked_MissingSetupRead` |
| Storage.Attachment.Restore | Storage Setup read | `Scenario_AC01_AttachmentRestore_MissingSetupRead` |
| Storage.Directory.Create | Storage Setup read | `Scenario_AC01_DirectoryCreate_MissingSetupRead` |
| Storage.Directory.Delete | Storage Setup read | `Scenario_AC01_DirectoryDelete_MissingSetupRead` |
| Storage.Directory.Exists | Storage Setup read | `Scenario_AC01_DirectoryExists_MissingSetupRead` |
| Storage.Directory.List | Storage Setup read | `Scenario_AC01_DirectoryList_MissingSetupRead` |
| Storage.File.Copy | Storage Setup read | `Scenario_AC01_FileCopy_MissingSetupRead` |
| Storage.File.CopyToStaging | Storage Setup read | `Scenario_AC01_FileCopyToStaging_MissingSetupRead` |
| Storage.File.Create | Storage Setup read | `Scenario_AC01_FileCreate_MissingSetupRead` |
| Storage.File.CreateFromStaging | Storage Setup read | `Scenario_AC01_FileCreateFromStaging_MissingSetupRead` |
| Storage.File.Delete | Storage Setup read | `Scenario_AC01_FileDelete_MissingSetupRead` |
| Storage.File.Exists | Storage Setup read | `Scenario_AC01_FileExists_MissingSetupRead` |
| Storage.File.Get | Storage Setup read | `Scenario_AC01_FileGet_MissingSetupRead` |
| Storage.File.List | Storage Setup read | `Scenario_AC01_FileList_MissingSetupRead` |
| Storage.File.Move | Storage Setup read | `Scenario_AC01_FileMove_MissingSetupRead` |
| Storage.Upload.Begin | Storage Setup read (with storageCode) | `Scenario_AC01_UploadBegin_MissingSetupRead` |
| Storage.Upload.Commit | Storage Setup read | `Scenario_AC01_UploadCommit_MissingSetupRead` |
| DataExchange.Definition.List | Def, Line, Map, Type table read, one at a time | `Scenario_AC01_DefinitionList_MissingDef/Line/Map/TypeRead` (one method per omission) |
| DataExchange.Type.List | Type, Def table read, one at a time | `Scenario_AC01_TypeList_MissingType/DefRead` (one method per omission) |
| DataExchange.Entry.List | Entry, Field table read, one at a time | `Scenario_AC01_EntryList_MissingEntry/FieldRead` (one method per omission) |
| Storage.Attachment.Restore | Link read retained, link write absent; native target rights retained | `Scenario_AC01_Restore_MissingLinkWrite` |
| Storage.Upload.Begin | Open by design without storageCode | `Scenario_AC04_UploadBegin_OpenByDesign` |
| Storage.Upload.Append | Open by design | `Scenario_AC04_UploadAppend_OpenByDesign` |
| Storage.Upload.Status | Open by design | `Scenario_AC04_UploadStatus_OpenByDesign` |
| Storage.Upload.Abort | Open by design | `Scenario_AC04_UploadAbort_OpenByDesign` |
| Storage.Upload.CommitToStaging | Open by design | `Scenario_AC04_UploadCommitToStaging_OpenByDesign` |
| DataExchange.Definition.Delete | Disabled; PreconditionFailed for every caller | Existing `DataExch Def Del211 Tests ori` (96281) |

Session of another user: NOT_RUN (SystemCreatedBy cannot be set in a test). `Storage Upload Mgt ori.FindOwnSession` filters both Upload Id and SystemCreatedBy = UserSecurityId before reading. The documented IsEnabled discrepancy remains: the open upload handlers can execute for an own session although most of their discovery checks still require setup read. No other-user session was fabricated.

## Executed checks

Product and tests compiled with CodeCop, UICop and AppSourceCop: **0 errors, 0 warnings**, no new suppression. Icelandic XLF regenerated: 818 targets from source comments, zero missing; locked help remains English.

Targeted codeunits 96251, 96215, 96216, 96265, 96281, 96297: **78 passed / 0 failed / 0 skipped in 1033** and **78 / 0 / 0 in 1039**. This includes the new 35 tests and the four requested contract/help suites plus disabled-definition-delete regressions. Paired CI at the pushed head supplies the full suite; its state is recorded separately and is never inferred from these targeted counts.

Screenshots: n/a (no page, action or visible UI change). Licence-path checks: NOT_RUN per standing ruling. Extra W1 tenant run: NOT_RUN (IS proof and exact-head W1 CI are the required pair; only worker-1's tenant numbers were used).

## Scratch mutation proof

A separate local source copy made `RespondIfTablePermissionDenied` always return false. It was compiled and published only on is29-10; only codeunit 96251 was run, once. **5 passed / 30 failed / 0 skipped**. The five open upload tests stayed green. Every guard-dependent test turned red. The guarded source was kept in the repository throughout, and the guarded package is restored before delivery.

No call produced a structured error code in this scratch run: the AL runner observed an unhandled platform permission exception instead. In particular, the Data Exchange lists failed on **IndirectRead**; no list returned data in this environment. We do not infer a BusinessCentralError code or claim an observed data bypass.

| Red test | Observed answer/code |
|---|---|
| `Scenario_AC01_AccountList_MissingSetupRead` | No JSON code; Sorry, the current permissions prevented the action. (TableData 10035137 Storage Setup ori Bifrost Storage Setup Read: Bifrost Attachments) |
| `Scenario_AC01_AttachmentCreateFromStaging_MissingSetupRead` | No JSON code; Sorry, the current permissions prevented the action. (TableData 10035137 Storage Setup ori Bifrost Storage Setup Read: Bifrost Attachments) |
| `Scenario_AC01_AttachmentCreateLinked_MissingSetupRead` | No JSON code; Sorry, the current permissions prevented the action. (TableData 10035137 Storage Setup ori Bifrost Storage Setup Read: Bifrost Attachments) |
| `Scenario_AC01_AttachmentRestore_MissingSetupRead` | No JSON code; Sorry, the current permissions prevented the action. (TableData 10035137 Storage Setup ori Bifrost Storage Setup Read: Bifrost Attachments) |
| `Scenario_AC01_DirectoryCreate_MissingSetupRead` | No JSON code; Sorry, the current permissions prevented the action. (TableData 10035137 Storage Setup ori Bifrost Storage Setup Read: Bifrost Attachments) |
| `Scenario_AC01_DirectoryDelete_MissingSetupRead` | No JSON code; Sorry, the current permissions prevented the action. (TableData 10035137 Storage Setup ori Bifrost Storage Setup Read: Bifrost Attachments) |
| `Scenario_AC01_DirectoryExists_MissingSetupRead` | No JSON code; Sorry, the current permissions prevented the action. (TableData 10035137 Storage Setup ori Bifrost Storage Setup Read: Bifrost Attachments) |
| `Scenario_AC01_DirectoryList_MissingSetupRead` | No JSON code; Sorry, the current permissions prevented the action. (TableData 10035137 Storage Setup ori Bifrost Storage Setup Read: Bifrost Attachments) |
| `Scenario_AC01_FileCopy_MissingSetupRead` | No JSON code; Sorry, the current permissions prevented the action. (TableData 10035137 Storage Setup ori Bifrost Storage Setup Read: Bifrost Attachments) |
| `Scenario_AC01_FileCopyToStaging_MissingSetupRead` | No JSON code; Sorry, the current permissions prevented the action. (TableData 10035137 Storage Setup ori Bifrost Storage Setup Read: Bifrost Attachments) |
| `Scenario_AC01_FileCreate_MissingSetupRead` | No JSON code; Sorry, the current permissions prevented the action. (TableData 10035137 Storage Setup ori Bifrost Storage Setup Read: Bifrost Attachments) |
| `Scenario_AC01_FileCreateFromStaging_MissingSetupRead` | No JSON code; Sorry, the current permissions prevented the action. (TableData 10035137 Storage Setup ori Bifrost Storage Setup Read: Bifrost Attachments) |
| `Scenario_AC01_FileDelete_MissingSetupRead` | No JSON code; Sorry, the current permissions prevented the action. (TableData 10035137 Storage Setup ori Bifrost Storage Setup Read: Bifrost Attachments) |
| `Scenario_AC01_FileExists_MissingSetupRead` | No JSON code; Sorry, the current permissions prevented the action. (TableData 10035137 Storage Setup ori Bifrost Storage Setup Read: Bifrost Attachments) |
| `Scenario_AC01_FileGet_MissingSetupRead` | No JSON code; Sorry, the current permissions prevented the action. (TableData 10035137 Storage Setup ori Bifrost Storage Setup Read: Bifrost Attachments) |
| `Scenario_AC01_FileList_MissingSetupRead` | No JSON code; Sorry, the current permissions prevented the action. (TableData 10035137 Storage Setup ori Bifrost Storage Setup Read: Bifrost Attachments) |
| `Scenario_AC01_FileMove_MissingSetupRead` | No JSON code; Sorry, the current permissions prevented the action. (TableData 10035137 Storage Setup ori Bifrost Storage Setup Read: Bifrost Attachments) |
| `Scenario_AC01_UploadBegin_MissingSetupRead` | No JSON code; Sorry, the current permissions prevented the action. (TableData 10035137 Storage Setup ori Bifrost Storage Setup Read: Bifrost Attachments) |
| `Scenario_AC01_UploadCommit_MissingSetupRead` | No JSON code; Sorry, the current permissions prevented the action. (TableData 10035137 Storage Setup ori Bifrost Storage Setup Read: Bifrost Attachments) |
| `Scenario_AC01_DefinitionList_MissingDefRead` | No JSON code; Sorry, the current permissions prevented the action. (TableData 1222 Data Exch. Def IndirectRead: Bifrost Attachments) |
| `Scenario_AC01_DefinitionList_MissingLineRead` | No JSON code; Sorry, the current permissions prevented the action. (TableData 1227 Data Exch. Line Def IndirectRead: Bifrost Attachments) |
| `Scenario_AC01_DefinitionList_MissingMapRead` | No JSON code; Sorry, the current permissions prevented the action. (TableData 1224 Data Exch. Mapping IndirectRead: Bifrost Attachments) |
| `Scenario_AC01_DefinitionList_MissingTypeRead` | No JSON code; Sorry, the current permissions prevented the action. (TableData 1213 Data Exchange Type IndirectRead: Bifrost Attachments) |
| `Scenario_AC01_TypeList_MissingTypeRead` | No JSON code; Sorry, the current permissions prevented the action. (TableData 1213 Data Exchange Type IndirectRead: Bifrost Attachments) |
| `Scenario_AC01_TypeList_MissingDefRead` | No JSON code; Sorry, the current permissions prevented the action. (TableData 1222 Data Exch. Def IndirectRead: Bifrost Attachments) |
| `Scenario_AC01_EntryList_MissingEntryRead` | No JSON code; Sorry, the current permissions prevented the action. (TableData 1220 Data Exch. IndirectRead: Bifrost Attachments) |
| `Scenario_AC01_EntryList_MissingFieldRead` | No JSON code; Sorry, the current permissions prevented the action. (TableData 1221 Data Exch. Field IndirectRead: Bifrost Attachments) |
| `Scenario_AC01_Restore_MissingLinkWrite` | No JSON code; Sorry, the current permissions prevented the action. (TableData 10035135 Storage Attachment Link ori Bifrost Storage Attachment Link Delete: Bifrost Attachments) |
| `Scenario_AC06_ReadAndWrite_English` | No JSON code; Sorry, the current permissions prevented the action. (TableData 10035137 Storage Setup ori Bifrost Storage Setup Read: Bifrost Attachments) |
| `Scenario_AC06_ReadAndWrite_Icelandic` | No JSON code; Sorry, the current permissions prevented the action. (TableData 10035137 Storage Setup ori Uppsetning Bifröst geymslu Read: Bifrost Attachments) |

## Rulings applied

1. Ruling 8118047250 (27 December 2026), all ten answers: handler guards and all list tables; upload ordering and open design; unchanged disabled delete; AC1–AC6; named public-dispatcher tests and scratch mutation; exact missing-right roles; no leakage/effects; confirmation helper; effective-lowering canaries and owned-tenant override; collision check against main and open siblings #319, #322 and #323.
2. Worker-1 binding: use is29-10 / w129-10 only, tenant-scoped own builds, local test runner, no COSMO.

No shipped permission set, public procedure, message key, dependency floor, CI file or pipeline was changed. New object allocations: test codeunit 96251 and test permission set 96251; checked by object type against main and open PRs #319, #322 and #323 before push.

## Direct MCP checks and cleanup

All 22 touched types were invoked through origo MCP on is29-10 in 1033 and 1039: **44 passed, 0 failed, 0 skipped**. Storage validation probes use empty input and expect MissingParameter or collected MultipleErrors; the catalogue/list probes succeed. Upload.Begin creates an own session without a storageCode, Append adds synthetic content, and Commit correctly refuses the absent storage binding with PreconditionFailed. Every session is aborted; app cleanup deletes the transient headers. No live storage account, connector call, write-guard change or session-approval change was needed.

The 1039 catalogue descriptions, refusal fields and nextStep texts were read back. Shared read/write PermissionDenied texts are additionally checked exactly by the two locale tests through queued public dispatch. English-only help chapters stay locked.

| Type | 1033 | 1039 |
|---|---|---|
| Storage.Account.List | Success | Success |
| Storage.Attachment.CreateFromStaging | MultipleErrors | MultipleErrors |
| Storage.Attachment.CreateLinked | MultipleErrors | MultipleErrors |
| Storage.Attachment.Restore | MultipleErrors | MultipleErrors |
| Storage.Directory.Create | MultipleErrors | MultipleErrors |
| Storage.Directory.Delete | MultipleErrors | MultipleErrors |
| Storage.Directory.Exists | MultipleErrors | MultipleErrors |
| Storage.Directory.List | MissingParameter | MissingParameter |
| Storage.File.Copy | MultipleErrors | MultipleErrors |
| Storage.File.CopyToStaging | MultipleErrors | MultipleErrors |
| Storage.File.Create | MultipleErrors | MultipleErrors |
| Storage.File.CreateFromStaging | MultipleErrors | MultipleErrors |
| Storage.File.Delete | MultipleErrors | MultipleErrors |
| Storage.File.Exists | MultipleErrors | MultipleErrors |
| Storage.File.Get | MultipleErrors | MultipleErrors |
| Storage.File.List | MissingParameter | MissingParameter |
| Storage.File.Move | MultipleErrors | MultipleErrors |
| Storage.Upload.Begin | Success | Success |
| Storage.Upload.Commit | PreconditionFailed | PreconditionFailed |
| DataExchange.Definition.List | Success | Success |
| DataExchange.Type.List | Success | Success |
| DataExchange.Entry.List | Success | Success |

Tenant cleanup: the own Attachments test app, Attachments app and the Foundation test app installed for this task were uninstalled with extension-data deletion and unpublished. Foundation 28.0.26.0, already installed at the checkpoint, remains. No scratch package or business fixture is intentionally retained.

## PR #324 amendment: ContractParameterKeys

The initial head `080d0535d0b38cae8755c185a449d8c821c42dc4` passed paired build/test CI, but ContractParameterKeys reported 34 parameter-read analysis problems. Its source analysis lost request provenance when the new permission early exit preceded `GetRequestJson()`.

The amendment obtains the caller's request JSON before the setup permission guard in the 13 file/directory handlers with that ordering, including the two staging siblings. Permission checks still precede setup reads, connector resolution, parameter processing and effects. No parameter, contract, permission set, assertion, analyzer or allow-list changes. Local ContractParameterKeys passes with zero allow-list entries. Product and tests compile with CodeCop, UICop and AppSourceCop: zero errors and zero warnings.

The first local retry omitted Foundation Tests, which the previous cleanup removed: 28 passed / 50 failed / 0 skipped, with `TRIAL_NOT_STARTED` refusals. Restoring the own-compiled Foundation Tests fixture is required before interpreting the permission regressions. This setup failure is retained in the task evidence.

Earlier bilingual MCP and UI evidence carries forward for this source-analysis repair, which changes no supported request behaviour. Licence-path checks remain NOT_RUN per the standing ruling. Exact-head paired CI is required after the amendment is pushed.

Amendment verification on is29-10: English targeted tests (96215/96216/96251/96265/96281/96297), **78 passed / 0 failed / 0 skipped**. Icelandic local rerun: **NOT_RUN to completion** — `testPage 130455 failed: ClientSession State is InError (Wait time 0 seconds)` after a server transaction rollback and HTTP 500; partial results are not counted. The first direct MCP call also lost its response; the raw serial retry confirms the Client Services failure. No further retry in this task. Earlier completed 1039 evidence remains the previous-head evidence.

Amendment cleanup: Attachments Tests and task-installed Foundation Tests were uninstalled with extension-data deletion and unpublished. Attachments was uninstalled with extension-data deletion, but remains published and uninstalled on is29-10 (package `1fc27670-1799-4edc-8d7c-92d694768b4a`). Two unpublish attempts failed: HTTP 400 `An unexpected error occurred after a database command was cancelled`, then `fetch failed`. A read-only Automation API query confirms the residue. No third retry; tooling recovery and final unpublish are handed off. Prior Foundation remains.
