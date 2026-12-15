# Verify story79 permission boundaries

| Surface | Actor role and explicit prerequisites | Source regression | Acceptance status |
|---|---|---|---|
| Foundation baseline | Actual `BIFROST API ori`, same authenticated caller/company; operator-provided usable license/EULA state | `Help.WhoAmI.Get` precedes each lowered actor phase | Runtime pending; internal dispatch does not prove external API licensing |
| Storage setup card | Actual `BIFROST Attach ori` plus Foundation baseline | Card field change and fresh persisted readback | Passed (96218, bc28-w1, 13.10.2026) |
| Setup denial | Source-derived `Storage79 Setup ori` replaces Attach; setup R, no I/M/D | Card refusal; independent insert/modify/delete attempts; original setup readback | Passed (96218, bc28-w1, 13.10.2026) |
| Account discovery | Actual Attach plus Foundation baseline | `Storage.Account.List` must return the seeded X79 row | Passed (96218, bc28-w1, 13.10.2026); not provider selection proof |
| Real account selection/Test Connection | Actual Attach, installed connector's documented role, licensed provider account | Actual card account action and real registered account | Blocked on exact connector fixture/roles/access; mock account IDs are not substitutes |
| File/directory operations | Actual Attach plus Foundation baseline; existing in-memory connector | Create/get/exists/list/copy/move/delete; bytes and deletion readback; invalid content leaves no file | Passed (96218, bc28-w1, 13.10.2026); supplemental mock backend only |
| Upload begin/append/status/commit/abort | Actual Attach plus Foundation baseline; current genuine session | Byte assembly, persisted committed/aborted state, chunk deletion, empty-commit refusal | Passed (96218, bc28-w1, 13.10.2026) |
| Native creation and CommitToRecord | Actual Attach plus Foundation baseline; Customer R, Document Attachment RIMD | Public dispatch plus native content/row readback | Passed (96218, bc28-w1, 13.10.2026); verify effective base-app/media prerequisites at runtime before declaring minimum role |
| Missing native source read | Actual Attach and native target fixture, no Customer R | Valid CreateForRecord payload must refuse with PermissionDenied; target/source readback | Passed (96218, bc28-w1, 13.10.2026); response nextStep requirement intentionally retained |
| Missing native target mutation | Actual Attach, Customer R and Document Attachment R, no native IMD | Buffered CommitToRecord must refuse, retaining session/chunk bytes and no attachment | Passed (96218, bc28-w1, 13.10.2026) |
| Offload/open/restore | Actual Attach, Foundation baseline and native baseline | Dispatch, base-app content-export trigger, link/native/mock bytes and deletion readback | Passed (96218, bc28-w1, 13.10.2026); preserves #11 native contract hold and #75 ownership |
| Missing link mutation | Source-derived `Storage79 Link ori` replaces Attach; link R only, native mutation granted | Valid offload must refuse before native clear/remote write; native/link/mock readback | Passed (96218, bc28-w1, 13.10.2026) |
| Data Exchange discovery | Actual `BIFROST DataExch ori` plus Foundation baseline | Seeded Definition.Get/List, Type.List, Entry.Get/List; entry blob and full graph readback | Passed (96218, bc28-w1, 13.10.2026); only six registered discovery surfaces |
| Each discovery read omitted | Derived DataExch fixture replaces advertised role; exactly one of eight table reads omitted | Verify all eight effective read preconditions, dispatch seeded graph, persisted graph/blob readback | Eight regressions passed (96218, bc28-w1, 13.10.2026) |
| Registered Type.Set/Import.Run/Export.Run refusal | Actual DataExch + Attach + Foundation API roles; all discovery reads granted, every Data Exchange mutation absent | Valid import/export definitions and complete requests; type/graph/blob/entry-count and mock source/target readback | Three regressions passed (96218, bc28-w1, 13.10.2026); #82 retains product ownership |
| Definition.Export | Actual DataExch plus Foundation API baseline; omitted-definition-read actor | Dispatch seeded header, verify exact code/name, then refuse the missing read and preserve the graph | Source scenarios added in 96218; current-tip native execution pending |
| Entry.Process (#150) | Actual DataExch plus Foundation API baseline; Customer mapping target not writable | Seeded entry refuses with PermissionDenied naming the definition before any mapping runs; graph/blob readback, no entry marker | Source scenario in 96218 |
| Entry.Process minimum role | Actual DataExch plus write on the mapping target table only (test `DX Test Target ori`); no Data Exchange mutation | Imported fixture entry is processed: both target rows and the processed marker read back | Source scenario in 96218; the marker uses its inherent permissions |
| Entry.Delete (#150) | Actual DataExch without Data Exch. mutation; then `Storage79 DxWr ori` (Data Exch. RIMD) without Data Exch. Field mutation | Both refuse with PermissionDenied naming table 1220 and 1221 in turn; entry, field and blob readback | Two source scenarios in 96218 |
| Entry.Delete minimum role | Actual DataExch plus `Storage79 DxRows ori` (Data Exch. and Data Exch. Field RIMD) | Entry and its fields are deleted, `deletedFieldCount` 1, definition stays | Source scenario in 96218 |
| Definition.Import (#150) | Actual DataExch plus Foundation API baseline, no definition mutation | Valid exported XML under a new code refuses with PermissionDenied naming table 1222; no definition or line definition installed, seeded graph readback | Source scenario in 96218 |
| Definition.Import minimum role | Actual DataExch plus `Storage79 DxDef ori` (five definition tables RIMD) | Copy installed under the new code with line definition and mapping; entry tables stay read-only | Source scenario in 96218 |
| PaymentExport.Run (#150) | Actual DataExch plus Foundation API baseline, no Gen. Journal Line mutation | Valid inline journal request refuses with PermissionDenied naming table 81; line not marked exported, no entry, no credit transfer register | Source scenario in 96218; no positive scenario (needs a bank account payment export format) |
| Storage.Upload.CommitToDataExchange (#150) | Actual DataExch + Attach + Foundation API; then also `Storage79 DxWr ori` without Data Exch. Field mutation | Both refuse with PermissionDenied naming 1220 and 1221; session stays open with its chunk bytes, no entry or marker | Two source scenarios in 96218 |
| CommitToDataExchange minimum role | Actual DataExch + Attach plus `Storage79 DxRows ori` | Upload imported: entry on the requested definition, persisted fields match `fieldCount`, session committed, chunks cleared | Source scenario in 96218 |
| Two actual SaaS identities | Separate operator-approved online sandbox sessions A/B, same company/license and real protected connector access | A begins/appends; B cannot see/status/append/abort/commit/CommitToRecord; A retains control; source/target/provider readback | Genuine access blocker; no audit-field or LowerPermissions impersonation |
| Provider read/write denials | Exact licensed connector package/roles and isolated X-prefixed backend root | Real success and denied operations with remote source/target readback | Genuine access blocker; no synthetic provider certification |
| Legacy takeover denial, #76 | Immutable supported legacy package; actual denied source read/Access Control write; real install/upgrade execution context | Worker-10 owns lifecycle/schema tests 96209/96210 and fixture manifest | Coordination requested through internal-review; legacy access hold remains |

## Run the supplemental AL suite

1. Build app and test app with CodeCop, UICop and AppSourceCop. Both must produce 0 errors and 0 warnings.
2. Compile and test against the pinned Foundation package **28.0.3.530** (the version in `app/app.json` and `test/app.json`, staged by CI from the core 28.0.3 release) with application **28.3.0.0**.
3. Verify exact Microsoft test-library symbols. The test app explicitly depends on Permissions Mock. `Library - Lower Permissions.SetExactPermissionSet` avoids the extra All Objects/Test Tables/D365 Basic assignments of Push/Set. The test library must actually be running: every actor phase checks `HasChangedPermissions` and absent Customer mutation. Missing prerequisites fail rather than early-pass.
4. Run all baseline tests plus codeunit **96218 Storage 79 Perm Tests ori** on one owned disposable W1 environment. Calls remain serial. Record the source SHA, deployed app/test versions and actual pass/fail/skipped counts.
5. Record genuine two-identity/provider/lifecycle results separately after operator access release. AL role simulations cannot satisfy those acceptance rows.

## Inspect the exact permission union

`BIFROST DataExch ori` supplies the discovery reads (plus field groupings, transformation rules and the entry marker) and no table mutation grants. Use it with the Foundation API baseline for discovery, including `DataExchange.Definition.Export`. Type.Set, Import.Run, Export.Run, Definition.Delete and the #150 types Entry.Process, Entry.Delete, Definition.Import, PaymentExport.Run and Storage.Upload.CommitToDataExchange also need the appropriate standard BC mutation grants (Entry.Process: the mapping target tables; CommitToDataExchange also needs `BIFROST Attach ori` for the upload session). The entry marker `DataExch Entry Link ori` carries inherent RIMD. Definition.Delete checks Data Exch. Def read/mutation and Data Exchange Type/Bank Export/Import Setup read before any reference query or deletion. This source check grants no additional access.

The shared mutation precheck uses `RecordRef.WritePermission`, preserving the existing storage reader semantics. The new read-only regression proves refusal when mutation is absent. Separate effective identities with insert/modify-only and delete-only rights still need runtime verification; this change does not claim a distinct delete-right preflight or replace the platform's final Delete permission check.

Attachments grants its own storage objects and delegates account access through the registered platform connector. It no longer reads connector-owned account tables or supplies their indirect metadata grants. The generic interface tests use a separate registered test connector with no account tables; real provider roles remain owned by the selected connector and require genuine-identity verification.

Foundation source inspected at `f975756233b81684a765c0e950b0912cb9f718ef`: `BIFROST API ori` includes LOGIN and wildcard table/codeunit execute only, not wildcard tabledata. The interface refactor does not add wildcard data grants. Installed-package effective permissions still need same-candidate identity verification.

| Test set ID | Name | Purpose |
|---|---|---|
| 96218 | Storage79 Test ori | Enumerated test/assertion/lowering/mock codeunit execution, plus a temporary Setup ori read for core issue 959; no attachment tabledata or wildcard |
| 96219 | Storage79 Setup ori | Main's Attach grants with only setup IMD removed |
| 96220 | Storage79 Source ori | Native attachment RIMD, no Customer read |
| 96221 | Storage79 Target ori | Customer R and native attachment R, no native mutation |
| 96222 | Storage79 Link ori | Main's Attach grants with only link IMD removed |
| 96223 | Storage79 DxWr ori | Data Exch. RIMD only; isolates the Data Exch. Field check |
| 96224 | Storage79 DxRows ori | Data Exch. and Data Exch. Field RIMD |
| 96227–96234 | Storage79 Entry/Column/Def/Field/FldMap/Line/Map/Type ori | Main's DataExch grants with one named table read removed |
| 96247 | Storage79 DxDef ori | RIMD on the five definition tables Definition.Import writes |

The positive native actor adds Source + Target to the actual Attach/API roles to supply only the enumerated native tabledata baseline. These are test-app fixture sets, not advertised production roles. Setup/Link/discovery omission fixtures replace the original role; adding the original back would invalidate the denial. The observer phase calls `StopLoggingNAVPermissions` to restore the runner's original permissions for fresh readback. It supplies no evidence of actor access. Test helpers have no elevated `Permissions`/`InherentPermissions` on protected product tables.

The actual Foundation **BIFROST API ori** package grants `table * = X` and `codeunit * = X` and includes LOGIN/Changelog - Read. This is the advertised dependency role's existing union, not a test-added wildcard. Consequently Attach's missing explicit execute grant for contract codeunit **10035183** (`Storage Contract Parts ori`) does not alone prove an effective runtime defect. The shared-help regression retains the advertised union and adds no experimental contract grant. No connector omission role is invented without exact package semantics.

No source test rewrites identity fields, provisions membership/credentials, activates unregistered Data Exchange handlers, repairs product grants, or changes #11's held native behavior. Optional #21/#23–#26 and personal #20 are excluded.

## Retain real blockers and ownership

| Gate | Named owner | Resume evidence |
|---|---|---|
| Immutable Microsoft/Foundation inputs and guards | Worker-6, #78 | Protected ready-input manifest, actual compiler/symbol hashes and required guard repairs |
| Two licensed restricted online identities, connector/provider and legacy access | Gunnar, operator; administrator/verifier custodians to be explicitly designated | Approved disposable online sandbox/company, protected per-identity MCP paths, delegated SaaS UI verifier, exact connector roles/license and isolated backend root, immutable legacy package |
| Legacy lifecycle denial | Worker-10, #76/PR85 | Actual owner fixture/allocation receipt and versioned supported schema/lifecycle evidence |
| Shipped Data Exchange refusal implementation | Worker-9, #82 | Own scoped current-tip behavior and verification; #79 does not take over its product files |
| Publication, infrastructure and explicit release | Existing respective owners | Their recorded release; source preparation releases none of these holds |

Runtime result 13.10.2026: branch `fix/attachments-open-issues-20261013`, app and test compiled with CodeCop, UICop and AppSourceCop at 0 errors and 0 warnings (AL compiler from the VS Code AL extension 18.1), published to bc28-w1 (W1, BC 28) and run with `Run-BifrostTests.ps1`: 19 codeunits, 267 tests, 267 passed, 0 failed; codeunit 96218 `Storage 79 Perm Tests ori` ran 28 of 28. These are AL role simulations under `TestPermissions = Restrictive` with Library - Lower Permissions. The rows marked as access blockers (two real SaaS identities, licensed connector/provider roles, legacy takeover denial with real permissions) still need an operator and are not covered by this run.

## Issue 286: local BC 29 baseline diagnosis (14 December 2026)

| Input or check | Worker-6 result |
|---|---|
| Owned environment | `w129-16`, BC 29, CRONUS International Ltd. |
| Installed Foundation / Foundation Tests | `28.0.26.0` / `28.0.26.0`; retained throughout |
| Microsoft application and seven test-library packages | `29.0.54011.55407` |
| Own Attachments / Tests | `28.3.5.0`, main `35cf2c5cf0fd10bcf3b9cf70f598fe41e8503e57` plus the restrictive fixture correction below |
| Earlier green CI comparison | Run `49339832772`, candidate `8db3408dbc70aca6fff19a9a537fa6cf8cd76b74`; configured BC `28.5.54151.55751`, pinned Foundation `28.0.22.896` from source `9c79c86da18d9540cdd31edafdf1babc9e07e633` |
| Original source denial, individually | 1 passed / 0 failed / 0 skipped under each runner 130450 and 130451 |
| Original target denial, individually | 1 passed / 0 failed / 0 skipped under each runner 130450 and 130451 |
| Complete original codeunits | 96218: 40/0/0; 96287: 33/0/0, runner 130450 |
| After restrictive fixture correction | Complete 96218 and 96287: 73 passed / 0 failed / 0 skipped, runner 130450 |
| Additional shared-fixture suites | None: no shared fixture, helper or permission set changed |

The temporary diagnostic in existing codeunit 96218 measured Customer read/write after the exact test set, API role, Attach role, WhoAmI dispatch and Source prerequisite. Every stage returned **No/No**; the Source union retained Document Attachment read/write **Yes/Yes**. After initialization an actual Customer `Get` was refused. A preceding granted-native test did not change that result. These probes deliberately reported observations through diagnostic errors; they are not passing regression counts and were removed before the final build. A function filter containing `|` selected zero tests and supplies no verification evidence.

The API permission source at pinned Foundation 28.0.22.896 and the local 28.0.26.0 symbol differs only by the latter's execute grant for `ChgLog Changed Records ori`. Both include LOGIN; neither directly grants Customer read. This comparison does **not** establish that changing Foundation would correct the historical failure. No dependency, product grant or production refusal was changed.

For a `tableName` request, `Storage Attachment Mgt ori.ReadRecordAddress` carries that parameter into the host-read refusal. If host read succeeds, `ListForRecord` subsequently checks Document Attachment read through `Storage Request Reader ori.RespondIfTablePermissionDenied`, whose refusal parameter is `tableId`. The accepted diagnosis is **cause: w129-18 tenant state granting the lowered actor Customer read; exact contributor not captured**. Both historical failures arise from that condition; `tableId` is the consequence of Customer read succeeding, not a separate defect. The [binding diagnosis ruling](https://github.com/businesscentralal/bc-origo-bifrost-attachments/issues/286#issuecomment-7709777069) cites w129-16 on the same Foundation 28.0.26.0: 96218 **40/0/0** and 96287 **33/0/0**, with Customer read **No** at every lowering stage, plus clean CI [49339832772](https://github.com/businesscentralal/bc-origo-bifrost-attachments/actions/runs/49339832772): **637/0/0**. The Foundation version is not the cause. The two failures reported on worker-8 remain disclosed; passing worker-6 results do not relabel them PASS.

The accepted phase-1 default authorizes an evidence-supported codeunit-wide Restrictive change. Codeunit 96287 now declares `TestPermissions = Restrictive`; `Scenario_AC18_TargetDenied` also asserts effective Customer-read denial before dispatch. Its named permission-set union, original PermissionDenied/`tableName` assertion and other assertions remain intact. Setup and observer readback still restore the runner through the existing helper. No new object IDs, permission broadening, public-contract change, UI change or public-docs impact.

[Issue #286](https://github.com/businesscentralal/bc-origo-bifrost-attachments/issues/286) is closed by this diagnosis: AC01/AC02 are met by the bounded diagnosis per [ruling 7709777069](https://github.com/businesscentralal/bc-origo-bifrost-attachments/issues/286#issuecomment-7709777069), as clarified by [ruling 7711041642](https://github.com/businesscentralal/bc-origo-bifrost-attachments/issues/286#issuecomment-7711041642). The exact historical permission contributor is tracked in [#288](https://github.com/businesscentralal/bc-origo-bifrost-attachments/issues/288), low priority and not blocking #287. Licence-path: NOT_RUN (standing ruling). UI/screenshots: n/a (test fixture only).
