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

## Verification

On worker-4 tenant `w129-14`, BC 29, own Foundation 28.0.26.0 and Attachments 28.3.5.0 builds:

- Product and test apps: CodeCop, UICop and AppSourceCop, 0 errors and 0 warnings.
- Codeunits 96265 (9 tests) and 96284 (18 tests): 27 passed, 0 failed, 0 skipped in each session language, 1033 and 1039.
- Restricted-role shared-help dispatcher test in 96218: 1 passed, 0 failed, 0 skipped in each language.
- Additional broad conformance run, codeunit 96211: 17/17 English; 15/17 Icelandic. `Description_EveryType_IsOneCallerFacingSentence` and `SelectionDescription_EveryBusinessType_IsOwnSentence` fail their unchanged English-only catalogue assertions in Icelandic. These pre-existing failures are tracked in #318; this PR changes no catalogue text or conformance test.
- MCP: both `Help.Implementation.Get` response chapters contain the five fields and correct types. Both refusals return `RecordNotFound` details; Icelandic catalogue, refusal and nextStep text were read back, while the help descriptions remain English. No business records are needed for these MCP calls.
- Main was merged with both CHANGELOG sections retained; there were no AL conflicts. Unchanged test and MCP evidence carries forward under the standing merge rule.

Full-suite evidence is the paired CI run at the PR head; its status is recorded on the PR. This document does not claim that the pending full suite passed.
