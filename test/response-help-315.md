# CreateFromStaging response help (#315)

| Field | JSON type | Meaning |
| --- | --- | --- |
| tableId | integer | Host record table ID; DocumentAttachment only |
| no | string | Host record number; DocumentAttachment only |
| documentType | string | Document Attachment document type name; DocumentAttachment only |
| lineNo | integer | Host record line for DocumentAttachment; attachment line for IncomingDocument |
| attachmentId | integer | Document Attachment ID; DocumentAttachment only |

The shared response chapter supplies these descriptions to `Help.Implementation.Get` and generated public help. Runtime output is unchanged.

Existing codeunit 96284 contains `Scenario_315_AC01_ResponseHelp_1033` and `Scenario_315_AC01_ResponseHelp_1039`. Each checks the registered response chapter and requests the response chapter through the public dispatcher, asserting field uniqueness, wire types and English target scope. The existing bilingual DocumentAttachment mock scenarios compare all five returned values with the saved attachment. Existing refusal and IncomingDocument cases retain coverage of staging retention and the other target. No new objects, permissions, parameters or provider calls.

Screenshots: n/a (help contract only; no page or action change). Licence-path checks: NOT_RUN (standing ruling).
