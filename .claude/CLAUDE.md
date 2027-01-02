# Extension: Bifrost Attachments

> **Story writers and checkers:** read [docs/big-picture.md](../docs/big-picture.md) first: scope, neighbours, standing design rules with date and source, and what a story in this repository must always state. The cross-app rules are on the portfolio page in the private support repository.

## Prefix
(none - objects use raw names with the mandatory `ori` suffix inside the `Origo.Bifrost.Attachments`
namespace; every object name starts with `Storage` because that is what the module does, not
because it is a brand prefix)

## Namespace
Origo.Bifrost.Attachments (tests: Origo.Bifrost.Attachments.Test)

## Object ID Range
App:   10035135-10035234 - one block, CONFIRMED 20.10.2026 by Gunnar in origo_cloudevents_object_ranges.xlsx
       (sheet Solution Allocations, ex-Tollvis + ex-Halo). It replaces the two former blocks
       10035635-10035684 and 70013500-70013549, which the workbook marks as freed; never use them again.
Tests: 96200-96299 (migrated from 92700-92799 with offset +3500; unchanged by the renumber)

Issue #336 uses test codeunit 96254 `Storage Status Rights 336 ori` and test-only permission set 96254 `Att336 Test ori` (test library execute rights only). Checked against main and open PRs #332/#333; no product object IDs added.

Renumber 20.10.2026 (branch fix/object-renumbering-20261020): every app object was renumbered from
10035135 upwards per object type; names, message-type keys and behaviour are unchanged. Current use:
tables 10035135-10035139, tableextensions 10035135-10035136 (field `Offloaded ori` = 10035135 on both),
pages 10035135-10035140, pageextension 10035135, codeunits 10035135-10035198, enums 10035135-10035137,
enumextensions 10035135-10035142, permission sets 10035135-10035136, permissionsetextension 10035135.
#320 (28.12.2026): table **10035142** `DataExch Entry Line ori` (10035141 was already in use; next free table id 10035143).
Free per type: codeunits 10035210-10035234, tables 10035143+, pages 10035141+, enums 10035139+,
enumextensions 10035143+, permission sets 10035137+.
Message-type enum values (ordinals of Foundation's `Message Type ori`): Storage values 10035135-10035157
(old ordinal - 500, same order, `Help.Storage.Get` = 10035135 ... `Storage.Upload.CommitToRecord` = 10035157);
Data Exchange values 10035158-10035173 (old ordinal - 70013510 + 10035158: `Help.DataExchange.Get` =
10035158 ... `DataExchange.Entry.Get` = 10035163, `DataExchange.Type.Set` = 10035164, ...,
`DataExchange.PaymentExport.Run` = 10035173). Next free message-type ordinal is 10035174. Tests 96211
(conformance), 96274 (build) and 96204 (connector) pin these ordinals. The renumber is a breaking change for any tenant
that has the app installed with the old ids (table data and stored `Message Type ori` ordinals do not
carry over); it was made before the first AppSource release.
Test ids on main include 96200-96218, 96225, 96226, 96274; 96237 is `DataExch Phase2 Tests ori` (#23);
table/codeunit 96240 (Data Exchange test target + mapping) and codeunits 96241-96245 (#24/#25/#26).
Permission-set test ids 96218-96222 and 96227-96234 remain #79.
Register any further block in the workbook before using it - never squeeze objects into a
neighbouring app's range.
Test app: codeunit 96207 `Storage Setup Page Tests`, codeunit 96208
`Storage App Registry Tests` (96208), `Storage Takeover Tests` (96209), `Storage Takeover Probe Tests` (96210); on main through **96213** (`Storage DataExchange Tests`, #51); open PR #45 uses 96211–96212; open PR #52 uses 96214; next free test id **96215**.
`Storage Msg Conformance Tests` (96211), `Storage Error Response Tests` (96212); next free test id **96213**.

Test id 96225: `Storage Integrity 75 Tests ori` — #75 canonical paths and protected writes (worker-9).

Test-only reservation for #82 (2026-10-07): codeunit **96226** `DataExch Refusal82 Tests ori`, owned by worker-9. The approved manual reservation is recorded in `/team-queue/object-reservations/businesscentralal_bc-origo-bifrost-attachments-codeunit-96226.json`; existing 96218/#79, 96225/#75 and 96274/#74 remain with their owners. No product ID was allocated or renumbered.

## App Identity

Story #79 typed test allocations (2026-10-07, worker-5): codeunit **96218** `Storage 79 Perm Tests ori`; test-only permission sets **96218–96222** `Storage79 Test/Setup/Source/Target/Link ori` and **96227–96234** `Storage79 Entry/Column/Def/Field/FldMap/Line/Map/Type ori`. These IDs were manually reserved by the resolved `attachments79-worker5-permission-plan-20261006` decision in the existing 96200–96299 block, then rechecked against main and all eight open PR tips plus shared typed reservations. Permission sets 96223 `Storage79 DxWr ori` and 96224 `Storage79 DxRows ori` (Data Exch. / Data Exch. Field mutation) and 96247 `Storage79 DxDef ori` (definition-table mutation) were instantiated 19.10.2026 for the #150 pipeline-type tests in codeunit 96218; free test permission set ids are 96237-96245 and 96248 upward. Separate owners fence codeunit96225/#75, codeunit96226/#82 and codeunit96274/#74; do not infer free IDs from the older prose above. Central workbook/registry synchronization is not claimed. See `test/permissions-79.md` for exact grants and outstanding verification/access gates.
App:      Bifrost Attachments, id `672df32a-a0c5-4a22-b591-0efa38023e95`, version 28.0.0.4 in source (AL-Go stamps the build number, e.g. 28.0.0.109)
Test app: Bifrost Attachments - Tests, id `7cdb530b-b74b-446b-9ece-80e2b911bfb3`
Publisher: Origo - target Cloud - runtime 17.0 - application 28.0.0.0, platform 28.0.0.0
Display form in prose and captions: **Bifröst viðhengi** (the Icelandic form of the app name;
the app was called *Bifröst Hnitbjörg* before the first release).

## Target BC Version
28.x (application 28.0.0.0, platform 28.0.0.0, runtime 17.0)

## Source Control
Platform: GitHub
Organization: businesscentralal
Repository: bc-origo-bifrost-attachments
Default branch: main
Migration branch: feature/bifrost-hnitbjorg-migration

## Dependencies
- Bifrost Foundation, id `7505e808-6e52-4b96-a328-82573391297a`, publisher Origo, version **28.0.26.0** in `app/app.json` and `test/app.json`. CI builds against the exact core `main` build 1.0.23.1014 (package 28.0.26.1014) with its package pins; before this app's own release the pins go back to the published 28.0.26; the BC application floor remains 28.0.0.0.

At runtime the tenant must also have at least one Business Central external file storage
connector app installed and configured (Azure Blob Storage, Azure File Share or SharePoint).
Those apps own the credentials - this app only stores a registered File Account id.

## Naming Rules
- Every object carries the ` ori` suffix (AppSource mandatory affix) and is at most 30
  characters. Two names had to be abbreviated to fit: `Storage Att. Offload Impl ori` and
  `Storage Att. Restore Impl ori`.
- The brand name "Bifrost" lives in the namespace, the app name, the permission set
  (`BIFROST Attach ori`) and user-facing captions - never as an object-name prefix.
- Icelandic captions use "Bifröst". Any remaining "atburða í skýinu" wording is a Cloud Events
  leftover and must be replaced with Bifröst wording.
- File names follow `<ObjectNameShort>.<ObjectTypeShortPascalCase>.al` with the suffix removed
  (CRS settings in `al.code-workspace`).

## Documentation

Documentation lives in businesscentralal/bifrost (site bifrost.origo.is); no Help/ or docs/
folders in this repo - deviation from the Origo PR gateway check 8 approved by the user
2026-09-06.

- Product docs: https://docs.bifrost.origo.is/en-us/attachments/
- In-product help: https://docs.bifrost.origo.is/en-us/help/attachments/
- Extensibility guide: https://docs.bifrost.origo.is/en-us/documentation/

Context-sensitive help pages are addressed by Docusaurus slug (`attachments-setup`,
`storage-setup`, `storage-card`, `storage-account-lookup`), not by HTML file name. The setup
page slug was renamed from `hnitbjorg-setup` to `attachments-setup`; this repository holds no help markdown.

## Development Standards

This project follows the **Origo BC Development Standards**
(https://github.com/OrigoSoftwareSolutions/bc-dev-standards).

Before writing any AL code, load the relevant skills:
- **`origo-bc-al-coding-standards`** - namespaces, XML docs, naming, formatting, performance,
  enums, Format/Evaluate, events, error handling, JSON, security
- **`origo-bc-test-writer`** - test structure, AAA pattern, coverage checklists, mock patterns
- **`origo-bc-documentation-writer`** - XML doc comments, markdown reference docs, help
  codeunits, sync rules

Agent context for this repository is in [AGENTS.md](../AGENTS.md).

Key rules always in effect:
- Namespace `Origo.Bifrost.Attachments` at the top of every file
- XML documentation on every object and non-local procedure
- Bilingual captions (en-US + is-IS `Comment = 'is-IS=...'`) on all user-facing text
- `SetLoadFields` on all record reads
- `Format(guid, 0, 4)` for GUIDs, `Format(value, 0, 9)` / `Evaluate(var, text, 9)` for
  culture-invariant serialization
- Never use `Format()` / `Evaluate()` on enum values - use `.Names()`, `.Ordinals()`,
  `.AsInteger()`, `.FromInteger()`
- Implementation = code + tests + documentation (domain help codeunit, plus the page in
  businesscentralal/bifrost when user-facing)
- New tables, pages, reports and codeunits must be added to `Storage Full ori`
  (`app/src/Permissions/StorageFull.PermissionSetExt.al`)

## Development Environment
- Two COSMO Alpaca containers, both defined in `app/.vscode/launch.json` (git-ignored, the
  authority for instance ids): `launch: bc28-is` (Icelandic CRONUS IS, with the legacy
  Origo Cloud Events Storage app installed side by side, used for the MCP message-type tests and
  for verifying the data take-over) and `launch: bc28-w1` (W1 CRONUS International Ltd., unit
  tests). Publish and run the unit tests on **both**; select the target with
  `-LaunchConfiguration 'launch: bc28-w1'`.
- Compile locally with alc.exe + CodeCop/UICop/AppSourceCop (symbols in `app/.alpackages`,
  test symbols in `test/.alpackages` including the Bifrost Foundation .app).
- Publish and test without VS Code (pwsh 7, credential from the user-level env vars
  `BC28IS_USER` / `BC28IS_PASSWORD`, never from files):
  `bc-origo-bifrost-core/tools/Publish-BifrostApp.ps1 -AppFile <.app>` and
  `bc-origo-bifrost-core/tools/Run-BifrostTests.ps1`. Both read the instance from
  `app/.vscode/launch.json` - check it matches the MCP server's baseUrl before publishing.
- Command-line alc does not raise AS0011 (mandatory affix); AL-Go CI is the gate, so check the
  ` ori` suffix yourself before pushing.

## Message Type Conventions
- `Storage Msg Type ori` (10035142) extends Foundation's `Message Type ori` enum with 23 values.
  Each value binds `Msg Interface ori` to a `<Name> Impl ori` codeunit that implements
  `ExecuteBifrostTask`. Captions are `Locked = true` - the keys are the public wire contract.
- Keys are `Area.Entity.Verb`: `Help.Storage.Get` is the module directory; the rest are
  `Storage.Account.List`, `Storage.File.{List,Get,Create,Delete,Copy,Move,Exists}`,
  `Storage.Directory.{List,Create,Delete,Exists}`,
  `Storage.Attachment.{Offload,Restore,CreateLinked,CreateForRecord}` and
  `Storage.Upload.{Begin,Append,Commit,Abort,Status,CommitToRecord}`.
- **Help is the contract.** Every `* Impl ori` codeunit implements Foundation's `Msg Contract ori`;
  `Help.Implementation.Get` returns its chapters. Content shared across types is built once in
  `Storage Contract Parts ori` with `Msg Contract Mgt ori`'s builders. There is no markdown help
  (`GetMessageHelpAsMarkdownDocument` left Foundation with core#198); text without a chapter place
  goes in `GetNotes`.
- Every implementation resolves its request through `Storage Request Mgt ori`, which maps
  `storageCode` to a `Storage Setup ori` row and returns the `Storage Connector ori`
  implementation to use.
- **Errors follow Foundation's structured shape** (Foundation #138/#135/#136): read every request
  value with `Storage Request Reader ori` (10035194) and `Storage Request Mgt ori.ReadSetup` /
  `ResolveSetup`, which *collect* problems on the Argument (`AddError` with a `Bifrost Error Code ori`
  code, `parameter`, `received`, `expected`, `nextStep`); then call `Reader.RespondIfErrors` once so
  all problems are answered together. Check data states (session open, attachment offloaded, file
  linked) before the first database write and answer them with `RespondWithError(<code>, ...)`. A
  problem that only shows after a write is raised with `Argument.AddError` + `RaiseCollectedErrors`, so
  the write rolls back and the caller still gets the structured answer. Connector failures go through
  `RespondWithLastError` (code `BusinessCentralError`, user decision 2026-09-28) or are raised. Never
  answer with the plain `RespondWithError(Text)`, hand-built error JSON or a call stack; never let an
  invalid value fall back to a default. Error texts are translatable labels (`is-IS=` comment).
- **Discovery (Foundation #144):** every type except `Help.Storage.Get` implements `Msg Discovery ori`
  on its Impl codeunit and binds it in the enum (`"Msg Discovery ori" = <same codeunit>`):
  `GetKeywords` returns one translatable comma-separated `KeywordsLbl` (English + `is-IS=`),
  `GetSelectionDescription` a `Locked` one-sentence label that tells the type apart from its siblings.
  After changing labels, compile, then rebuild the Icelandic file with
  `bc-origo-bifrost-core/tools/Update-IcelandicXlf.ps1 -TranslationsFolder app/Translations`.
- **Contract chapters:** test 96211 (`Storage Msg Conformance Tests`) enforces the envelope, response,
  errors, effect, metering and related chapters for all 29 types with no allow-list, and keyword
  coverage in English and Icelandic.
- **Metering:** nothing to implement - every value falls back to Foundation's `Default Metering ori`.
  Each successful call is one billable message (`Help.Storage.Get` is exempt), so a chunk may carry up to
  240 MiB (`Storage Request Reader ori.MaxContentBytes`, under the 350 MB OData body limit) and
  `Storage.Upload.Begin` advertises that as `chunkSizeHint`/`maxChunkBytes` (user decision 2026-09-28).
- `Storage Upload Session ori` and `Storage Upload Chunk ori` are blocked from the generic
  `Data.Records.*` message types by `Storage Data Restriction ori` - use the dedicated
  `Storage.Upload.*` types.

## Setup Surface
- `Attachments Setup ori` (10035135) is the app's own setup page and the only place the module is
  configured. It embeds `Storage Conn. Part ori` (10035138) for the storage connections and carries
  the Storage Setup Wizard / File Accounts / Bifrost Storage Setup / Purge Upload Sessions
  actions. It raises no notification and has no `OnOpenPage` trigger.
- **Setup notifications live on Bifröst Foundation's `Setup ori` page only** - never on this app's
  setup page, never on any other page of this app, and their only action is "Start setup wizard".
  This app makes itself known to Foundation through `Attachments Registration ori` (10035191),
  which subscribes to `App Registry ori.OnRegisterApps` and calls the five-parameter `AddApp` with the app id, the
  app name, `Page::"Attachments Setup ori"` and `HttpRequired` = false. The subscriber parameter must be named `Apps` -
  the compiler matches it to the publisher's parameter name (AL0282), so the CodeCop `Temp`
  prefix cannot be applied here. Notifications that are not about setup (business warnings) are
  unaffected by this rule.
- `Setup Ext. ori` (10035135) must stay at exactly one `addlast(Apps)` action plus its
  `addlast(Category_Apps)` actionref - no layout changes, no other group, no notification, no
  `ContextSensitiveHelpPage` override. The shared `Setup ori` page belongs to Bifröst Foundation.
- Purge logic lives in `Storage Upload Purge ori` (10035198), never inline on a page.

## Install and Take-over
- `Storage Install ori` (10035147) registers the ChangeLog guard exception for the attachment
  link table, the assisted setup entry for `Storage Setup Wizard ori`, and the initial-release
  upgrade tag.
- `Storage Takeover ori` (10035145) takes data over from the published
  (permission-tolerant probe via `TryProbeTakeOverPermissions` / `TryRunTakeOverAtInstall`, #8;
  state seam `Storage Takeover State ori` 10035146 — telemetry-only skip, never Foundation Setup ori)
  *Origo Cloud Events Storage* app (`7acf9361-f558-442b-a516-f5e5dd92aecb`) on first install per
  company: `CE Storage Attachment Link` (10075985) -> `Storage Attachment Link ori` (10035135)
  and `Cloud Events Storage Setup` (10075986) -> `Storage Setup ori` (10035137) with
  `DataTransfer`, plus the `Access Control` re-grant from `CE Storage` to `BIFROST Attach ori`.
  The generator `gen_install.py` (DataTransfer copies only) is archived in
  `D:\Git\Private\_bifrost-migration-archive\hnitbjorg\` (not a repo). The FieldExist guards, the
  permission probe, the install/upgrade retry and the telemetry exist only in the codeunit and are
  maintained by hand; keep the generated copy blocks unchanged.
- Transient tables (upload sessions and chunks) are not copied by design.

## Test App Rules
- **The test app uses Bifröst Foundation's public API only.** Bifrost Attachments - Tests is not listed in
  Foundation's `app.json` `internalsVisibleTo` and must never be added back. A test that needs a
  message type executed runs it through the public `Dispatcher ori` (`Execute` for a lightweight
  dispatch, `EnqueueAndProcess` when the persisted queue row is needed); the dispatcher marks the
  call licensed itself, so the internal `SetLicensed` is never needed. An Impl may still be called
  directly on a temporary `Message Argument ori` when that Impl does not call `AssertIsLicensed`.

## Testing Through the MCP Server
- `invoke_message_type` / `get_message_type_help` / `get_records` / `set_records` on the
  `origo-bc-bc28-is` server reach this app through Foundation's route `origo/bifrost/v1.0`.
  Keep calls **serial** - parallel bursts crash the server.
- Test data uses the `BIFT-<letter>` prefix in CRONUS IS; never delete existing master data.
- The ChangeLog Write Guard must be set to *Open* in the BC UI before data-heavy generic
  `Data.Records.Set` runs, and restored afterwards.
- The test app exercises the whole pipeline without a live storage account through the `Mock`
  value that `Storage Type Test` (96200) adds to `Storage Type ori`.
- Full message-type test reports live in
  `test/reports/Bifrost_Attachments_MessageType_TestReport_<date>.md` (internal, not published).
  The generator `make_report.py` and the type list `hnitbjorg_types.txt` are archived in
  `D:\Git\Private\_bifrost-migration-archive\hnitbjorg\`. The open defect list from the last
  run is in that report's "Defects and observations" section - fix from there.

#211 test reservation (2026-11-10, renumbered from 96279 after #210 and from 96280 after #214): codeunit **96281** `DataExch Def Del211 Tests ori` (DataExchange.Definition.Delete disabled).

#197 test helper reservation (2026-11-04): codeunit **96278** `DataExch Type Switch Sim ori`; 96275 remains reserved to #192 staging. See the shared typed object reservation.

#244 (26.11.2026, worker-36): message-type ordinals **10035176** `Storage.File.CreateFromStaging` and **10035177** `Storage.Attachment.CreateFromStaging` (next free ordinal 10035178); codeunits **10035201** `Storage File CreateFromStg ori` and **10035204** `Storage Att. CreateFromStg ori`; test codeunit **96284** `Storage FromStaging 244 ori`. Conformance 96211 now counts 43 types (33 app ordinals), Direction130 20 storage writes.

#266 (08.12.2026, worker-7): codeunit **10035205** `Storage App Status Subscr ori`; test codeunit **96286** `Storage App Status 266 ori`. Foundation floor 28.0.22.0; reports local storage readiness to Help.Apps.Get.

#238 (11.12.2026, worker-37): message-type ordinal **10035178** `Storage.Attachment.ListForRecord` (next free ordinal 10035179); enum **10035138** `Storage Capture Kind ori`, table **10035140** `Storage Attach. Meta ori`, codeunit **10035206** `Storage Att. ListForRecord ori`. Test codeunit **96287** `Storage ListForRecord 238 ori`; test permission sets **96287-96291** (`Storage238 List/NoDA/Test/NoUsr/Deny ori`). Conformance 96211 counts 44 types (34 app ordinals).

#278 (14.12.2026, Reginn worker-6): test codeunit **96289** `DataExch Staging 278 Tests ori`; no new product objects. 96288 belongs to #277/PR #279.

Test-only story #277 allocation (14.12.2026, worker-8): codeunit **96288** `Storage Upload 277 Tests ori`, checked against main and the open PR list (none). This is a codeunit; permission set 96288 remains #238.

#276 (14.12.2026, Reginn worker-6, PR #281 amendment): test codeunit **96291** `DataExch Entry Owner276 ori` (renumbered from 96289, which belongs to #278/PR #280); helper codeunit **96290** `DataExch Caller Seam276 ori` is unchanged. Both are within 96200–96299; permission set IDs are allocated separately by object type.
#282 (14.12.2026, worker-8): interface `Storage Listing ori` (no numeric object ID); test codeunits **96293, 96294, 96292** (`Storage List 282 Tests ori`, `Storage External 282 ori`, `Storage Chain 282 ori`); test storage enum value **96290** `External 282`. No cap when maxEntries is omitted.

#282 merge repair (14.12.2026, worker-8): codeunits 96290/96291 are owned by merged #276. Story #282 moves its list tests and external connector to 96293/96294; chain helper 96292 and enum value 96290 stay. Manual fallback used because the object-ID MCP tool is unavailable; checked all test AL declarations and the only open PR (#285), and exact reservation paths 96293/96294 were absent.

#303 (22.12.2026, Óinn worker-36): test codeunit **96299** `DataExch Line Filter 303 ori`; test permission set **96292** `Att303 TblFilter ori` (codeunit 96292 belongs to #282). No new product objects.

#302 (23.12.2026, Nár worker-26): codeunit **10035207** `DataExch Json Writer ori` (next free codeunit 10035208); test codeunit **96273** `DataExch Json Writer 302 ori`; test permission set **96293** `Att302 CompInfo ori` (codeunit 96293 belongs to #282).

#304 (23.12.2026, Óinn worker-36): codeunit **10035208** `DataExch Csv Writer ori` (next free codeunit 10035209); test codeunit **96272** `DataExch Csv Writer 304 ori`. It maps further lines with `MapFurtherLine` of 10035207.

#305 (23.12.2026, Nýráðr worker-27): codeunit **10035209** `DataExch Xml Writer ori` (next free codeunit 10035210); test codeunit **96271** `DataExch Xml Writer 305 ori`. It maps further lines with `MapFurtherLine` of 10035207 and writes columns as Base Application codeunit 1283 does; keep that output the same.

#321 (27.12.2026, Óinn worker-36): test codeunit **96277** `Storage Guard Rights 321 ori`; test permission set **96297** `Att321 Reader ori` (codeunit 96297 is a different object). No new product objects. A codeunit with automatic subscribers on Foundation's `Message Argument ori` needs `InherentPermissions = X` and `InherentEntitlements = X`, because the events run in the session of the calling user.

#330 (28.12.2026, Veggr worker-39): test codeunit **96253** `Storage Mock Missing 330 ori` (96252 belongs to #329/PR #331). No new product objects.

#301 (30.12.2026, Alvíss worker-4): event enum extension 10035143 (values 10035143/10035144), codeunits 10035210–10035212, settings table 10035143 and page 10035141. Tests: codeunits 96220–96223, receipt table 96220, permission set 96298. Next free product codeunit 10035213, table 10035144, page 10035142, enum extension 10035144.

#348 (31.12.2026, Dvalinn worker-1): test codeunit **96232** `Storage Copy 348 Tests ori` and test permission set **96238** `Att348 Native ori`. Checked against current main and open PRs #350/#352; #352 keeps codeunit 96231. No new product objects.

#349 (01.01.2027, Álfr worker-46): test codeunit **96233** `Storage Copy 349 Tests ori` and test permission set **96239** `Att349 Native ori`. No open PRs to check against. No new product objects.

#355 (01.01.2027, Ái worker-40): test codeunit **96234** `Storage Read Rights 355 ori` and test permission set **96240** `Att355 Native ori`. No new product objects.

#369 (02.01.2027, Reginn worker-6): test permission set **96241** `Att369 Batch ori`, without template read rights. Checked main e5e8bc7 and open PRs #363, #365 and #374; codeunit 96241 is a separate object type. No new product objects.
