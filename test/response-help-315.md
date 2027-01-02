# CreateFromStaging response help (#315)

| Field | JSON type | Meaning |
| --- | --- | --- |
| incomingDocumentEntryNo (#371) | integer | The Incoming Document the attachment belongs to; IncomingDocument only |
| tableId | integer | Host record table ID; DocumentAttachment only |
| no | string | Host record number; DocumentAttachment only |
| documentType | string | Document Attachment document type name; DocumentAttachment only |
| lineNo | integer | Host record line for DocumentAttachment; attachment line for IncomingDocument |
| attachmentId | integer | Document Attachment ID; DocumentAttachment only |

The shared response chapter supplies these descriptions to `Help.Implementation.Get` and generated public help. Runtime output is unchanged.

Existing codeunit 96284 contains `Scenario_315_AC01_ResponseHelp_1033` and `Scenario_315_AC01_ResponseHelp_1039`. Each checks the registered response chapter and requests the response chapter through the public dispatcher, asserting field uniqueness, wire types and English target scope. The existing bilingual DocumentAttachment mock scenarios compare all five returned values with the saved attachment. Existing refusal and IncomingDocument cases retain coverage of staging retention and the other target. No new objects, permissions, parameters or provider calls.

Screenshots: n/a (help contract only; no page or action change). Licence-path checks: NOT_RUN (standing ruling).

## Incoming Document response help (#371)

Seven named `Scenario_AC01_Issue371_` through `Scenario_AC07_Issue371_` tests in codeunit 96284 check the field once as `integer` with the same English description in 1033 and 1039, directly and through `Help.Implementation.Get`; compare every successful answer key with the response chapter for both targets; compare the returned entry number with the saved attachment or the explicitly requested existing Incoming Document; and assert that DocumentAttachment answers omit it. All runtime calls use public dispatch with Mock storage and remove their fixtures.

MCP verification requests only the response chapter in 1033 and 1039 and records the requested LCID, translated row description and field together. No business data or provider calls are needed.

The unchanged codeunit 96265 is a regression check. Its `AppOrdinals()` range ends at 10035173 and omits CreateFromStaging (10035177); widening that range is a separate issue under clarification 1.

## Verification

On worker-4 tenant `w129-14`, BC 29, own Foundation 28.0.26.0 and Attachments 28.3.5.0 builds:

- Product and test apps: CodeCop, UICop and AppSourceCop, 0 errors and 0 warnings.
- Codeunits 96265 (9 tests) and 96284 (18 tests): 27 passed, 0 failed, 0 skipped in each session language, 1033 and 1039.
- Restricted-role shared-help dispatcher test in 96218: 1 passed, 0 failed, 0 skipped in each language.
- Additional broad conformance run, codeunit 96211: 17/17 English; 15/17 Icelandic. `Description_EveryType_IsOneCallerFacingSentence` and `SelectionDescription_EveryBusinessType_IsOwnSentence` fail their unchanged English-only catalogue assertions in Icelandic. These pre-existing failures are tracked in #318; this PR changes no catalogue text or conformance test.
- MCP: both `Help.Implementation.Get` response chapters contain the five fields and correct types. Both refusals return `RecordNotFound` details; Icelandic catalogue, refusal and nextStep text were read back, while the help descriptions remain English. No business records are needed for these MCP calls.
- Main was merged with both CHANGELOG sections retained; there were no AL conflicts. Unchanged test and MCP evidence carries forward under the standing merge rule.

Full-suite evidence is the paired CI run at the PR head; its status is recorded on the PR. This document does not claim that the pending full suite passed.
