# Issue 369: missing payment journal template

`DataExchange.PaymentExport.Run` returns `RecordNotFound` on `journalTemplate` when the batch lookup misses and the caller can read journal templates but the template does not exist. An existing template with a missing batch, or a caller without template read permission, keeps the previous `journalBatch` refusal.

| Acceptance criterion | Verification |
|---|---|
| AC01: unknown template, batch name exists elsewhere | `Scenario_AC01_UnknownTemplate_NamesTemplate_1033` / `_1039`; MCP in both locales with a seeded template and batch. |
| AC02: exact received value | `Scenario_AC02_UnknownTemplate_ReceivedIsTemplate`; MCP returns the template name sent. |
| AC03: existing template, unknown batch | `Scenario_AC03_UnknownBatch_NamesBatch_1033` / `_1039` and corrected `PaymentExport_UnknownBatch_RecordNotFound`; MCP in both locales. |
| AC04: both unknown | `Scenario_AC04_BothUnknown_NamesTemplateOnly`; one top-level `RecordNotFound` on `journalTemplate` in both MCP locales. |
| AC05: no export entry | `Scenario_AC05_UnknownTemplate_WritesNothing`; MCP global `Data Exch.` count unchanged at 128. |
| AC06: no template read right | Restrictive `Scenario_AC06_NoTemplateRead_KeepsBatchAnswer` in 96218 verifies the permission is absent and retains the structured batch answer. |
| AC07: Icelandic refusal | MCP readback matches all three intake labels, including `Bókarsniðmát X369NOPE fannst ekki.`; catalogue is Icelandic. |
| AC08: errors help | `Scenario_AC08_Help_ListsMissingTemplate`; MCP reads the `RecordNotFound` template entry. Help stays English. |

Reginn (worker-6) verified the code at `133a51c33a4d501ba9d9c86cb783d1ccf2dcad05` on own BC 29 W1 tenant `w129-16`, Foundation `28.0.26.0`, Attachments `28.3.5.0`, using own compiler packages published at tenant scope. Product and test apps compile with CodeCop, AppSourceCop and UICop: zero errors and warnings; nine pre-existing informational test diagnostics.

Targeted AL tests: **82 passed, zero failed, zero skipped**. Per locale: codeunit 96243, 32 passes; the new restrictive test in 96218, one pass; payment/re-export codeunit 96248, eight passes. MCP: six final checks across 1033 and 1039, with exact received values and localized refusal guidance. Full-suite evidence is the paired CI Test run at the PR head, tracked in the PR Current state comment.

The temporary MCP fixture was seeded by an external copy of the test app and is absent from the PR. An initial seed under normal Codeunit isolation rolled back; the fixture alone was then persisted and cleaned with Disabled isolation. Final native row counts confirmed its template and batch were removed. The task app and tests were uninstalled with `deleteExtensionData` and unpublished; pre-existing Foundation was retained. No guard or session approval switch changed; no live provider call occurred.

XLF was regenerated with the repository tool and synchronization passed. Test permission set **96241** `Att369 Batch ori` is the only new object; no product object or permission was added. Main `cc356b7` was freshly merged after verification, incorporating #362 and #372. Only CHANGELOG conflicted and both entries were retained; all AL source merged cleanly. Tenant evidence carries forward subject to green paired CI at the final head. Screenshots: n/a, no page/action change. Licence-path checks: NOT_RUN under the standing rule. No website docs impact; the change is documented by the in-app errors help and changelog.
