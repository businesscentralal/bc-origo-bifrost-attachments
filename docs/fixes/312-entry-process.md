# #312: shared entry completion

| Definition | Successful request | Entry marker |
| --- | --- | --- |
| All mappings belong to one line | Named line, or omitted line | Processed; later named and omitted requests are refused |
| An additional line has no mappings | Named mapped line | Processed |
| Several mappings belong to the selected line | Named line | Processed |
| Several line definitions have mappings | Named line | The line is recorded (#320): it is refused afterwards, other lines can still run, and the entry is marked processed when the last one completes |
| Any definition | Mapping raises an error | Transaction rolls back; the entry remains retryable |

The refusal is `PreconditionFailed` on `entryNo`. The entry and parsed fields remain available. #312 added no fields, tables, message types or object IDs. #320 replaced the multi-line limitation with the per-line rule: table 10035142 `DataExch Entry Line ori` records completed lines, the refusals for a completed or partly processed entry are `PreconditionFailed` on `mappingLineDef`, and the next step names the remaining lines.

Regression tests are the `Issue312_*` procedures in `DataExch Import Tests ori` (96242); the restricted-role case is `Scenario_AC01_ProcessWithTargetWrite_WritesTargetRows` in 96218 with `mappingLineDef` supplied. MCP checks use fresh synthetic entries and one-row CSV content in 1033 and 1039.

Web Client capture: NOT_RUN (no page changed).
