# #312: shared entry completion

| Definition | Successful request | Entry marker |
| --- | --- | --- |
| All mappings belong to one line | Named line, or omitted line | Processed; later named and omitted requests are refused |
| An additional line has no mappings | Named mapped line | Processed |
| Several mappings belong to the selected line | Named line | Processed |
| Several line definitions have mappings | Named line | Unchanged; other selected lines can still run |
| Any definition | Mapping raises an error | Transaction rolls back; the entry remains retryable |

The refusal is `PreconditionFailed` on `entryNo`. The entry and parsed fields remain available. No fields, tables, message types or object IDs are added. The help notes explicitly describe the existing multi-line limitation in English (Locked).

Regression tests are the `Issue312_*` procedures in `DataExch Import Tests ori` (96242); the restricted-role case is `Scenario_AC01_ProcessWithTargetWrite_WritesTargetRows` in 96218 with `mappingLineDef` supplied. MCP checks use fresh synthetic entries and one-row CSV content in 1033 and 1039.

Web Client capture: NOT_RUN (no page changed).
