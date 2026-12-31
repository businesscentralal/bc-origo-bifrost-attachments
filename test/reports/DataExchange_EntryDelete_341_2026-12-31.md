# Entry.Delete regression evidence — issue #341

| Sent LCID | Overlapping pairs | Completed playbooks | Failed | Repeated non-overlapping pairs |
|---|---:|---:|---:|---:|
| 1033 | 20 | 40 | 0 | 0 |
| 1039 | 5 | 10 | 0 | 0 |

Reginn (worker-6), 31 December 2026. Synthetic data; no provider or model calls.
AL source commit: `87a974e64057df3c9c91843c94eb6e331069eceb`. Attachments main merged before verification: `c15221131bce8ce2d735a460b37d4236679222a7`.
Ruling 8251508854 accepts the preserved 96255 local passes with runner 130451 (2/2 per language); ruling 8253226066 requires a CI runner split; the PR Current state names the full pushed candidate SHA and paired CI URL. AC4 remains pending until that exact-head run succeeds.

## Delivered scope

Tests, evidence and the narrowly authorized CI runner split only: no Attachments product code, request, response, help, translation, permission contract or UI changes.
The external lock correction is [Orchestrator #616](https://github.com/businesscentralal/bc-origo-bifrost-orchestrator/issues/616), closed by merged [PR #618](https://github.com/businesscentralal/bc-origo-bifrost-orchestrator/pull/618).
Own Orchestrator main `6d25889d8eeeaede3661859ea7c5ef860a2c7a46` was compiled and published at tenant scope on `is29-16` before AC2. AC2 ran with Attachments AL source `e342f32d81e222250d332482aa929f7324e69ded`; the later fixture helper changes only tests. Current main remains c152211, no app conflict or product change; carry-forward is authorized by ruling 8248996976 point 4.
AC2 used own IS Foundation main `6668a470c9a98292a05a438d08de10a52c58c188` and DocEx main `7f259f9cd68a1f721f956c6425a823d94f5698a7` from the preserved baseline. Both are own builds. W1 reports the Foundation version as 28.0.26.0; no source-provenance claim is made for that previously installed W1 build.

## Captured cause before the correction

The baseline capture ran five pairs per language. All ten remittance runs Completed; all ten invoice-response runs Failed at Entry.Delete. Those 20 capture runs are excluded from AC2.
The focused two-session diagnostic captured the following code and stack in both languages. The receipt is Code[20], so BC uppercased the error token; its original casing is not claimed.

```text
GetLastErrorCode receipt: NDBCS:LOCKTIMEOUT
Copy Table Events ori (10035623).DeleteKeyMapRowsOnDataExchDelete line 9
DataExch Entry Delete Impl ori (10035160).DeleteEntry line 48
DataExch Entry Delete Impl ori (10035160).OnRun line 2
DataExch Entry Delete Impl ori (10035160).ExecuteBifrostTask line 12
Message Task ori (10078251).ProcessIncomingMessage line 174
Dispatcher ori (10078252).EnqueueAndProcess / Execute
DataExch Fixture ori (96241).Dispatch
DataExch Delete341 Call ori (96259).OnRun line 9
DataExch Delete341 Sess ori (96257).OnRun line 13
```

Blocking statement: Orchestrator `app/src/DataCopy/CopyTableEvents.Codeunit.al:35` at `6d30cec5a1bb5f1e67609a0c18da440b5ef9b85e`: `KeyMap.DeleteAll()` filtered on Data Exch. Entry No. The subscriber ignored RunTrigger. PR #618 scans primary keys with ReadUncommitted, then locks and rechecks each matching row and deletes within the original transaction. No retry or queue was added.
SQL plan/physical lock resources were not captured; the call stack and subscriber statement identify the source boundary. See the [original capture](https://github.com/businesscentralal/bc-origo-bifrost-attachments/issues/341#issuecomment-8236626534) and [binding ruling](https://github.com/businesscentralal/bc-origo-bifrost-attachments/issues/341#issuecomment-8236779575).

## AC1 and AC3 AL tests

Codeunit 96255 imports through the public dispatcher. A commits B’s entry fixture, imports another XML entry and holds its Data Exch., parsed fields and both marker writes uncommitted. B executes Entry.Delete in codeunit 96259; its successful Boolean Codeunit.Run commits before codeunit 96257 records completion. A observes that completion before releasing its transaction, checks B’s four row groups are absent and its own four groups still exist, then cleans its fixtures. The 60-second limit is a failure watchdog, never the success criterion.
The rollback test injects a specific test-only failure after Data Exch. deletion, asserts that exact error and verifies restoration of the entry, all four XML parsed fields, entry marker and completed-line marker. Existing tests cover unknown entries, another owner, incoming-document use and lowered-permission delete paths.
There is no Orchestrator dependency in the test manifest and no dynamic Orchestrator-table access in the delivered tests.

| W1 run | Passed | Failed | Skipped |
|---|---:|---:|---:|
| w1-341-1033 | 2 | 0 | 0 |
| w1-341-1039 | 2 | 0 | 0 |
| resume-w129-16-96291-en-US | 7 | 0 | 0 |
| resume-w129-16-96242-en-US | 56 | 0 | 0 |
| resume-w129-16-96255-en-US | 1 | 1 | 0 |
| resume-w129-16-96218-en-US | 42 | 0 | 0 |
| resume-w129-16-96291-is-IS | 7 | 0 | 0 |
| resume-w129-16-96242-is-IS | 56 | 0 | 0 |
| resume-w129-16-96255-is-IS | NOT_RUN (130450 cannot start sessions) | n/a | n/a |
| resume-w129-16-96218-is-IS | 42 | 0 | 0 |

W1 is `w129-16`. The preserved w1-341 rows used the Disabled runner and passed 2/2 per language; their code is unchanged. The new 96255 en-US attempt with required runner 130450 passed rollback but rejected AC1: `Sessions can only be started in tests that are run by a TestRunner that has TestIsolation set to Disabled.` Its Icelandic attempt was not repeated because the same runner incompatibility is deterministic. Ruling 8251508854 confirms 130451 for 96255 and accepts the preserved 2/2 per language without another tenant run. The 130450 failure and unstarted Icelandic attempt remain wrong-runner evidence, not passes. Remaining final refusal/restricted checks use runner 130450, one codeunit per call, English then Icelandic, native timeout 600000ms and wrapper 1500000ms. The earlier 750-second wrapper timeout and two native lock errors remain preserved as failed tooling attempts. Ruling 8248996976 confirmed the lock cleared and authorized these final runs. The initial English filtered attempt passed 11 checks and failed one incoming-document fixture auto-number insert before Entry.Delete; both callers now choose unused explicit keys with unchanged refusal assertions. Final results above certify those fixture calls. Codeunit 96218 lowers actor permissions explicitly.
Product and test app builds used alc with CodeCop, AppSourceCop and UICop: 0 errors, 0 warnings. Existing informational AA0477/AA0210 diagnostics are not suppressed or counted as warnings.

## AC2 method and per-pair ordering

The local P01 adapter sends the row’s LCID directly as the `invoke_message_type` `lcid` argument for both MCP clients. Each pair starts B95S-REMIT and B95S-INVRESP with Promise.all on separate clients. Server-side StartedAt/CompletedAt intervals below prove overlap. Every run has five distinct completed step logs, a distinct imported entry number, no remaining Data Exch./Data Exch. Field/entry-marker/line-marker rows, and no manual retry.
Before the next pair, readbacks require exactly one USD -900 journal line for the synthetic customer, exactly one invoice-response attachment and Delivered to Recipient status. The journal line, attachment and status are reset between pairs. Every one of these checks passed for every pair.

| LCID | Pair | Remittance start → finish (UTC) | Invoice response start → finish (UTC) | Overlap / all checks |
|---|---:|---|---|---|
| 1033 | 1 | 2026-12-31T07:20:31.7Z → 2026-12-31T07:20:37.27Z | 2026-12-31T07:20:31.7Z → 2026-12-31T07:20:35.307Z | PASS |
| 1033 | 2 | 2026-12-31T07:20:55.083Z → 2026-12-31T07:20:59.6Z | 2026-12-31T07:20:55.28Z → 2026-12-31T07:20:58.753Z | PASS |
| 1033 | 3 | 2026-12-31T07:21:13.513Z → 2026-12-31T07:21:15.807Z | 2026-12-31T07:21:13.717Z → 2026-12-31T07:21:15.333Z | PASS |
| 1033 | 4 | 2026-12-31T07:21:42.45Z → 2026-12-31T07:21:49.093Z | 2026-12-31T07:21:41.997Z → 2026-12-31T07:21:45.023Z | PASS |
| 1033 | 5 | 2026-12-31T07:22:06Z → 2026-12-31T07:22:16.663Z | 2026-12-31T07:22:05.477Z → 2026-12-31T07:22:13.457Z | PASS |
| 1033 | 6 | 2026-12-31T07:22:35.647Z → 2026-12-31T07:22:46.637Z | 2026-12-31T07:22:35.44Z → 2026-12-31T07:22:38.49Z | PASS |
| 1033 | 7 | 2026-12-31T07:23:07.003Z → 2026-12-31T07:23:12.467Z | 2026-12-31T07:23:06.993Z → 2026-12-31T07:23:09.167Z | PASS |
| 1033 | 8 | 2026-12-31T07:23:24.137Z → 2026-12-31T07:23:27.817Z | 2026-12-31T07:23:24.143Z → 2026-12-31T07:23:25.747Z | PASS |
| 1033 | 9 | 2026-12-31T07:23:40.857Z → 2026-12-31T07:23:48.523Z | 2026-12-31T07:23:40.413Z → 2026-12-31T07:23:42.26Z | PASS |
| 1033 | 10 | 2026-12-31T07:24:03.063Z → 2026-12-31T07:24:09.59Z | 2026-12-31T07:24:03.54Z → 2026-12-31T07:24:06.827Z | PASS |
| 1033 | 11 | 2026-12-31T07:24:33.94Z → 2026-12-31T07:24:42.453Z | 2026-12-31T07:24:34.04Z → 2026-12-31T07:24:40.867Z | PASS |
| 1033 | 12 | 2026-12-31T07:25:07.863Z → 2026-12-31T07:25:14.493Z | 2026-12-31T07:25:07.657Z → 2026-12-31T07:25:09.963Z | PASS |
| 1033 | 13 | 2026-12-31T07:25:28.737Z → 2026-12-31T07:25:35.16Z | 2026-12-31T07:25:28.54Z → 2026-12-31T07:25:31.747Z | PASS |
| 1033 | 14 | 2026-12-31T07:25:52.173Z → 2026-12-31T07:25:55.52Z | 2026-12-31T07:25:52.037Z → 2026-12-31T07:25:53.347Z | PASS |
| 1033 | 15 | 2026-12-31T07:26:13.603Z → 2026-12-31T07:26:19.427Z | 2026-12-31T07:26:13.433Z → 2026-12-31T07:26:15.447Z | PASS |
| 1033 | 16 | 2026-12-31T07:26:32.253Z → 2026-12-31T07:26:35.927Z | 2026-12-31T07:26:32.2Z → 2026-12-31T07:26:33.45Z | PASS |
| 1033 | 17 | 2026-12-31T07:26:48.393Z → 2026-12-31T07:26:51.56Z | 2026-12-31T07:26:48.417Z → 2026-12-31T07:26:50.077Z | PASS |
| 1033 | 18 | 2026-12-31T07:27:08.56Z → 2026-12-31T07:27:11.443Z | 2026-12-31T07:27:08.61Z → 2026-12-31T07:27:10.52Z | PASS |
| 1033 | 19 | 2026-12-31T07:27:26.783Z → 2026-12-31T07:27:37.307Z | 2026-12-31T07:27:26.783Z → 2026-12-31T07:27:28.313Z | PASS |
| 1033 | 20 | 2026-12-31T07:28:00.967Z → 2026-12-31T07:28:05.07Z | 2026-12-31T07:28:00.64Z → 2026-12-31T07:28:04.247Z | PASS |
| 1039 | 1 | 2026-12-31T07:28:52.093Z → 2026-12-31T07:28:54.687Z | 2026-12-31T07:28:52.127Z → 2026-12-31T07:28:53.197Z | PASS |
| 1039 | 2 | 2026-12-31T07:29:10.773Z → 2026-12-31T07:29:18Z | 2026-12-31T07:29:10.797Z → 2026-12-31T07:29:12.663Z | PASS |
| 1039 | 3 | 2026-12-31T07:29:31.367Z → 2026-12-31T07:29:36.66Z | 2026-12-31T07:29:31.363Z → 2026-12-31T07:29:33.633Z | PASS |
| 1039 | 4 | 2026-12-31T07:29:47.127Z → 2026-12-31T07:29:49.087Z | 2026-12-31T07:29:47.127Z → 2026-12-31T07:29:48.48Z | PASS |
| 1039 | 5 | 2026-12-31T07:29:58.41Z → 2026-12-31T07:30:07.86Z | 2026-12-31T07:29:58.443Z → 2026-12-31T07:30:01.107Z | PASS |

## AC4, cleanup and scope review

AC4 requires the paired CI full suite at the candidate SHA. Its URL and outcome belong in the PR Current state; this report does not claim an unobserved CI pass.
P01 cleanup removed the two definitions/playbooks, three mappings and their rules, journal setup, attachment, vendor and other removable fixtures. No new documents were posted in this continuation. The earlier approved seed’s posted invoice/purchase documents and ledger entries, and their synthetic customer/vendor, remain on the own IS tenant as previously disclosed.
Guard restoration and final readback are recorded in cleanup-verified-341.json in the worker evidence folder. The IS temporary test app was uninstalled with deleteExtensionData and unpublished (HTTP 204 each). W1 scoped cleanup compared creation timestamps with this task: removed 4 new Data Exch. entries, 6 new definitions, 4 synthetic customer fixtures, 5 mock setups and their test markers/target rows. Per-entry Data Exch. Field readbacks were zero. It preserved 2 older entries and 9 older definitions (14/27 December), rather than deleting all matching prefixes. The temporary Attachments Tests and Attachments product were uninstalled with deleteExtensionData and unpublished; Foundation, Foundation Tests and Inventory remain installed. W1 guard was restored to Blocked. See w1-cleanup-complete-resume.json in the evidence folder. Own IS product/dependency builds remain.
Screenshots: n/a (tests/evidence only, no changed pages or actions). Licence-path checks: NOT_RUN per standing rule. No external provider calls, new product objects, new user-facing text or warning suppressions. The separate Architect CI confirmation 8253893655 authorizes only the two-pass hook, its offline test and its pipeline-test call; no workflow or settings edits.
Self-review: object IDs 96255/96257/96259 and test permission set 96299 are free on merged main and no sibling PR was open at the allocation check. AL public helper/test summaries and permission execution lines are present. Manifests and public contracts are unchanged. No stale product/help statement is introduced because this delivery changes no product behavior; Entry.Delete and the retention subscriber were read, and README/help lock/delete statements were searched.

## Applied rulings (newest first)

- Architect CI confirmation [8253893655](https://github.com/businesscentralal/bc-origo-bifrost-attachments/pull/343#issuecomment-8253893655): scope is `.AL-Go/RunTestsInBcContainer.ps1`, `tools/Test-TestIsolation.ps1`, and only the offline-test call in `tools/Test-BifrostPipeline.ps1`. Applied by Andvari (worker-5).
- Ruling [8253226066](https://github.com/businesscentralal/bc-origo-bifrost-attachments/pull/343#issuecomment-8253226066): split Disabled codeunits to 130451, all others including Function to 130450; inventory includes comments before procedures; reject failed, skipped or missing tests and partial filters. AC1–AC3 and cleanup carry forward without AL changes. AC4 needs the new exact-head green paired run; no handover exception.
- Ruling [8251508854](https://github.com/businesscentralal/bc-origo-bifrost-attachments/issues/341#issuecomment-8251508854): 96255 uses 130451; unchanged-source local 2/2 per language accepted without repetition. Keep the wrong-runner 130450 failure disclosed.

- Ruling 8248996976: lock cleared; main already merged; rebuild/publish tenant-scope; sequential runner 130450 with extended wrapper; retain AC2 and use exact-head CI for AC4. Applied with the later 8251508854 exception for 96255; the wrong-runner failure remains disclosed above.
- Architect 8237876371: wait on Orchestrator #616; satisfied by merged PR #618.
- Worker ruling 8236779575: preserve captures; no Attachments workaround/retry/queue; build corrected Orchestrator on is29-16; deliver tests/evidence only if passing; stop AC2 on the first failure. All 25 post-fix pairs passed.
- Worker ruling 8233157047: retain checkout; obtain all nine test-library symbols without manifest changes; use worker-6 tenants and W1 for the AL suite; capture before selecting a fix. Applied.
- Architect 8232059201: AC1–AC4 and clarify answers 1–7 are binding; no Orchestrator test dependency; 20 English and 5 Icelandic overlapping post-fix pairs; capture runs excluded; no wait on #340; follow-ups #612/core #2209 do not block. Applied; final bilingual refusal/restricted checks passed 210/210, AC4 awaits paired CI. The 130450 concurrency failure is disclosed above; later rulings settle the runner and require the CI correction.
