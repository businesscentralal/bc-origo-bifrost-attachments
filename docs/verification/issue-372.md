# Issue #372: empty Generic Export selections

| Request selector | Refusal parameter | Received value | Next step |
| --- | --- | --- | --- |
| Two nonexistent SystemIds in `recordIds` | `recordIds` | The original JSON array, subject to Foundation's existing 250-character limit | Check the recordIds: send SystemIds of existing records in the table, then retry. |
| A `tableView` matching no Customer | `tableView` | The supplied table view | Widen the tableView, then retry. |

Both cases retain `PreconditionFailed`, the existing error text and expected value. The existing `RecordIds.Count() > 0` selection condition also chooses the refusal, so an omitted or null `recordIds` still takes the tableView branch. The separately reported null-without-source behavior is outside this fix.

AC1 and AC2 map to `RunGenericExport` in `DataExchExportMgt.Codeunit.al`. AC3 maps to four new dispatcher tests in existing codeunit 96243: `Issue372_RecordIds_1033`, `Issue372_RecordIds_1039`, `Issue372_TableView_1033` and `Issue372_TableView_1039`. Each creates its definition, checks the code, parameter, exact received value and localized next step, and immediately counts table 1220 entries filtered on that definition, expecting zero. The English view test also checks a caller with the existing restricted export permission sets and verifies that Customer write access is absent. Existing success, invalid-input and rollback tests remain in that codeunit.

Clarifications 1–4 are applied: two missing IDs are returned together; each next step names only its selector; both cases dispatch in both languages and assert zero entries; omitted/null recordIds preserve the existing fallback. No new objects or permission changes.

Worker-6 verification uses local BC 29 tenant w129-16, with dependency symbols from `bc_dev_get_symbols` and tenant-scoped own builds. The product and tests compile with CodeCop, AppSourceCop and UICop at zero errors and warnings. The repository tool regenerates the is-IS XLF; its sync guard passes. Nine pre-existing informational test diagnostics remain.

Screenshots: n/a (no changed page or action). Licence-path checks: NOT_RUN under the standing rule. No live provider calls. Full-suite verification belongs to paired CI at the PR head; exact SHA, local test counts, MCP responses, cleanup and CI links are recorded in the PR's Current state comment and task evidence.

Searches covered the former combined next step, `NoRecords`, the caller, sibling line-filter refusal, README and Export.Run contract errors. No existing help or external documentation describes this selector-specific refusal, so no documentation website change is needed. English and Icelandic next steps were reread against their AL comments, generated XLF and dispatcher expectations. The lineFilters refusal is unchanged.
