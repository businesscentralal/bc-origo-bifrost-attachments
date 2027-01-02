# Changelog

All notable changes to Bifrost Attachments are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this app uses
Business Central release versioning (`major.minor.build.revision`).

## [Unreleased] — #369

### Fixed
- `DataExchange.PaymentExport.Run` points to `journalTemplate` when the template does not exist and the caller can read templates. A missing batch in an existing template, or a caller without template read permission, keeps the existing `journalBatch` refusal. No export entry is created.
- The refusal guidance is available in English and Icelandic; the English errors help distinguishes template and batch misses. Regression tests extend codeunits 96243 and 96218. New test permission set: **96241** `Att369 Batch ori`; no new product objects.
## [Unreleased] — #370

### Fixed
- The Icelandic description of `Storage.Attachment.ListForRecord` and the tooltip of the attachment system ID on the attachment metadata table say "viðhengi" instead of "fylgiskjöl", so a catalogue search for "viðhengi" in Icelandic finds the type. Tests added to existing codeunit 96211; no new object IDs.

## [Unreleased] — #372, #373

### Fixed
- `DataExchange.Export.Run` identifies `recordIds` when none of the supplied SystemIds exists and returns the requested IDs in `received`. Empty `tableView` selections keep their existing parameter and received value. Both refusals give selector-specific guidance in English and Icelandic and create no Data Exch. entry.
- Four dispatcher regression tests in existing codeunit 96243. No new object IDs.
- CSV writing codeunit 10035208 writes MS-DOS as code page 850, including all twenty Icelandic letters. Values and custom separators with unsupported letters are refused before file delivery, including a bad letter after valid rows.
- Export help and README name code page 850 and explain that Business Central imports MS-DOS with a different table; use UTF-8 when Business Central will read the file again. Import and standard writers are unchanged.
- Existing test codeunit 96272 compares fixed raw bytes and covers separators and rollback. No new object IDs.

## [Unreleased] — #368

- `DataExchange.Export.Run` treats empty or null `tableId`/`tableName`, and `tableId` 0, as left out. With no other record source it returns `MissingParameter` on `tableId`; previously it answered `Success` and could export the whole mapping table. An empty table ID now falls through to `tableName`, and `recordIds: null` no longer bypasses the missing-source refusal.
- Invalid source formats keep their existing refusals, including empty `recordIds` strings and arrays. `tableView` with the key `recordIds` remains invalid even when its value is null. Regression tests extend existing codeunits 96243 and 96226; no new object IDs.

## [Unreleased] — #361

### Fixed
- The first `Storage.Attachment.CreateLinked` help example no longer returns `requestedDataExchangeType`, `appliedDataExchangeType` or `dataExchangeType` when its request supplies no type. The request and `processed: false` stay unchanged, as do the response chapter, notes and runtime behavior.
- Regression tests in existing codeunit 96265 check the example and compare its data keys with a minimal request on Mock storage. No new object IDs.
## [Unreleased] — #360

### Fixed
- Negative `declaredSize`, `skip` and `incomingDocumentEntryNo` values now explain how to correct the number in `nextStep`. `Storage.Upload.CommitToRecord` also explains the supported attachment targets when `target` is invalid. The guidance follows the requested English or Icelandic language; existing error codes, texts and values are unchanged.
- Invalid upload requests still create no session or attachment, and a refused commit leaves its session open. Regression coverage extends test codeunit 96212; no new object IDs.
## [Unreleased] — #359

- `Storage.Attachment.CreateForRecord` now returns the same structured missing-path and provider-failure answers as `Storage.File.Get`, with the caller's path and a next step. Refused reads create no attachment, storage link or capture details. Existing empty files keep their previous answer.
- The English error contract lists the missing-path and provider-failure entries shared with `Storage.Attachment.CreateLinked`. Restore is unchanged. Extended test codeunit 96253; no new objects.
## [Unreleased] — #362

- `Storage.Attachment.CreateLinked` and `Storage.Upload.CommitToRecord` with target `IncomingDocument` now refuse an unknown non-empty `vendorNo` with `RecordNotFound`, the received number and an actionable next step before creating or changing a document, attachment or link. The stored file is untouched; a refused upload remains Open with its chunks and can be retried with a correct vendor. This also applies when `incomingDocumentEntryNo` identifies an existing document.
- A caller without read permission on Vendor now receives `PermissionDenied` on non-empty `vendorNo` before anything is written. No Vendor permission was added to the app permission sets. Omitted or empty vendor numbers require no Vendor access, blocked vendors remain accepted, overlength numbers remain invalid, and target `DocumentAttachment` continues to ignore `vendorNo`.
- Both message types document vendor existence and permission refusals in their English help chapters. Regression tests extend codeunits 96237 and 96218; no new object IDs.

## [Unreleased] — #357, #358

### Fixed
- `Storage.Upload.Append` refuses a `sequence` below 1 with `InvalidParameter` and stores nothing. Before, chunk 0 was accepted and could be committed, and negative numbers failed only at commit. A caller that numbers chunks from 0 must number them from 1.
- `DataExchange.Export.Run` answers `InvalidParameterFormat` on `recordIds` when it is not an array (or is an empty one), instead of a .NET conversion error.
- No new objects.

## [Unreleased] — #355

### Fixed
- A user who may open an attachment in Business Central can read its content also when the file is in external storage, without a Bifröst permission set. Before, such a read failed with a permission error on the storage attachment link. The storage tables and storage message types stay closed to that user.
- If the file cannot be read for such a user, one general message is shown, without the storage path, the connection or the provider's text. Users with read permission on the storage setup still see the detailed error.
- Test codeunit 96234 and test permission set 96240. No new product objects.

## [Unreleased] — #349

### Fixed
- The capture details of an attachment (kind, caption, when it was captured, who sent it and its size) now follow it when Business Central copies the attachment: when a purchase or sales document is posted, when a quote or blanket order becomes an order or invoice, and when a customer is renamed. This applies to attachments on the document and on its lines, whether or not the file was moved to storage. Before, the details were deleted together with the first attachment.
- Each copy has its own details. Deleting one attachment deletes only its own. This also works for Business Central users without storage rights; reading or creating the details directly still requires storage rights.
- If Business Central has several possible first attachments with different details, the copy gets none, posting continues and the app writes a log entry.
- Details that were lost at posting before this version cannot be recovered. The upgrade does not add details to copies that already exist.
- Internal field 7 `Attachment ID` and its index on table 10035140, filled at upgrade for existing details. Test codeunit 96233 and test permission set 96239. No new product objects.

## [Unreleased] — #348

### Fixed
- Offloaded document attachments keep their content, size and storage links when Business Central posts, converts or copies documents, or renames a customer. Each copy has its own link to the shared file. Restore and deletion preserve the file until its last attachment link is removed, and never delete pre-existing storage files. Mock posting and deletion no longer perform database writes inside a TryFunction.
- Earlier versions could delete the stored file when posting purchase or sales invoices and credit memos, receiving and invoicing purchase orders, converting quotes, or renaming records. The app cannot recover files already deleted. Capture details are tracked separately in #349.
- Automatic link and capture-detail cleanup also works for Business Central users without storage rights. Deleting the last attachment without those rights preserves the file and writes a log entry. Direct storage operations still require storage rights. Ambiguous copies proceed without selecting a file and preserve the possible source files.
- The catalogue and selection descriptions of `Storage.Attachment.Restore` say, in English and Icelandic, that a file created by Bifröst is deleted only when no other attachment uses it.
- Internal field 12 `Attachment ID` and its index on table 10035135 are backfilled for existing links. Test codeunit 96232 and test permission set 96238. No new product objects.
## [Unreleased] — #351

### Changed
- The Attachments setup wizard no longer asks for HTTP client requests: this app makes no HTTP calls itself. It has two steps, the introduction and the storage connections, with actions that open Storage Setup Wizard and Bifrost Storage Setup. The texts say that the storage connector is a separate app that may need Allow HttpClient Requests. The wizard changes no HTTP setting and no existing connection.
- The Setup Wizard tooltip on Attachments Setup says what the Bifrost setup wizard does now. New installations get a new description in Assisted Setup; existing entries keep theirs.
- No new product objects. Tests: codeunit 96231 `Storage Wizard 351 Tests ori`.

## [Unreleased] — #345

### Added
- The effect chapter of `Storage.Attachment.CreateLinked`, `Storage.Upload.CommitToRecord`, `Storage.Attachment.CreateFromStaging`, `DataExchange.PaymentExport.Run`, `DataExchange.Entry.Process`, `DataExchange.Export.Run` and `Storage.File.Move` has `commits: true`: the type can commit even when it is called with Omit Commit. Orchestrator will refuse these seven in a commit group (orchestrator#632), also for calls that would not have committed. No other type has the key, and no behaviour changes.

### Changed
- Effect texts (English) of those seven types say when they commit; `DataExchange.Import.Run` and `Storage.Upload.CommitToDataExchange` say that a codeunit on the definition that commits by itself cannot be rolled back.

## [Unreleased] — #346

### Fixed
- Moving a file that backs an attachment in external storage keeps the attachment at the new location even if a File Arrived listener fails. The successful linked move commits before listeners run, also saving any earlier work in the caller's transaction. A successful answer includes `eventError` when an isolated listener fails.
- An unlinked move with no open write transaction now returns Success with `eventError` when a File Arrived listener fails. Inside the caller's write transaction, the listener error still reaches the caller. Unlinked moves add no commit.
- Added mock regression tests in codeunit 96230; no new product objects.

## [Unreleased] — #341

### Added
- Regression coverage for deleting an independent Data Exchange entry while another import holds uncommitted writes, and for restoring the entry, parsed fields and both Bifröst markers after a failed delete. The lock correction is delivered by Orchestrator #616 / PR #618; Attachments product behavior is unchanged.
- Test codeunits 96255, 96257 and 96259; test permission set 96299. Incoming-document refusal fixtures choose their own unused keys so unrelated auto-number sequence state cannot prevent those checks.

## [Unreleased] — #342

### Fixed
- A failed later processing of an imported file can start its failure playbook, while the entry stays available for another attempt. Calls within a larger transaction leave failure handling to that transaction. Partly processed files now report PartlyProcessed until all mapped lines are complete. Caller answers are preserved.
- Changelog entries absent from the published 28.3.4 tag are listed under 28.3.5.0. No new product objects; test codeunits 96260, 96269 and 96270.

## [Unreleased] — #301

### Added
- Foundation File Arrived and Data Exchange Import Finished events, without an Orchestrator dependency. All eleven storage writers report completed writes; imports report final Imported, Processed or Failed outcomes. Metadata never includes file contents or access addresses.
- Per-line folder, subfolder and file name filter settings (a Business Central filter such as `*.csv|*.txt`) with matching page/interface rights, local own-user samples, asynchronous-only handling and English/Icelandic texts. Reporting preserves existing transactions; external files survive a later rollback.
- Product objects: enum extension 10035143 (event values 10035143–10035144), codeunits 10035210–10035212, table 10035143 and page 10035141. Tests: codeunits 96220–96223, table 96220 and permission set 96298.

## [Unreleased] — #338

### Fixed
- A Bank Statement Import definition is still refused, but the next step (`DataExchange.Import.Run`, `Storage.Upload.CommitToDataExchange`, `DataExchange.Entry.Process`) now says to load the bank statement file on the bank account reconciliation in the Web Client, or through a bank connection. The help says the same.

## [Unreleased] — #320

### Fixed
- `DataExchange.Entry.Process` no longer writes the same records twice when a definition has several mapped line definitions. Each completed line is recorded: sending it again is refused, a call without `mappingLineDef` after a partial run is refused, and the next step names the lines that remain. The entry is marked processed when no mapped line remains. A blank `mappingLineDef` counts as omitted. `mappingLineDef` is refused while another mapped line definition has no code.
- A line run before this upgrade was not recorded, so it can run once more.
- New internal table 10035142 `DataExch Entry Line ori`, removed with the entry by `DataExchange.Entry.Delete` and by retention. No upgrade code.

## [Unreleased] — #336

### Fixed
- `Help.Apps.Get` succeeds with Foundation's Read and Full roles, including when asking about Foundation. When Storage Setup cannot be read, Attachments reports not ready and translated administrator guidance, without guessing setup steps or linking to an action. Readable setup answers are unchanged. No new product object IDs or table permissions.
- Tests: codeunit 96254 `Storage Status Rights 336 ori` and test-only permission set 96254 `Att336 Test ori`.

## [Unreleased] — #334

### Changed
- The refusal to delete a storage connection, or to change its code, while attachments keep their content in it no longer names a message type, which a person cannot run from the Storage Setup page. It gives the number of attachments and says to restore or delete them first, and that an approved assistant can restore them. No new object IDs.

## [Unreleased] — #317

### Fixed
- `Storage.Attachment.CreateForRecord`, `Storage.Upload.CommitToRecord` and `Storage.Attachment.CreateFromStaging` (target DocumentAttachment) refuse content that is not a readable image under an image file name with `InvalidParameterFormat`, naming the parameter and a next step, instead of the raw platform error. Nothing is written; the upload session stays open and the staging row is kept. The extensions are those for which the platform import loads the content (png, jpg, jpeg, gif, bmp, tif, tiff, ico, wmf, emf and their other image aliases such as jfif and dib; webp only on Business Central 28, where the import refuses it). Requests that succeed today are unchanged.
- Tests (test app): codeunit 96296 `Storage Image Content 317 ori`.

## [Unreleased] — #329

### Fixed
- A storage connection that attachments keep their content in cannot be deleted, and its code cannot be changed. The message gives the number of attachments and says to restore or delete them first; for a disabled connection it also says to enable it. Before, one ordinary confirmation deleted the connection, and on a Mock connection the content too.
- An attachment link whose connection no longer exists no longer stops `Storage.File.Create`, `Copy`, `Move`, `Delete` and `Storage.Directory.Delete` on other connections. A Mock connection skips such links. Another connection refuses a write, delete, move or link with `PreconditionFailed` and a `nextStep` only when the full path of the file equals the link path or ends with `/` plus it, because the file can then be the only copy of the attachment.
- No new product object IDs. Tests (test app): codeunit 96252 `Storage Orphan Links 329 ori` and permission set 96252 `Att329 SetupOnly ori`.
## [Unreleased] — #330

- On a Mock connection, `Storage.File.Delete`, `Storage.File.Copy` and `Storage.Directory.Delete` of a file or folder that does not exist now give the same `RecordNotFound` answer as `Storage.File.Get`, in English and Icelandic, instead of an untranslated `BusinessCentralError` about an internal table.
- `Storage.File.Move` answers a missing source with `RecordNotFound` on `sourcePath` for every storage type, before any attachment link changes. This costs one more read-only call to the provider per move. An error raised by the provider during the move still rolls everything back.
- The errors and notes chapters of `Storage.File.Move` name this refusal.
- Tests (test app): codeunit 96253 `Storage Mock Missing 330 ori`; the platform fake 96239 can reject the existence check of one path. No new product object IDs.

## [Unreleased] — #321

### Fixed
- A user without any permission set of this app can use the generic `Data.Records.*` types on other tables again. Foundation raises the data guard events in the caller's session, and codeunit 10035195 `Storage Data Restriction ori` needed an execute right that user does not have, so the whole call failed. The codeunit now has `InherentPermissions = X` and `InherentEntitlements = X`. Permission sets do not change, and the same tables and fields are refused as before.
- Tests (test app): codeunit 96277 `Storage Guard Rights 321 ori` and permission set 96297 `Att321 Reader ori`. One test fails when a codeunit of this app with an automatic subscriber on `Message Argument ori` lacks the two properties.
## [Unreleased] — #314

- Storage operations and the Data Exchange definition/type/entry lists check effective table permissions at the public dispatcher boundary. A missing right returns `PermissionDenied` with an actionable `nextStep` before reading or changing data. Callers that matched the former platform `BusinessCentralError` for missing Storage Setup read must handle `PermissionDenied` instead.
- Upload.Begin checks setup read only when `storageCode` is given; Upload.Commit checks it after own-session and ready-state validation. Open upload operations and `IsEnabled` stay as designed. Restore also checks link write before delegation. The errors chapters name these refusals.

### Added
- Test codeunit 96251 `Storage Permission 314 ori`: one named dispatcher test per guarded type, eight separate Data Exchange table omissions, restored-right retries, unchanged fixture and byte checks, open upload and unknown-id cases, and read/write refusals in 1033 and 1039.
- Test permission set 96251 `Storage314 NoSet ori` isolates Storage Setup read without changing shipped permission sets.
## [Unreleased] — #318

- Tests: storage tests that expected English text now check the message in English (1033) and Icelandic (1039).
- The Icelandic selection text of `Storage.Attachment.Restore` is shortened to fit the 200-character limit.

## [Unreleased] — #316, #315

### Fixed
- `DataExchange.Definition.Import` refuses a definition column that lacks a value Business Central requires at insert (Data Formatting Culture, Data Format or Length) with `InvalidParameter`, one error per column, naming the column (definition code/line definition code/column number) and the attribute to set. Before, the answer was the raw `BusinessCentralError` without `parameter` and `nextStep`. Nothing is installed and an uploadId is not consumed. Import never supplies a default. No new object IDs.
- `Storage.Attachment.CreateFromStaging` response help now describes `tableId`, `no`, `documentType`, `lineNo` and `attachmentId`, including which fields apply only to DocumentAttachment and the meaning of `lineNo` for each target. Both locales return the English chapter. No new object IDs or runtime changes.
## [Unreleased] — #312

- `DataExchange.Entry.Process` marks a successful named-line run processed when all mappings belong to that line, preventing duplicate rows on retries with or without `mappingLineDef`. Extra unmapped lines and several mappings on the same line do not prevent completion. Mapping failures still roll back and remain retryable.
- The English help notes explain the existing partial-processing limitation when several line definitions have mappings. No new object IDs.
- Permission regression tests recognize platform denials in both English and Icelandic while retaining the permission and unchanged-data checks. Local BC 29 fixtures use their own purchase-invoice number series and explicitly allow the base page instruction helper in the existing UI test plumbing role.

## [Unreleased] — #313

### Fixed
- `Storage.Attachment.CreateForRecord` refuses a JSON object or array in `storageCode`, `path`, `contentBase64` or `content` with `InvalidParameterFormat` on that parameter, one error per wrong parameter, and creates nothing. Before, such a value was ignored when another content source was valid, so the attachment was stored in the database without a warning. Omitted, null and empty values still count as not sent. The help says so. No new object IDs.

## [Unreleased] — #289

### Changed
- Attachments setup is under Setup in the Bifröst page menu bar.
- Page extension `Bifrost Ext. ori` (10035136) adds `actionref(AttachmentsSetup_Promoted)` for the existing `AttachmentsSetup` action to Foundation's `Category_Setup` group (core#1878). No action renamed or removed; caption, visibility and permissions unchanged. No new app object IDs.
- Tests (test app): codeunit 96276 `Storage Setup Menu 289 ori` (TestPage permission cases Full, Read, page-only, run with lowered permissions, same result before and after) and permission set 96296 `Att289 Plumbing ori`.
- The Foundation dependency floor is 28.0.26.0 in the product and test apps (first version with core#1878).
- CI builds against the exact Foundation package 28.0.26.1014 (core `main` build `1.0.23.1014`, source `6d0734b`, CI/CD run 51797103294) instead of release 28.0.22. `.AL-Go/settings.json` probes it with `release_status` `latestBuild`, and the AppSource gate (`tools/appsource_gate.py`, `tools/stage_foundation_inputs.py`) approves exactly that package; every other package is refused. Before this app's own release the pins go back to the published Foundation 28.0.26.

## [Unreleased] — #310

### Changed
- The Icelandic caption of the action **Storage Setup Wizard** on the Attachments setup page is "Uppsetningarleiðsögn geymslu", the same word for a setup wizard as in the other Bifröst apps. The tooltip of the action and the finish step of the wizard follow. English texts do not change.

## [Unreleased] — #305

### Added
- Writing codeunit 10035209 `DataExch Xml Writer ori`: one XML file of `DataExchange.Export.Run` can hold several headers, each with only its own lines. The definition links the lines to their header with Parent Code and with Target Table ID and Target Field ID on the key's field mapping; composite keys work. It is opt-in: definitions with codeunit 1283 keep their writer and their file.
- With that writer `DataExchange.Export.Run` refuses a definition it cannot write (`PreconditionFailed` on `dataExchDefCode`, all problems together), and a selected line without a selected header or two selected headers with the same key (`PreconditionFailed` on `lineFilters`), before any write. Lines that have no place in the file fail the call; codeunit 1283 leaves them out.
- `DataExchange.Definition.Get` returns `parentCode` on line definitions, and `targetTableId` and `targetFieldId` on field mappings; blank or 0 when unset.
- New test codeunit 96271 `DataExch Xml Writer 305 ori`.

### Changed
- `lineFilters` and the header checks of #303 also apply to codeunit 10035209, where the header of linked lines may select several records; the refusal for other writers names the four codeunits.

## [Unreleased] — #304

### Added
- Writing codeunit 10035208 `DataExch Csv Writer ori`: a Generic Export definition with File Type Variable Text can produce a CSV file with `DataExchange.Export.Run` that follows File Encoding, Column Separator and Line Separator, doubles quotes, and writes the other Header, Detail and Footer line definitions as well as the one that is run. UTF-8 and UTF-16 have no byte order mark.
- `DataExchange.Export.Run` refuses a definition the CSV writer cannot write with `PreconditionFailed` on `dataExchDefCode` before any write: another File Type, a missing or unusable Column Separator, a column number outside the Column Count, and a further line definition without a mapping. A value or separator with a letter that WINDOWS or MS-DOS cannot hold fails with `BusinessCentralError` and rolls back.
- New test codeunit 96272 `DataExch Csv Writer 304 ori`.

### Changed
- `lineFilters` and the header checks of #303 also apply to codeunit 10035208; the refusal for other writers names the three codeunits.
- For File Type Variable Text, the refusal of a definition without a writer and the refusal of an XMLport that needs an interactive client name codeunit 10035208 in `nextStep`. For File Type Json the second one names codeunit 10035207.
- The help tells that codeunit 1276 with XMLport 1230 runs in the background, and what its file lacks. Existing definitions keep their writer and their file.

## [Unreleased] — #302

### Added
- Writing codeunit 10035207 `DataExch Json Writer ori`: a Generic Export definition with File Type Json can produce a JSON file with `DataExchange.Export.Run`. The Path of a column gives the property, the list and the nested objects; numbers, Booleans and dates do not depend on the language; the file is UTF-8 without a byte order mark.
- `DataExchange.Export.Run` refuses a definition the JSON writer cannot write with `PreconditionFailed` on `dataExchDefCode` before any write: another File Type, a column without a name, a Path containing `[` or `@`, columns of one list with different parent paths, one name used twice in the same place, and a further line definition without a mapping. A Decimal or Boolean value that cannot be read fails with `BusinessCentralError` and rolls back.
- New test codeunit 96273 `DataExch Json Writer 302 ori` and test permission set 96293 `Att302 CompInfo ori`.

### Changed
- `lineFilters` and the header checks of #303 also apply to codeunit 10035207; the refusal for other writers names both codeunits.
- The refusal of a Json definition without a writer names codeunit 10035207 in `nextStep`.

## [Unreleased] — #303

### Added
- `DataExchange.Export.Run` accepts optional `lineFilters`, an array of `{"lineDef": "...", "tableView": "..."}`: a filter for each other line definition that writing codeunit 1283 `Export Generic XML` writes, so the header of an XML file is the selected record. Every problem names parameter `lineFilters` and is refused before any write; other writers refuse the parameter with `PreconditionFailed`. The filters are kept in table 1233 `Data Exch. Table Filter` during the export only, so a call with `lineFilters` needs write permission to that table. Requests without `lineFilters` to other writers are unchanged. New test codeunit 96299 `DataExch Line Filter 303 ori` and test permission set 96292 `Att303 TblFilter ori`. No new product object IDs.

### Changed
- `DataExchange.Export.Run` with writing codeunit 1283 refuses, instead of answering Success with the wrong record: a header or footer line definition on another table that gives more than one record (`PreconditionFailed` on `lineFilters`), and a missing read permission on the table of any line definition of the file (`PermissionDenied` on `tableId`).

### Fixed
- A header line definition on the source table takes the first record of the selection; it took the first record of the whole table.

## [Unreleased] — #299

### Added
- `DataExchange.Export.Run` accepts `output: "staged"`: the file goes unencoded to the caller's own Foundation staging (no size cap of its own) and the answer adds `staged`, `stagingId`, `contentType` and `byteSize`. Optional `contentType` (at most 100 characters) wins over the default from the file type of the definition. `output: staged` is refused before any write together with `storageCode`, `path`, `folderPath` or `inline: true`. Requests without `output` are unchanged. The staged file is created last without a commit, so a failed call leaves no staged file and no `Data Exch.` entry (a third-party codeunit that commits by itself is outside this guarantee). Test codeunit 96298 `DataExch Export Staged299 ori`. No new product object IDs.
## [Unreleased] — #297

### Changed
- `Attachments Registration ori` calls the five-parameter `App Registry ori.AddApp` with `HttpRequired` = false. There is no `HttpClient` in `app/src`; storage goes through External File Storage, and the Microsoft connector apps own the HTTP. The Foundation dependency floor is 28.0.26.0 in the product and test apps. Codeunit 96208 `Storage App Registry Tests` asserts `Http Required` is false under GlobalLanguage 1033 and 1039. No new object IDs.
- CI builds against the exact Foundation package 28.0.26.1014 (core `main` build `1.0.23.1014`, source `6d0734b`, CI/CD run 51797103294) instead of release 28.0.22. `.AL-Go/settings.json` probes it with `release_status` `latestBuild`, and the AppSource gate (`tools/appsource_gate.py`, `tools/stage_foundation_inputs.py`) approves exactly that package; every other package is refused. Before this app's own release the pins go back to the published Foundation 28.0.26.

## [Unreleased] — #294

### Fixed
- `Help.Storage.Get` calls `Argument.AssertIsLicensed()` first, so a direct call to codeunit 10035182 `Storage Help Get Impl ori` that did not come through `Message Task ori` is refused (audit bifrost-support#86). New test codeunit 96297 `Storage Help Guard 294 Tests`; the two setup-mode help tests in 96282 now go through `Dispatcher ori`.
## [Unreleased] — #293

- `Help.DataExchange.Get` calls `Argument.AssertIsLicensed()` first, so a direct call to codeunit 10035165 `DataExch Help Get Impl ori` that did not come through `Message Task ori` is refused (audit bifrost-support#86). New test codeunit 96295 `DataExch Help Guard 293 Tests`.

## [Unreleased] — #282

### Added
- `Storage.File.List` accepts case-insensitive leaf `nameFilter` and optional `maxEntries` (1–10000; no cap when omitted). Entries include a reusable relative `path`, sorted by folded leaf name then exact path. `truncated` reports a response cap or an incomplete provider listing. Directory listing is unchanged.
- Optional `Storage Listing ori` interface reports connector listing completeness without changing existing connector interfaces. New test codeunits 96293 `Storage List 282 Tests ori`, 96294 `Storage External 282 ori`, 96292 `Storage Chain 282 ori`; test enum value 96290 `External 282`. No new product object IDs.

### Fixed
- `DataExchange.Import.Run` and `Storage.Upload.CommitToDataExchange` refuse `process: true` under Omit Commit with actionable `PreconditionFailed` before writes. Refused uploads remain Open and retryable. Processing without Omit Commit is unchanged.
- Contract chapters explain external writes cannot roll back and must run last, and distinguish the whole-file storage read from the 240 MiB single-call/CopyToStaging cap and unmeasured 2 GiB product ceiling. English and Icelandic labels are in sync.

## [28.3.5.0] — 2026-12-10

### Changed (#276)
- `DataExchange.Entry.Get`, `.Process` and `.Delete` act only on a Bifröst entry created by the caller: the `Data Exch.` entry must carry the `DataExch Entry Link ori` marker (set by `DataExchange.Import.Run`, `Storage.Upload.CommitToDataExchange`, `DataExchange.Export.Run` or `DataExchange.PaymentExport.Run`) and its `SystemCreatedBy` must be the calling user. Any other entry, including one Business Central created itself, is answered with each type's existing `RecordNotFound` (same code and text as an unknown entry number), checked right after the entry lookup and before the definition, incoming-document and already-processed checks. There is no admin override. `DataExchange.Entry.List` lists and counts only the caller's marked entries (filter before `count`). This narrowing is intended; the message-contract fields are unchanged. Descriptions (en-US/is-IS), notes, the errors chapter and `Help.DataExchange.Get` state the rule.
- System paths stay owner-free: the retention policy on Bifrost Data Exchange Entry and the marker `OnDelete` cascade still remove every user's entries; the owner check lives only in the four message-type implementations (`DataExch Import Mgt ori.IsCallerEntry`). `Data.Records.*` and Copy Table can still read `Data Exch.` / `Data Exch. Field` (follow-up on orchestrator#351).
- Tests: codeunit 96291 `DataExch Entry Owner276 ori` and the manual seam subscriber codeunit 96290 `DataExch Caller Seam276 ori` (internal event `OnBeforeGetCallerUserSecurityId`); tests that insert `Data Exch.` rows directly mark them with `DataExch Fixture ori.MarkEntry`.

### Changed (CI, #274)
- `.github/workflows/RuntimePackage.yaml` is synced byte for byte from core `main` at `19d3bfc` (core#1832 / core#1833, blob `085327b7`): a selected BC major below the `app.json` `application` major is skipped with a step-summary line instead of failing the job (an application 29.x app skips bc28). No AL object or message type changes.

### Fixed
- #238 / #273: `Storage.Attachment.ListForRecord` returns an empty page with the unpaged total and no next-page hint when `skip` is past the end, including 2147483647. Page selection and next-page checks no longer overflow for valid `skip`/`take` values.

### Added
- #238: `Storage.Attachment.ListForRecord` (read, chargeable one unit per call, ordinal 10035178) lists the document attachments of a record with `attachmentId`, `fileName`, `kind`, `sizeBytes`, `capturedAt`, `capturedById`, `capturedBy`, `caption` and `offloaded`, newest first, filtered by `kind` and paged with `skip`/`take` (max 1000); `noOfRecords`, `summary` and `nextSteps`. It reads only the record, `Document Attachment`, the app's link and metadata tables, and `User`/`Tenant Media` behind guards (empty name / null size). No connector call. `Storage.Attachment.CreateForRecord` and `Storage.Upload.CommitToRecord` accept optional `kind`, `capturedAt` and `caption` (validated before any write), store them with the user and size, and echo them; without the keys the response is unchanged. No GPS (Gunnar 07.12.2026). The metadata row is deleted with its attachment and blocked from `Data.Records.*` writes. Both `BIFROST Attach ori` and `Storage Full ori` grant the new table and codeunit. New objects: enum 10035138 `Storage Capture Kind ori`, table 10035140 `Storage Attach. Meta ori`, codeunit 10035206 `Storage Att. ListForRecord ori`. Tests: codeunit 96287 `Storage ListForRecord 238 ori`; permission sets 96287 `Storage238 List ori`, 96288 `Storage238 NoDA ori`, 96289 `Storage238 Test ori`, 96290 `Storage238 NoUsr ori` (Foundation API role without User/Tenant Media read, via `ExcludedPermissionSets`) and 96291 `Storage238 Deny ori`. Conformance 96211 counts 44 types (34 app ordinals). is-IS in sync.
- #266: Foundation dependency floor 28.0.22.0 in product and tests. Dedicated read-only `OnGetAppStatus` subscriber reports local storage connection, required account and enabled state to `Help.Apps.Get`, with Icelandic setup guidance and a read next step. No provider or licence checks. New codeunit 10035205 `Storage App Status Subscr ori`; dispatcher regression tests 96286 `Storage App Status 266 ori`. CI already probes released Foundation 28.0.22; no CI changes.

### Changed - CI probes Foundation 28.0.22

- `.AL-Go/settings.json` probes the published Foundation release `28.0.22` (package 28.0.22.896, source `9c79c86`, CI/CD run 47902459757, released 07.12.2026) instead of `28.0.20`. The AppSource gate approves exactly that package: `FOUNDATION_CANDIDATE` in `tools/appsource_gate.py` and the staging profile `candidate896` in `tools/stage_foundation_inputs.py` pin the package and archive SHA256 values, source commit, build URL and compiler version 18.1.47.61384. Architect post-release probe switch (Gunnar, 07.12.2026); the app.json Foundation floors are unchanged.

### Fixed (CI, main 0a92a81)
- Test 96205 `InitializeDoesNotOrphanOtherLinks` no longer fails about 1 run in 256: its random unrelated storage code now uses the `XO` prefix, so it can never fall into the reserved `X75*` range that the shared legacy fixture cleanup removes. No new objects.

### Fixed (#262)
- `DataExchange.Export.Run` with a Generic Export definition whose writer fills the entry file without a `Modify` (Reading/Writing Codeunit 1283 Export Generic XML) now delivers the file: the writer output is read before the entry is reloaded. A mapping or writer step that raises now answers `BusinessCentralError` on `dataExchDefCode` with a translated `nextStep`, and the export rolls back. No new objects; is-IS in sync.

### Added
- `DataExchange.Import.Run` accepts a Foundation `stagingId` as its sole file source. A successful import consumes the caller/company staging row and returns `stagingId` and `stagingConsumed: true`, including when processing reports errors. Failed imports retain staging for retry; the definition selects the parser and the staging file name is the default. Inline and storage responses retain their existing fields.
- English contract/help describes staging sources, rollback and response fields; catalogue and refusal text is translated into Icelandic. Test codeunit 96289 `DataExch Staging 278 Tests ori` covers CSV/XML parity, validation, retry, ownership markers, processing errors and legacy sources. No new product object IDs.

### Fixed
- #286 (partial diagnosis): codeunit 96287 uses Restrictive test permissions and checks effective Customer-read denial before the existing target-denied dispatch. The original PermissionDenied/tableName assertion and named permission sets are unchanged. Worker-6 passes both complete permission suites (73/0/0); the historical worker-8 failures remain unresolved. No new object IDs, product behavior or translation changes.
- #277: Chunk uploads refuse declared or cumulative totals above 2,147,483,647 bytes with localized `LimitExceeded` and cleanup guidance before storing a session/chunk. Replacements count only their new bytes. Integer table fields are unchanged. Help and contracts state the 240 MiB chunk and total file limits as arithmetic limits, not measured capacity; no row limit is introduced. New test codeunit 96288 `Storage Upload 277 Tests ori`; no new product objects or message types.
- #271: CI no longer hangs on Alpaca v2.11's replayed readiness log when Test reuses Default's container: an identity-checked live app-info response skips the log wait. Otherwise Test fails after 10 minutes (5 without a new log line), and Default after 20 minutes (10 without a new log line), with a clear diagnostic. Ports Iceland #394 with mocked fixture coverage. No new object IDs; no AL or docs impact.

## [Unreleased] — source [28.3.4.0]

### Added (#255)
- Requires Foundation 28.0.19.0 for the extensible Bifröst page (10077942) and its `BifrostSetup` navigation action.
- Page extension 10035136 `Bifrost Ext. ori` adds **Bifrost Attachments Setup** immediately after **Bifrost Setup** in the Bifröst page’s Related menu, with English and Icelandic captions and tooltips. It opens the existing setup page with its existing permissions. Test codeunit 96285 `Storage Nav255 Tests ori` invokes the action in both languages, including an empty connection list.

### Changed - CI probes Foundation 28.0.20
- `.AL-Go/settings.json` probes the published Foundation release `28.0.20` (package 28.0.20.865, source `9c6c0b0`, build 46674028954, live on AppSource) instead of `28.0.13`. The AppSource gate candidate (`tools/appsource_gate.py`) and the default collision-restore/staging profile `candidate865` (`tools/stage_foundation_inputs.py`) pin its exact Apps/TestApps archives, package hashes, source, build and compiler. `candidate741` stays an explicit historical profile. All checks stay exact; unknown bytes still fail. Product/test Foundation floors are unchanged; no AL source changes.

- CI: when a test-only diff reuses the baseline product package, Finalize now records `_baselineWorkflowRunId` and `_baselineWorkflowSHA` for the next job step (`baseline-product-reuse.json` and `GITHUB_ENV`). The Pipeline AppSource check can verify that package after the AL-Go action exits. Untouched `app/`, one Apps package, and a sourceCommit that matches the baseline SHA are still required. Signed builds still need a current-run product compile (#259).
- Test-only: `TypeList_Contract_DeclaresCountAndTypesOnce` in test codeunit 96216 accepts the Foundation envelope `warnings` response descriptor (array, at most once, only next to `status` and `code`) that Foundation 28.0.20 declares on every response (core#1673, core#1682 ruling, #258). The `count` and `types` checks are unchanged. No product change, no object IDs added.
- Requires Business Central 28.0 or later (was 28.3): `application` is `28.0.0.0` in `app/app.json` and `test/app.json` (Gunnar 26.11.2026, #246). No AL objects change.
- Released 28.3.3.161 to AppSource on 2026-11-22 (submission 1152921505800031352, go-live): the effect-fix release (#241, only posting is irreversible). Entries below this line that predate it are included in that release unless a later version heading says otherwise.
### Changed (#251)
- `DataExchange.PaymentExport.Run` gets the optional boolean `reExport` (default false; Gunnar 27.11.2026, card `d-20261127-drofn-payment-export`). Without it, a batch with a line already exported to a payment file (or applied to an exported vendor ledger entry) is refused before anything is written: `PreconditionFailed` on parameter `reExport`, the error names the journal line numbers (at most 20) and nextStep says "Set reExport=true to export again". With `reExport: true` the batch is exported again and a new file is created, without the base-app question to export again (subscriber `ExportAgainWithoutQuestion` on `OnBeforeExportPaymentFile` in codeunit 10035142 `DataExch Pay Capture ori`; it runs the base-app checks and the bank's export codeunit, and the local base-app events `OnExportPaymentFileOnBeforeRunExport`/`OnAfterRunExport` are not raised on this path). A batch with no exported line exports as before. Contract parameters, errors and notes describe `reExport`; new texts have is-IS. No new product objects.
- Tests: new codeunit 96248 `DataExch PayReExport251 ori` (AC01-AC03 in LCID 1033 and 1039, invalid `reExport`) with the test bank-format double codeunit 96249 `DataExch Fake PayExport ori`; Mock storage only, no bank call.

### Added (#244)
- `Storage.File.CreateFromStaging` (enum value 10035176, codeunit 10035201 `Storage File CreateFromStg ori`) writes one Foundation staging row to a storage file path and consumes the row (Take); `Storage.Attachment.CreateFromStaging` (enum value 10035177, codeunit 10035204 `Storage Att. CreateFromStg ori`) creates an offloaded Document Attachment or Incoming Document Attachment from a staging row (Gunnar 26.11.2026, option "both"). An existing destination needs `overwrite` true; a linked file is never overwritten; an unknown, consumed or foreign `stagingId` gets one RecordNotFound answer; empty content, a bad path and an `expectedCount` other than 1 are refused. Every refusal after the Take is raised, so the staging row is kept. Both are `write` types in `BIFROST Attach ori` / `Storage Full ori`, with contract chapters, discovery keywords and is-IS translations. Shared helpers in `Storage Request Mgt ori` (`ReadExpectedSingleCount`, `RespondStagingNotFound`, `TakeStaging`, `ExecuteCreateFromStaging`) and `Storage Attachment Mgt ori.CreateFromStaging`.
- Tests: new codeunit 96284 `Storage FromStaging 244 ori` (Mock connector only); 96211, 96274 and 96229 (Direction130) pin the two new ordinals and counts (43 Attachments types, 20 storage writes).

### Added (#232)
- Attachments follows Foundation setup mode (core#1408/#1410 public facade `Bifrost Setup Mode ori`). While `IsActive()` is true, `Storage Data Restriction ori` (10035195) lifts the write restriction only on the Data Exchange setup/configuration tables: `Data Exchange Type`, `Data Exch. Def`, `Data Exch. Line Def`, `Data Exch. Column Def`, `Data Exch. Mapping`, `Data Exch. Field Mapping`. Foundation logs successful `Data.Records.Set` writes; the restriction subscriber does not duplicate that telemetry or log permission probes and failed writes (AC03 clarification). Protected tables stay restricted exactly as before: `Storage Setup ori` (connector, account, base path), upload sessions/chunks, `Data Exch.`, `Data Exch. Field`, `Storage Attachment Link ori`, `DataExch Entry Link ori`, and the Document Attachment / Incoming Document field restrictions. `Help.Storage.Get` has a Setup mode section translated for en-US and is-IS, including the opened tables, protected tables and write logging. Foundation dependency raised to 28.0.13.741. Tests: codeunits 96282 and 96283. No new product objects.

### Changed - CI probes Foundation 28.0.13
- `.AL-Go/settings.json` probes the published Foundation release `28.0.13` (package 28.0.13.741, source `4458b14`, build 44188373403) instead of `28.0.11`. The AppSource gate candidate (`tools/appsource_gate.py`) and the default collision-restore/staging profile `candidate741` (`tools/stage_foundation_inputs.py`) pin its exact Apps/TestApps archives, package hashes, source, build and compiler. `candidate669` stays an explicit historical profile. Product/test Foundation floors are unchanged. No AL objects change.

### Changed
- #241 (Gunnar 21.11.2026: only posting is irreversible): the 13 types that declared `irreversible` (`Storage.File.Create/Delete/Copy/Move`, `Storage.Directory.Create/Delete`, `Storage.Attachment.Offload/Restore`, `Storage.Upload.Commit`, `Storage.Upload.CommitToDataExchange`, `DataExchange.Definition.Export`, `DataExchange.PaymentExport.Run`, `DataExchange.Export.Run`) now declare `write`; the app posts no ledger entries, so no type is irreversible. They no longer ask for a count confirmation. `expectedCount` stays an optional parameter on them so existing callers get no UnknownParameter, but it is ignored. The notes keep the fact that storage writes happen outside the Business Central transaction and are not rolled back. No new objects; no XLF unit changes (contract chapters are locked English). Replaces the #224 line that declared `irreversible` for `CommitToDataExchange` and `Export.Run`.
- Tests: 96216 asserts the real effects, the count unit and the single `expectedCount` per type; 96243 covers the export preview/confirm/wrong-count gate; 96256 confirms the upload commit through the shared confirmation helper. No new object IDs.

### Removed
- #226: remove `app/Translations/Bifrost Attachments.en-US.xlf` (Gunnar 31.10.2026: Bifröst repos carry no en-US XLF; en-US comes from the captions in code). The file held 4 units, all identical to the built source text, so no caption changes. The built `g.xlf` and `Bifrost Attachments.is-IS.xlf` both have 654 units, none missing, none extra, no empty targets. No AL objects changed.

### Documentation
- #81: reconcile the 11 November #80 closure and #81 reopening with released 28.3.2, later 28.3.3 preparation and artifact-specific signature evidence; refresh the committed source inventory after the version increment. Formal scenarios, validator dry-run and operator approvals remain incomplete. No AL objects changed.
- #81: bring the scenario plan in line with main `c9395bb`: P02 discovers all 41 declared types with `DataExchange.Definition.Delete` disabled (#211), P09 expects its refusal instead of a delete, and P13 adds `Storage.File.CopyToStaging` (#214) with its cleanup. Regenerate `source-inventory.json` (41 types). Documentation only; no application, test, workflow or offer change.
- #81: reconcile submission preparation with the inspected source version, Foundation dependency, configured offer and existing listing assets; preserve historical receipts and add the per-artifact signed-package/thumbprint checklist. Formal scenarios and validator dry-run remain gated on final-candidate QA. No AL objects changed.

### Added
- `Storage.File.CopyToStaging` copies one file from an Attachments storage connection into one Foundation staging row and answers `stagingId`, `size`, `contentType`, `fileName` and a `nextStep`, so the file can feed `LLM.Prompt.Ask`/`Complete`, `Dashboard.Page.Set`, `Memory.*.Set` or `ReportLayout.Set` without a download and re-upload (#214, Gunnar decision d-20261106-mt-attachments-copytostaging). Reads through the storage connector interface and writes through the public Foundation `Blob Staging ori` facade only; the storage file is never changed; a missing file is `RecordNotFound`, a file over 240 MiB is `LimitExceeded` with no row. Objects: codeunit 10035203, enum value 10035175, `Storage Request Mgt ori` ExecuteCopyToStaging; tests codeunit 96280.
### Fixed
- #224 seeded MCP verification: expose the attachment SystemId as a scalar target so Foundation can preview and enforce the one-attachment count for Offload/Restore; regression coverage verifies unchanged blob/link state for previews and mismatches in both languages.
- #224 review: make count previews conditional on the Bifrost Setup confirmation option, describe each Data Exchange storage condition separately, and retain strict Type.List payload-field assertions while validating Foundation envelope descriptors independently.
- AppSource build gate (`tools/Assert-AppSourceBuild.ps1` / `tools/appsource_gate.py`): when a PR diff does not touch `app/` and AL-Go incremental builds reuse the product package from the baseline run, Finalize/Pipeline accept that package instead of requiring a current-run product compile receipt. Evidence is `_baselineWorkflowRunId`/`_baselineWorkflowSHA` (numeric run id + 40-hex SHA) plus the single `.buildartifacts/Apps` package whose NAVX `sourceCommit` matches the baseline SHA — not a BuildOutput.txt phrase (AL-Go prints reuse only to job stdout). In Test mode, BeforeCompile only seeks that reuse when compiling the test app (so a tools/** full rebuild can still compile the product normally). Diffs that touch `app/`, missing reuse evidence, or Signed remain fail-closed/strict. Documented in `tools/AppSourceBuildGate.md`. Unblocks PR #218 (run 42630040264) and the Test stage of PR #219 without changing incrementalBuilds settings.
- #80: test codeunit 96237 `Scenario_AC06_LinkedCsv_CreatesPurchaseInvoice` gives its self-created vendor self-created payment terms, so the ES Base Application accepts the purchase invoice (ES full suite was 507/1/0 on main 842f44e). Test-only; no product change.
- #211: move `DataExch Def Del211 Tests ori` to codeunit 96281 after merging #214, preserving main's CopyToStaging tests at 96280 and every regression assertion.
- #210: validate Data Exchange export targets before confirmation; name invalid mappings before opening their table; run the selected mapping line; refuse interactive CSV/fixed-width export writers in background calls before writes; refuse header-only standard CSV uploads before writes and preserve unexpected upload-reader `uploadId`/recovery context through rollback and bound invalid base64 `received` to 250 characters. Requires Foundation 28.0.11.669 for its public confirmation/context interfaces (codeunits 10035140, 10035141, 10035156, 10035168, 10035194, 10035197 and related enum bindings).

### Documentation (2026-11-08)

- Refresh submission preparation after the PR216 main merge: include all 40 message types, the staging handoff scenario family and the current test Foundation floor. Historical QA receipts retain their original candidate scope (#81).

### Added
- #210: credential-free, persisted, company-local Mock storage through `Storage Connector ori`, with per-connection isolation, owned setup cleanup and dynamic selector visibility (table 10035141, codeunit 10035202, enum 10035136, page 10035137, role grants). Keep the test-only fault-injection backend separate. Regression codeunit 96279 covers bilingual refusals and the product Mock.


### Fixed (2026-11-05) - Disabled definition-delete contract (#211 / PR #212)

- Codeunit 10035183 excludes `DataExchange.Definition.Delete` from the common required `storageCode` parameter. The disabled type declares only its ignored `code`, preserving the typed refusal without requiring a storage connection. Codeunit 96281 verifies the exact parameter name as well as the single-parameter count.

- Align the disabled refusal example with its request: a supplied `code` is echoed on parameter `code`, rather than claiming the envelope type was refused. Codeunit 96281 pins both response fields.
- Preserve six raw-code Import.Run regressions in codeunit 96226 and both Definition.Export envelope checks in codeunit 96258. Only disabled-delete assertions are removed; the export checks delete their self-created definitions.

### Changed (2026-11-05) - Disable DataExchange.Definition.Delete (#211)

- `DataExchange.Definition.Delete` is disabled (Gunnar's decision 05.11.2026: "you set isenabled = false in the implementation and update the execution to trigger an error and update the contract to reflect that"). `DataExch Def Delete Impl ori` returns `IsEnabled() = false`, and executing the type raises a typed `PreconditionFailed` error on parameter `type` (1033: "DataExchange.Definition.Delete is disabled. Delete Data Exchange Definitions in Business Central.", 1039: "DataExchange.Definition.Delete er óvirkt. Eyddu skilgreiningum gagnaskipta í Business Central.") with a nextStep in both languages. No definition is read or deleted.
- The contract (description, selection text, overview, notes, errors, effect, workflow, example) and the Data Exchange help chapters say the type is disabled and no longer document parameters, references or a success response. The write hint of the data restriction on the definition tables now names only `DataExchange.Definition.Import`.
- The enum value `DataExchange.Definition.Delete` (10035171) is kept: removing it would be an AppSource breaking change. `DataExchange.Entry.Delete` and the Storage delete types are unchanged.
- Tests: new codeunit 96281 `DataExch Def Del211 Tests ori` (IsEnabled false, refusal in 1033 and 1039 with the definition kept, disabled contract and discovery text). Tests that expected Definition.Delete to delete or to refuse referenced definitions were removed. The Icelandic translation file drops the labels of the removed delete logic and carries the new ones; no en-US file.

### Fixed (2026-11-05) - Confirm remaining storage test fixtures (#205)

- Test codeunit 96237 `DataExch Phase2 Tests ori` uses the shared preview-and-confirm dispatcher helper 96219 for its remaining irreversible `Storage.Upload.Commit` fixture calls. Other storage fixtures use the same helper through merged #182. The preview's actual count is confirmed without modifying reused request JSON; refusal assertions and original commit modes remain unchanged. The earlier fixed-count helper 96276 is superseded by 96219. No product code or message classification changes.

### Fixed (2026-11-05) - Align Foundation release input contract (#209)

- Pin the AppSource input gate and signed-package collision restoration to the authentic Foundation 28.0.11.669 release selected by CI. Preserve exact identity, package/archive hashes, source/build/compiler provenance, friend restrictions and historical staging profiles. No AL objects or dependency floors change. Gate regressions track the selected release and use the genuine generated fixture compiler stamp, preserving mismatch refusals.

### Fixed (2026-11-05) - Isolate storage setup read regression (#166 / PR #182)

- Codeunit 96205 scopes Data.Records.Get to its MOCK setup through the Code field filter, seeds an unrelated setup to prove independence from company data, verifies that row survives the refused write/read, and removes both owned fixtures.

### Fixed (2026-11-05) - Recover historical X75 test fixtures (#166 / PR #182)

- Fixture 96241 sweeps only reserved X75* test connections, links, upload sessions/chunks and mock files; mock reset 96201 invokes it before storage scenarios, including codeunits preceding 96217/96225. Regression 96205 seeds five dangling fixtures and checks recovery without deleting an unrelated setup/link.
- Link assertions in 96204/96237 now filter by the fixture attachment's table ID and SystemId. Both 96225 boundary loops clean up after their loops. Unique definition codes, fresh customer/attachment names, dispatcher assertions and commit modes remain intact.

### Fixed (2026-11-05) - Clean native storage fixtures after each scenario (#166 / PR #182)

- Shared fixture 96241 scopes storage setup and upload-session deletion to MOCK; it preserves other connections and their links. Its scoped cleanup removes the caller's attachment links and linked records, upload sessions/chunks and setup in that order.
- Integrity tests 96225 clean their X75/X75ALIAS fixtures after every scenario. Linked-read tests 96217 clean X75READ and copied attachments after their assertions; 96264 explicitly removes its own link before removing its setup. Mock files are reset by the owning tests.
- Roundtrip 96204 deletes its fresh customer and restored attachment. Boundary/Unicode tests 96226 delete their fresh definitions and the Unicode entry after assertions. Original JSON assertions and dispatcher commit modes remain unchanged.

### Fixed (2026-11-05) - Repeatable native test fixtures (#166 / PR #182)

- Test initializers in codeunits 96203/96204/96205/96206/96207/96212/96237 now delete only their own storage setups and links, preserving unrelated X75/X75READ connections instead of leaving dangling links. Codeunit 96205 adds an upload regression with a separately owned setup/link.
- Codeunit 96226 uses fresh exact-Code20 and canonical Unicode definition keys on each run. Codeunit 96204 uses a fresh customer for its Document Attachment roundtrip so repeat runs still assert the exact `attachments/customer/doc.txt` path. Production behavior, confirmation assertions and dispatcher commit modes are unchanged.

### Fixed (2026-11-04) - Preserve dispatch JSON assertions (#166)

- Test helper codeunit 96219 `Storage Test Confirmation ori` asserts that both the initial response and the confirmed response are valid JSON. Its `UseCommittedExecute` parameter now names the existing `OmitCommit=false` behavior accurately; codeunit 96274 `Attachments Build Tests ori` also returns to its original default `Execute` overload (`OmitCommit=true`). Other caller commit modes and all request assertions are preserved.

### Added
- `Storage.Upload.CommitToStaging` assembles an owned upload into one Foundation staging row, returning `stagingId` for a consuming app without external storage (#192). Uses public Foundation Create/Take/Exists and preserves creator isolation, retryable chunks and existing commit types. Objects: codeunit 10035200, enum value 10035174, upload manager 10035197 and help/contracts 10035182–10035183 and 10035199.

### Fixed (2026-11-03) - Staging response help classification (#192)

- Codeunit 10035183 names its help-only `nextStep` field description as `StagingHandoffDescriptionLbl`, so the mixed-language guard distinguishes it from runtime next-step guidance. English contract chapters remain locked; codeunit 10035197's actual returned next step retains its existing Icelandic translation. No wire text or message behavior changes.

### Fixed (2026-11-02) - DataExchange.Type.List returns entityType (#198)

- `Data Exchange Query ori` (10035138, `ListTypes`) adds the additive `entityType` field to every `DataExchange.Type.List` row, as the stable English name `Invoice` or `Credit Memo` accepted and returned by `DataExchange.Type.Set` (the table field is never empty). The Type.List response contract in `Storage Contract Parts ori` (10035183) documents the field. Test codeunit 96213 covers both values. No breaking change.

### Fixed (2026-11-03) - Help chapters are English at every lcid (#196)

- Following Gunnar's decision 02.11.2026 (help chapters are English in every app), every label of codeunit 10035183 `Storage Contract Parts ori` (envelope, target, parameters, response, errors, effect, related, examples) and the `OverviewLbl`/`NotesLbl` labels of codeunits `DataExch Def Delete Impl ori`, `DataExch Def Install Impl ori`, `DataExch Entry Delete Impl ori`, `DataExch Entry Proc Impl ori`, `DataExch Export Run Impl ori`, `DataExch Import Run Impl ori`, `DataExch Pay Export Impl ori`, `Storage Help Get Impl ori` and `Storage Upload Commit DX ori` are now `Locked = true`. `effect.changes` of `DataExchange.Entry.Delete`, `Import.Run`, `Entry.Process` and `Definition.Import` (`DataExchangeChangesLbl`) therefore reads English at lcid 1033 and 1039.
- Catalogue `description`, `selectionDescription` and keywords, and every refusal and error message, stay translated. The 128 now-locked trans-units are removed from `Bifrost Attachments.is-IS.xlf`.
- Test codeunit 96211 `Storage Msg Conformance Tests` adds `Scenario_196_DataExchangeChanges_IsEnglishAtBothLcids` and `Scenario_196_HelpChapters_HaveNoIcelandicTextAtLcid1039`, which read every chapter of every Attachments type directly from its implementation and from Foundation's aggregation at 1039 and assert no Icelandic letter. The Icelandic Foundation fragments (Retryable row, conventions) are not rendered by Attachments; they come from Foundation if present.

### Fixed (2026-11-02) - CommitToRecord and CreateLinked report the applied Data Exchange Type (#197)

- Codeunit 10035136 `Storage Attachment Mgt ori` (`CreateLinked`, `Upload.CommitToRecord` with an IncomingDocument target) now answers `requestedDataExchangeType` (the code sent) and `appliedDataExchangeType` (the type the Incoming Document has after Business Central's auto-detection and processing). `dataExchangeType` stays and carries the applied type. The message-type contract and help document the auto-detection and that `processed` is not Business Central's own Processed field.

- Test helper codeunit 96278 `DataExch Type Switch Sim ori` uses a distinct allocation from the staging/type-deletion branches. Codeunit 96237 also asserts that legacy `dataExchangeType` reports the applied type after a simulated switch.
- Codeunit 96256 `DataExch Format Tests ori` keeps the exact native reader-error check locale-aware for native IS images and the official Icelandic language app, preserving all rollback assertions (focused repair reused from PR #206 commit `4aece042`).
- Codeunit 96237 `DataExch Phase2 Tests ori` (`CommitUpload` fixture) sends Foundation's counted confirmation `expectedCount` = 1 on `Storage.Upload.Commit` when the installed Foundation is 28.0.11 or later, and prints the response when the commit is refused. Older Foundation versions do not declare the parameter, so nothing is sent there. Test-only; the product confirmation contract is unchanged.

### Fixed (2026-11-01) - Compiler callback regression fixture (#78)

- Supply the native symbol-preparation fixture used by the compiler callback, preserve its single-package return assertion, and verify preparation failures stop compilation. This repairs tooling coverage; no AL objects or message contracts change.

### Fixed (2026-10-28) - Licence-admin setup with Attachments installed (#190)

- Pin test/CI Foundation inputs to released 28.0.10.632 for the restricted licence-admin setup regression (#190), retaining signed Apps and exact TestApps collision checks. Product minimum dependency stays unchanged.
- Codeunit 10035191 `Attachments Registration ori` supplies inherent Execute permission and entitlement so Foundation can build the app registry when a restricted licence administrator opens Bifröst Setup.
- Test codeunit 96268 `Storage Registration Tests ori` opens the real setup page under the exact licence-admin role in English and Icelandic, checks the Attachments registry target, and checks read-only setup and storage permissions. Test permission set 96268 supplies only the platform read baseline; it grants no Attachments Execute permission and performs no Sync, consent, trial or licensing-state writes.

### Fixed (2026-10-23) - Restore overview (#166)

- Correct the `Storage.Attachment.Restore` overview in `Storage Contract Parts ori` (codeunit 10035183): only stored files newly created by the attachment are deleted; pre-existing files and legacy links are preserved. Documentation only; restore behavior is unchanged.
- Test codeunit 96219 `Storage Test Confirmation ori` sends native test dispatches through Foundation's counted-confirmation preview protocol and confirms only a returned no-write `ConfirmationRequired` preview. The storage, Data Exchange and build test codeunits use it; assertions are unchanged.

### Fixed (2026-10-28) - Foundation-compatible test contracts (#188)

- Test codeunit 96258 sends only declared CreateLinked keys when checking bilingual invalid-fileName guidance, so Foundation's unknown-parameter validation does not mask the intended refusal.
- Test codeunit 96216 retains exact own-parameter counts, types, requiredness and duplicate checks while allowing Foundation's single integer `expectedCount` on irreversible registered contracts. Repeated direct `GetParameters` calls are compared with the direct contract, independently of Foundation's appended metadata.

### Fixed (2026-10-23) - UAT follow-ups from #175 (external acceptance remains tracked)

- `Storage Attachment Mgt ori` (10035136) validates CreateLinked file names only after the required-value reader succeeds, so a missing, null or empty name reports one MissingParameter and malformed JSON reports one format error. CreateForRecord's collected table, record and source errors include actionable next steps; a missing table also carries `received`.
- `Storage Request Reader ori` (10035194) supplies recovery guidance for object/array text values and corrects the Icelandic bounded-string wording to “JSON-streng”. `Storage Att. Restore Impl ori` (10035154) describes the existing ownership rule: only remote files created by that attachment are deleted; pre-existing and legacy files are preserved. Catalogue and selection descriptions agree in both languages.
- **H2 contract change, Gunnar approved in issue #175 comment 6367540500:** `Storage Request Mgt ori` (10035193) returns listing `parentDirectory` relative to the connection base path (empty at its root), and `name` as the leaf name. Provider-prefixed metadata is not exposed by Storage.File.List or the shared Storage.Directory.List serializer. The response chapter describes this boundary. Test-only persisted connector 96262 supplies adversarial provider-prefixed metadata for native and self-seeded MCP regressions.
- `Storage Contract Parts ori` (10035183) refreshes affected CreateLinked/CreateForRecord refusal answers. Inline CreateForRecord examples omit the undeclared `target` key; `sourceTarget` continues to select an existing attachment only when paired with `sourceSystemId`.
- Bilingual native regressions in test codeunit 96258 cover missing/null/empty/malformed file names and independently collected actionable CreateForRecord errors. F1 incorporates retained worker-6 PR #174 after its authorized merge into main; folder-style Upload.Begin examples use the live flat-file next step. F2/F3 H2 is approved in PR #181 comment 6369323257. Current-tip verification and delivery remain tracked separately.

### Fixed (2026-10-23) - Upload.Begin missing/empty fileName validation (#183)

- `Storage Upload Mgt ori` (10035197) refuses `Storage.Upload.Begin` when `fileName` is JSON null or an empty string with one stable MissingParameter before any storage call, matching the existing absent-parameter refusal (`Storage Request Reader ori` 10035194 already reports an absent fileName).
- `Storage Contract Parts ori` (10035183) refreshes the recorded `Storage.Upload.Begin` missing-data example to the single MissingParameter answer.
- Native refusals and allowed regressions in test codeunit 96205 cover absent, null and empty file names, the single-error shape and the no-session assertion.


### Fixed (2026-10-23) - Data Exchange follow-up: preflight definition existence (#168)

- Entry.Process preflight now checks the entry's Data Exchange definition before evaluating codeunit blockers; a deleted or unreadable definition returns the structured `RecordNotFound` answer for the entry instead of a raw platform error. Regression in test codeunit 96242.


### Fixed (2026-10-21) - Data Exchange UAT follow-ups (#168)

- Entry.Process refuses incompatible table-typed data-handling and pre/mapping/post codeunits with localized `PreconditionFailed` before execution. Import.Run and upload processing report the same refusal in `processResult.errors`; payroll journal mappings must run from their BC page. Definition.Delete now refuses definitions referenced by entries and names Entry.List/Entry.Delete as the recovery path.
- File.Move describes linked-file refusal in caller terms. File.Copy/Move help lists sourcePath/targetPath; File.Create documents contentLength. Record-only upload help no longer requires a storage connection, and regressions preserve the correct English/Icelandic folder-in-fileName next step already merged with #159.
- Type.Set accepts stable `entityType` values Invoice and Credit Memo, preserves an existing value when omitted, and reports the stored value. Invalid values are rejected before mutation.
- The contract parameter guard ignores control words inside labels and comments while still refusing unproven conditional request reads. Type.Set's expected-value hint is translated while preserving its stable wire values.
- Test-only codeunit/enumextension 96266 adds an owned-container loopback file fixture for cross-session MCP copy checks without database writes inside TryFunctions. It accepts only isolated W8168 codes and file names; it is not a production storage provider. Test codeunit 96267 (`Storage HTTP Fixture Tests ori`) covers the 96266 fixture isolation rules; it uses no persisted fixture data and creates nothing to clean up.
- Changed codeunits 10035141, 10035155, 10035163, 10035165, 10035166, 10035170, 10035183 and 10035193; bilingual native regressions in 96264, mock capability in 96200/96201, and contract/rollback fixture alignment in 96216/96226. Icelandic XLF and runtime help stay synchronized. Verification evidence applies only to its recorded candidate.


### Fixed (2026-10-23) - Linked incoming-document Data Exchange processing (#23)

- Codeunit 10035137 `Storage Attachment Subscr ori` supplies Bifröst-linked incoming-document attachment content to the base Data Exchange source hook without restoring the local BLOB or changing the remote file. Ordinary attachments and definitions with an external data-handling codeunit keep their existing path.
- Codeunit 96237 `DataExch Phase2 Tests ori` adds bilingual linked/local CSV reader, mapping and purchase-invoice regressions.
- The test app adds isolated persistent MCP fixture storage: table 96250 `Storage 23 Fixture File ori`, codeunit 96250 `Storage 23 Fixture Impl ori`, enumextension 96250 `Storage 23 Fixture Type ori` (value 96250 `MCP Fixture 23`), and permissionset 96250 `Storage23Fixture ori`. `test/mcp-fixtures-23.md` documents self-created fixture data and owned cleanup, without external accounts or licensing interception.

### Changed (2026-10-23) - Created-document identity (#23)

- Codeunit 10035136 `Storage Attachment Mgt ori` returns the actual created target record's SystemId in `createdDocument.systemId` instead of the incoming-document SystemId. Callers that previously treated this field as the incoming-document ID must use the incoming-document identity separately; the field identifies the created document.

### Fixed (2026-10-21) - Pipeline: AppSource build gate after the first AppSource release

- Pipeline: the AppSource build gate no longer fails after the first AppSource release (previous self-app removed from the compile symbol cache; AppSourceCop baseline kept). New `tools/prune_self_symbols.py`, called from `tools/Assert-AppSourceBuild.ps1` before the gate; regression tests in `tools/tests/test_foundation_restore.py`. Port of attachments#174.
### Changed (2026-10-21) - AppSource delivery

- `.AL-Go/settings.json`: `deliverToAppSource` names the Partner Center offer for Bifrost Attachments (productId ae26bc25-7547-42ec-a1b7-c55e3b830569, main app folder `app`, branch main, no continuous delivery), so the Publish To AppSource workflow can deliver new versions to the offer.

### Changed

- Align the Attachments app and test app versions at `28.3.0.0`, including the test app dependency on Attachments.

### Changed (2026-10-21) - message type contract and discovery at Foundation parity

- New `Storage Contract Guide ori` (codeunit 10035199, internal): the Target, Workflow and Notes chapters and one successful request/answer pair per type. All 39 message type implementations (codeunits 10035150-10035166, 10035168-10035190) now declare Workflow and Notes, Target wherever a type acts on an existing path, upload session, attachment, definition or entry, and a successful example. Metering stays undeclared, as in Foundation.
- `Storage Contract Parts ori` (10035183): the response chapter now matches what the code answers. Storage.File.Copy and Storage.File.Move answer `sourcePath` and `targetPath` (not `path`); Storage.File.Create also answers `contentLength`; Storage.Upload.Append also answers `chunkCount`; Storage.Attachment.Offload and Storage.Attachment.CreateLinked answer `storageCode` (CreateLinked also `incomingDocumentEntryNo`, `lineNo` and `path`); CreateForRecord and CommitToRecord list every key of both attachment targets; Entry.Process lists `mappingLineDef`; Definition.Get and Entry.Get list the definition and entry header keys; both help types list `format`. Object and list fields (`accounts`, `entries`, `definitions`, `types`, `lineDefs`, `columnDefs`, `mappings`, `fields`, `targets`, `warnings`, `processErrors`, `createdDocument`, `processResult`) describe their members as `children`.
- `Storage Contract Parts ori`: parameters state their defaults (`overwrite`, `process`, `keepFileInStorage`, `includeFileContent`, `inline` false; `includeFields` true; `skip` 0; `take` 100; `target` DocumentAttachment for CommitToRecord) and allowed values (`target`, `sourceTarget`, `direction`). Errors now list the answers the code gives for a missing upload session (RecordNotFound, separate from the closed or incomplete session), for attachments that are missing, already offloaded or not offloaded, for host records, Incoming Documents and Data Exchange Types that are not found, and for missing table permissions. Storage.File.Exists names related types.
- Overview text corrected: Storage.Attachment.CreateForRecord creates only a DocumentAttachment (`sourceTarget` names the source, never the destination), and Storage.Upload.CommitToRecord has no `keepFile` option and writes nothing to external storage.
- New test codeunit 96265 `Storage Contract Tests ori`: every type must declare every required chapter, errors must carry a known code, a condition and a next step, direction must match effect, response fields and members must be described, every successful example must use declared response fields, workflow steps and related types must exist, and description, selection description and keywords must exist in English and Icelandic.

### Fixed (2026-10-20) - main red after consolidating #159/#160/#166/#167

- `Storage Help Get Impl ori` (10035182): the #166 overwrite/ownership paragraph now follows the guide's `#` heading and introduction instead of preceding it, so Help.Storage.Get starts with its heading again (test codeunit 96213).
- `Storage Contract Parts ori` (10035183): the recorded Help.Storage.Get and Help.DataExchange.Get example answers (#160) now include the #166 wording (refuse-by-default storage writes, `overwrite: true`, Restore deleting only files the attachment created), matching the live guides.
- Test codeunit 96216 expects the intentional #166 `overwrite` parameter on DataExchange.Definition.Export (6 keys) and DataExchange.Export.Run (12 keys) and asserts its schema.
- Test codeunit 96225 AC03 keeps its no-remote-orphan guard but snapshots the remote files first: since #166, Restore preserves the pre-existing linked source file, so the rejected offload must leave exactly that file set, unchanged and with its original bytes.

### Changed (2026-10-20) - response contract consistency (#159)

- **Contract changes:** every successful Attachments response uses `status: Success` and a `data` object. DataExchange.Type.Set, Definition.Export/Delete, Import.Run, Export.Run and PaymentExport.Run move their operation fields from the top level into `data`; Import.Run no longer returns `Accepted`. Callers must read `data.entryNo`, `data.code` and the other payload fields. Storage and the remaining Data Exchange types already use this envelope.
- Processing warnings are `{code, message}` objects with stable `NoMappingCodeunit` and `RecordIdsCapped` codes. CreateForRecord and Upload.CommitToRecord return the language-independent document type enum name, using the stored enum member, instead of its numeric ordinal.
- Collect independent definition/delivery/selection/source problems before execution; overlong definition codes use `InvalidParameterFormat`. Entry.Process pairs the parameter with its actual value; Definition.Import identifies the selected content source. File-name and missing-import-source recovery steps describe the correct input. Payment delivery reports a missing storage connection once.
- Storage.File.Get reports absent files as `RecordNotFound` on the relative `path`; connector read failures have a safe recovery step and do not expose the account base path. Response/error chapters and Icelandic translations describe the contract.
- Integration with #157/#158 retains their help/localization and updates header assertions for `data`; the UTF-16 format fixture explicitly declares its temporary message argument so AL analyzer versions agree.
- Changed product codeunits 10035136, 10035138, 10035140, 10035141, 10035155, 10035163, 10035166, 10035170, 10035183, 10035193, 10035194; native bilingual response regressions in codeunit 96258 and strengthened existing Data Exchange/upload assertions. Compiler/runtime evidence is recorded separately at the verified commit.

### Fixed (2026-10-20) - Safe storage replacement and attachment ownership (#166)

- Storage.File.Create, Storage.Upload.Commit, Storage.Attachment.Offload and shared Data Exchange storage delivery refuse an existing target with `PreconditionFailed` on `path` and an actionable next step. Explicit `overwrite: true` permits replacement; linked attachment files remain protected and Copy/Move keep their refusal. The shared delivery also covers Definition.Export, Export.Run, PaymentExport.Run and CommitToDataExchange with keepFileInStorage. CommitToRecord writes BC attachments only and never replaces a storage file.
- `Storage Attachment Link ori` (table 10035135) records whether Offload created a new file. Restore and attachment deletion preserve pre-existing files, explicitly overwritten destinations and legacy links of unknown origin. CreateForRecord and CreateLinked retain their storage-link behavior without acquiring deletion ownership. Updated management/subscriber codeunits 10035136/10035137 and request/upload/export helpers 10035193/10035197/10035140 enforce the checks before writes.
- Contract/help codeunits 10035183, 10035156, 10035165 and 10035182 describe explicit replacement and file ownership. Bilingual regressions in test codeunit96261 cover refusals, byte preservation, explicit replacement, reusable uploads, export side effects and Restore/delete ownership; test96244 now supplies explicit overwrite consent. Test-only table/enum/permission set96261 and connector96262 persist isolated MCP files across sessions; they do not certify real providers or licensing. Test table96262/codeunit96263 clean only explicitly registered fixture identities. XLF synchronized. External connector preflight does not provide an atomic create-if-absent guarantee against concurrent provider writers.

### Fixed (2026-10-20) - Storage and processing error contracts (#167)

- #167: Missing storage resources now return localized `RecordNotFound` with the caller path; provider failures omit internal URLs. Incoming-document processing returns structured `processErrors` and `incomingDocumentStatus` by reading its persisted errors. Updated help and bilingual regressions (codeunits 10035136, 10035139, 10035183, 10035193, 96200, 96212, 96236, 96237, 96256).

### Added

- A source build guard and native conformance assertion reject missing or empty overview/examples chapters for all 39 types (#160).
- English overview and recorded request/answer example chapters for every Attachments message type (#160), including files, directories, attachments, uploads and Data Exchange. Shared chapter text is built in codeunit 10035183.

### Fixed

- Refresh six recorded refusal answers in help codeunit 10035183 after the merged validation changes: Upload.Begin, Attachment.CreateLinked, DataExchange.Export.Run, Import.Run and PaymentExport.Run (#160).
- README documentation and context-sensitive help addresses now use `https://docs.bifrost.origo.is`, matching `app.json` (#160).

### Fixed (2026-10-20) - Icelandic discovery and upload refusals (#157)

- #157: translate the eight Data Exchange selection descriptions (codeunits 10035158, 10035160, 10035163, 10035164, 10035165, 10035166, 10035168, 10035187) and the closed-upload status in refusals (codeunit 10035197). Keep wire status values unchanged. Extend the mixed-language guard to reject Locked discovery labels; add exact Icelandic catalogue, committed/aborted refusal and existing JSON-string grammar regressions (test codeunits 96205, 96211 and 96213), and update the existing Icelandic expectation in test codeunit 96274.
### Fixed (2026-10-20) - Definition export contract and storage effects (#158)

- `DataExch Def Export Impl ori` (10035156) now describes the same header-default, optional inline XML and optional storage XML behavior in the English/Icelandic catalogue, overview and notes. It is registered Inbound because it can write storage; the existing type and wire shape are preserved.
- `Storage Contract Parts ori` (10035183) documents header-only requests without requiring a delivery destination and classifies Definition.Export as irreversible, explaining that header/inline reads change nothing while external writes can overwrite files and cannot roll back. `DataExch Help Get Impl ori` (10035165) reflects the same modes and permissions.
- Native tests in `DataExch Def Xfer Tests ori` (96244) cover header-only/no-storage writes, inline-only, combined inline/storage overwrite and contract direction/effects. `Attachments Build Tests ori` (96274) checks the updated exact English/Icelandic catalogue text; XLF stays synchronized.
- `DataExch Format Tests ori` (96256) renames the inherited non-temporary `TempArgument` local to `Argument`, retaining the real record, to fix CI AL 17 warning AA0237 reported on PR #163.

### Changed (2026-10-20) - All objects renumbered into the single registered range 10035135-10035234

- `app.json` declares one range, 10035135-10035234, confirmed for this app in the allocation workbook on 20.10.2026. The former blocks 10035635-10035684 and 70013500-70013549 are freed. Every table, table extension, page, page extension, codeunit, enum, enum extension, permission set and permission set extension now numbers from 10035135 per object type. Object names are unchanged.
- The 39 message-type values in Foundation's `Message Type ori` moved into the same range, which clears the AppSourceCop AS0099 findings: Storage values to 10035135-10035157 (same order), Data Exchange values to 10035158-10035173. Message-type keys, bindings and contracts are unchanged, so callers that address types by name are unaffected.
- Breaking for any database that has the app installed with the old ids: table data and stored message-type ordinals do not carry over. Uninstall the earlier build and clear its data before you install this one. No AppSource version has been published.
- Tests that pin ordinals (96204, 96211, 96274), the API surface matrix (`API-SURFACE.md`, `api-surface-objects.json`, `tools/Test-ApiSurfaceMatrix.py`) and the id notes in the README, AGENTS.md and `.claude/CLAUDE.md` use the new ids.

### Added (2026-10-19) - Restrictive permission tests for the Data Exchange pipeline types (#79)

- `Storage 79 Perm Tests ori` (96218) covers the five message types added in #150 under `TestPermissions = Restrictive`, dispatched through the public `Dispatcher ori` with fresh observer readback. Refusals: `DataExchange.Entry.Process` without write on the mapping target (`PermissionDenied` naming the definition, no marker), `DataExchange.Entry.Delete` without `Data Exch.` mutation and without `Data Exch. Field` mutation, `DataExchange.Definition.Import` without definition mutation (valid exported XML under a new code installs nothing), `DataExchange.PaymentExport.Run` without `Gen. Journal Line` mutation (line not marked, no entry, no credit transfer register) and `Storage.Upload.CommitToDataExchange` with both product roles but no `Data Exch.` or `Data Exch. Field` mutation (session stays open with its chunk bytes). Each denial asserts the table id in `received`.
- Positive minimum-role scenarios: Entry.Process with `BIFROST DataExch ori` plus write on the target table only; Entry.Delete and CommitToDataExchange with `BIFROST DataExch ori` (and `BIFROST Attach ori`) plus standard `Data Exch.`/`Data Exch. Field` mutation; Definition.Import with `BIFROST DataExch ori` plus standard mutation of the five definition tables. PaymentExport.Run has no positive scenario here (it needs a bank account with a payment export format and the base-app export).
- Test permission sets `Storage79 DxWr ori` (96223), `Storage79 DxRows ori` (96224) and `Storage79 DxDef ori` (96247) supply only the standard Business Central table grants. `test/permissions-79.md` lists the five types and the current Foundation 28.0.3.530 / application 28.3.0.0 inputs.
### Documentation (2026-10-19) - release candidate facts refreshed (#77, #81, #83)

- The AppSource working package (`app/docs/appsource`), `API-SURFACE.md`, the README and `.claude/CLAUDE.md` now name the current candidate: main `304a1c2`, CI/CD run 39276099802 green (Default, Test with 354 executed / 0 failed / 0 skipped, Deploy to Bifrost), Default package 28.0.0.109 with empty `InternalsVisibleTo` and Bifrost Foundation 28.0.3.530 as its only dependency, application 28.3.0.0 and 39 message types.
- Connector text now says storage is interface-only with no connector app dependency (PR118, PR144); the proposed 28.5 connector dependencies and SFTP wording are gone. The scenario plan describes the Data Exchange types PR150 shipped instead of the old header-only boundary.
- AL-Go takes Foundation from the core GitHub release 28.0.3 (PR151); the signed NAVX gate is deferred under #78 (PR149) and open PR152 (#120) would move the candidate.
- `source-inventory.json` records the candidate in `integratedCandidate` and is regenerated at `304a1c2`. Partner Center, production signing, the 14-market validation, provider accounts and SaaS identities stay open with their named owners. No AL code changed.
### Fixed (2026-10-19) - Icelandic glossary regressions from the Data Exchange types (#72)

- Icelandic texts added by PR #135/#150 follow the #72 glossary again: Incoming Document is *skjal í innleið* (was *innkomuskjal*, 17 texts), Data Exchange Type is *gerð gagnaskipta* (was *gagnaskiptagerð*), the `Help.DataExchange.Get` description calls the types *skilaboðategundir gagnaskipta*, and the `Storage.Upload.CommitToDataExchange` keyword uses *staðfesta upphleðslu* for commit (was *ljúka upphleðslu*). One imperative was corrected (*vinndu*). English texts, wire keys and code are unchanged; the is-IS XLF is regenerated.
### Changed (2026-10-19) - Storage writes are never refused for the storage setup (#120)

- Offload, linking and alias moves on Document Attachment no longer refuse with *The installed
  attachment fields could not be verified* when Microsoft's External File Storage fields 8750-8753
  have unexpected names or types. Those fields are only mirrored: the write goes ahead and the
  mirror is skipped and logged, as it already was when the fields are missing. The mirror now also
  checks field names and types before assigning. The exact connector-version pin was removed
  earlier by PR #118; no provider, connector version or schema check refuses a write any more.

### Fixed (2026-10-19) - Data Exchange CI test failures (#150 follow-up)

- `Help.Storage.Get` names `Storage.Upload.CommitToDataExchange` in its upload table and upload flow.
- `BIFROST DataExch ori` grants execute on the base-app XMLports the Data Exchange types run (Data Exch. Import - CSV, Export Generic CSV, Export Generic Fixed Width, Imp / Exp Data Exch Def & Map), so a holder can import, export and install definitions; the restrictive #82 tests now add the product role.
- Tests follow the #24 contract: an unknown `storageCode` on `DataExchange.Import.Run` answers `RecordNotFound` without an entry (96228, 1033 and 1039), and the 20/2048 bounds test asserts that only the storage connection is refused, not a length (96226). Tests that use `asserterror` commit their fixtures first, so the rollback undoes only the call under test (the malformed upload keeps its session open).

### Added (2026-10-19) - Data Exchange import, processing, export and definition management (#24, #25, #26)

- **Generic import (#24).** `DataExchange.Import.Run` now imports the file: from `storageCode` + `path` (the stored file is only read) or from `contentBase64` (at most 1 MB, otherwise `LimitExceeded` pointing to storage), with optional `fileName` and `process`. It inserts the Data Exch. entry with the file content, runs the definition reader and answers `entryNo`, `dataExchDefCode`, `fileName`, `lineCount`, `fieldCount`, `processed` and, with `process: true`, `processResult`. The flat response and status `Accepted` are kept. A file the reader refuses answers an error and leaves no entry or field. Bank Statement Import definitions are refused with a pointer to `Finance.BankReconciliation.Create`; export definitions stay refused. A definition without a reader answers `PreconditionFailed`.
- **New type `Storage.Upload.CommitToDataExchange`** (`uploadId`, `dataExchDefCode`, `process`, `keepFileInStorage`): turns a complete chunked upload into a parsed entry; a reader error keeps the session open with its chunks; `keepFileInStorage` also writes the file to the session path as the last step.
- **New type `DataExchange.Entry.Process`** (`entryNo`, optional `mappingLineDef`): runs the definition mappings (Process Data Exch.) and answers `targets[]` with `tableId`, `tableName`, `recordsInserted`, `recordsModified` and up to 100 `recordIds`, plus `warnings[]`. An entry is processed once; intermediate-table mappings and entries of an incoming document point to the incoming document path. `process: true` on an import commits the import first, so a processing error is returned in `processResult.errors` and the entry stays.
- **New type `DataExchange.Entry.Delete`** (`entryNo`): deletes an entry and its fields; refused while an incoming document uses the entry.
- **Retention (A1/D5).** Entries created by these types are marked in the new table `DataExch Entry Link ori` (70013500, upload id, message type, storage path, processed). Business Central lets only the owning application register `Data Exch.` for retention with a filter, so the policy is registered on the marker table (default 1 month); deleting a marker deletes its entry and fields unless an incoming document uses it.
- **Generic export (#25, 3a).** `DataExchange.Export.Run` now runs a Generic Export definition over `tableId`/`tableName` with a Foundation-validated `tableView`, or over `recordIds` (1 to 1000 SystemIds), with the standard steps (data handling, validation, pre-mapping, Export Mapping, post-mapping, writer codeunit or XMLport). The external data handling step (a browser download) is replaced by delivery to storage (`storageCode` + `path` or `folderPath`) and/or `inline` (at most 1 MB; a larger file rolls the export back with `LimitExceeded`). It answers `entryNo`, `recordCount`, `path`, `contentLength` and `contentBase64`. `fileName` is now optional. Import definitions are refused; Payroll Import is no longer accepted (it was registered as a header only); payment definitions point to `DataExchange.PaymentExport.Run`; a table other than the mapping table is refused.
- **New type `DataExchange.PaymentExport.Run` (#25, 3b)** (`journalTemplate`, `journalBatch`, delivery): runs the Payment Journal export of a batch with the payment export format of its balancing bank account (SEPA credit transfer or a Data Exchange payment export format). The client download is captured, so the lines get the standard Exported to Payment File marks, the credit transfer register keeps the file and the file goes to storage or inline. The base-app export commits its own steps.
- **Definition management (#26).** New type `DataExchange.Definition.Import` installs the standard definition XML (XMLport Imp / Exp Data Exch Def & Map) from `storageCode` + `path`, `contentBase64` (at most 1 MB) or a complete chunked upload (`uploadId`); an existing code is refused unless `overwrite` is true; `newCode` installs a single definition under another code. `DataExchange.Definition.Export` additionally writes the definition XML to storage and/or inline; without a delivery it still answers the header only. `DataExchange.Definition.Delete` also refuses definitions named by the General Ledger Setup payroll import format or a currency exchange rate service (bank accounts reach a definition through Bank Export/Import Setup, already refused).
- **Data.Records write block.** `Data Exch. Field`, the definition tables (`Data Exch. Def`, line, column, mapping and field mapping) and `DataExch Entry Link ori` are blocked from generic `Data.Records.Set`, with hints naming the dedicated types.
- **Permissions.** `BIFROST DataExch ori` grants execute on the new codeunits and reads of field groupings, transformation rules and the entry marker; table writes stay with the standard Business Central permissions. `Storage Full ori` grants the new objects.
- **Help.** `Help.DataExchange.Get` describes the full pipeline, decision table and chaining; every new type has its contract chapters, keywords and Icelandic texts.
- **Tests.** New codeunits `DataExch Import Tests ori` (96242), `DataExch Export Tests ori` (96243) and `DataExch Def Xfer Tests ori` (96244), fixtures `DataExch Fixture ori` (96241), test table `DataExch Test Target ori` (96240) with mapping codeunit 96240 and `DataExch Test Big Writer ori` (96245). Tests that pinned the header-only Import.Run/Export.Run behaviour, the contract parameter counts and the type counts were updated.

### Changed (2026-10-19) - AppSource preparation

- **Version floors** match what is compiled and tested: Bifrost Foundation **28.0.3.530** (the hash-pinned package CI stages, compiles and tests against) and Business Central application **28.3.0.0** in `app/app.json` and `test/app.json`. `tools/check_build_inputs.py` enforces the new Foundation floor.
- **Contracts** (#122, #125): every `Storage.*` type that takes `storageCode` lists `RecordNotFound` (unknown connection) and `PreconditionFailed` (disabled connection) in its errors chapter; `Storage.Directory.Delete` also lists the connection-root `InvalidParameter`. Test `Scenario_Contract_ListsStorageCodeAndRootRefusals` (96228).
- **No connector minimum** (#120): `Help.Storage.Get` and the README state that any connector registered with External File Storage works, with no minimum connector version or build.
- **Icelandic** (#72): Data Exchange definition types read as Icelandic terms with the English value the caller sends (*almennur innflutningur (Generic Import)*, *launainnflutningur (Payroll Import)*, *innflutningur bankayfirlita (Bank Statement Import)*); fixed *afturköllunar-*, the *Bifröst útvistað* field name and the *no*-addressing phrase. The offload term *útvista* stays.
- **API surface** (#77): the inventory (`api-surface-objects.json`, `api-surface-procedures.csv`, `API-SURFACE.md`) is reconciled with current main; `tools/Test-ApiSurfaceMatrix.py` reports 0 errors over 81 objects.
- **AppSource listing** (#81): the Partner Center listing text, logo, screenshots and product sheet are under `app/docs/appsource/listing/`, with the help link pointing at the app's documentation page and the 28.3 requirement.

### Changed (2026-10-19) - Use registered connector interfaces

- Removed connector-ID dispatch, provider account-table inspection, metadata grants and dependencies on specific connector apps. Registered connectors own backend path rules, credentials and provider errors.
- Attachment protection now matches setups using the same registered account and canonical logical path. Reuse a registration for shared attachment locations; separate account registrations are separate scopes.
- Copy and move refuse destinations that the connector reports as existing, preventing alias self-transfers without guessing provider rules. Linked moves use an explicit source-preservation capability.
- Replaced provider-internal tests with registered-interface delegation, account isolation, generic path and failure/readback tests; added an abstraction source guard with mutation fixtures.


### Fixed (2026-10-19) - Data Exchange minimum-role refusals (#79)

- `DataExchange.Definition.Delete` checks caller definition read/mutation and reference-table reads before querying or deleting, returning structured `PermissionDenied` for missing grants. Existing deletion/reference behavior and standard BC prerequisites remain unchanged.
- `Help.DataExchange.Get` now states that `BIFROST DataExch ori` grants discovery reads, while mutation operations need additional standard BC permissions. Restrictive tests cover Definition.Export success/missing-read and read-only Definition.Delete with persisted graph readback; genuine-identity and provider acceptance remain pending.

### Fixed (2026-10-19) - SharePoint storage write preflight (#120)

- Replaced the unconditional SharePoint write refusal with public-account schema validation, decoded site/library path budgets and shared physical alias identity. Moved attachment links retain their account-relative destination; indirect metadata reads are granted through BIFROST Attach ori. Documented the declared connector minimum instead of an exact build pin. SharePoint case and encoded aliases of the same file are refused before copy/move, protecting unlinked source content.
- Added focused alias, restricted-identity, encoded-traversal and exact 400/401-character regressions. Actual provider write/readback, exact-candidate CI and UAT acceptance remain pending.

### Fixed (2026-10-19) - root-refusal localization and restricted provider reads (#125, #122)

- Root deletion retains its `InvalidParameter` refusal and raw received path before any connector call. The refusal labels now use compiler-generated translation identifiers so Icelandic callers receive the existing translated explanation, expected value and next step. The contract parameter guard can prove the typed request reads without an allow-list.
- Restored indirect read grants for the Azure Blob and Azure File Share account tables in `BIFROST Attach ori`, accidentally removed during the earlier merge. Restricted callers can resolve physical provider scopes through the existing elevated codeunit without direct access to account data.
- Updated the two protected-content regression scenarios to expect the root refusal's `InvalidParameter` code; both still verify that attachment bytes and links survive the refused delete.

### Fixed (2026-10-18) - Storage.Directory.Delete root-refusal guard and test contract (#125)

- `Storage Refusal 125 Tests ori` (96238) corrects the root-spelling test to the real contract: only a present path that canonicalizes to the connection root (`/`) reaches the root refusal. An empty or absent path is a `MissingParameter` error and a double slash (`//`) is rejected as an unsafe path, so neither is asserted as a root-refusal spelling. This removes a failing assertion introduced with the original implementation.

- `Storage Dir Delete Impl ori` (10035645) uses the shared typed readers for both declared keys. The root refusal reads its raw received path from the original request through `Storage Request Reader ori.ReadText`; its unchanged labels are declared at codeunit scope, keeping the execution procedure's request acquisition provable by the contract parameter guard.

### Changed (2026-10-16) - stored storage descriptions (#126)

- `Storage Contract Parts ori` (10035183) documents `accounts[].description` as the stored `Storage Setup ori.Description` field, returned verbatim at every LCID, including app-seeded values. No translation table, schema or data rewrite is introduced. `Storage Connector Tests` (96204) exercises account discovery at 1033 → 1039 → 1033 and checks both returned text and the unchanged stored row; existing label-description coverage checks both language directions.

### Changed (2026-10-16) - public help language and translated descriptions (#126)

- `Storage Contract Parts ori` (70013500) keeps its existing English public chapters; the proposed chapter localization is removed per Gunnar’s D7 option B and Claude’s scoped request 1792194099. Public help follows Gunnar's D7 option B: English-only at both 1033 and 1039. `Storage Msg Conformance Tests` (96211) checks identical non-empty public contracts for all 34 types at 1033 → 1039 → 1033 and verifies that help restores the caller's language. App-supplied Storage response/discovery descriptions remain bilingual; stored descriptions remain verbatim. The direct envelope and public aggregation checks enforce English help; three-part-name coverage remains.



# Changelog

All notable changes to Bifrost Attachments are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this app uses
Business Central release versioning (`major.minor.build.revision`).

## [Unreleased]

### Added (2026-10-16) - Data Exchange Phase 2 incoming documents (#23)

- `Storage.Upload.CommitToRecord` (IncomingDocument) and `Storage.Attachment.CreateLinked` accept optional `dataExchangeType`, `process` and `vendorNo`. An unknown type is refused before any write and leaves the upload session Open (AC01, AC03, AC04).
- Isolated codeunit `DataExch Inc Doc Proc ori` (70013532) runs `Incoming Document.CreateDocumentWithDataExchange` after `Commit()`, so a processing failure leaves the incoming document. Success stays `Success` with `processed`, `createdDocument` and `processErrors[]` (AC02). Process errors are read from `Error Message.Message`; the removed `Description` field is not used.
- `Data.Records.Set` cannot write `Incoming Document."Data Exchange Type"` (field-level, nextStep `Storage.Upload.CommitToRecord / DataExchange.Type.Set`) or `Data Exchange Type` rows (table-level, hint `DataExchange.Type.Set`) (AC07). The write-restriction subscribers take the `Force` parameter from pinned Foundation `28.0.3.530`. Force does not reopen those tables or fields.
- `BIFROST Attach ori` grants Incoming Document RM / Incoming Document Attachment RIMD and execute of the processor. `BIFROST DataExch ori` executes Type.Set and the processor; Data Exchange Type table write stays off that set so it remains the #79 discovery role. Storage Full does not grant Data Exchange tables (AS0110).
- Tests: `DataExch Phase2 Tests ori` (96237). AC04 also calls `Incoming Document Attachment.GetContent` after `CreateLinked` with and without `process`, requires the local blob to be empty, and requires the served bytes to match the stored file. AC06 remains Tester sandbox verification after merge/UAT.
- `api-surface-objects.json` and `API-SURFACE.md` include codeunit 70013532 and the current hashes of the changed shipping files. The procedure CSV line-number snapshot was not rebuilt.

### Fixed (2026-10-16) - explicit import references and non-empty directory refusals (#122)

- `Storage Contract Parts ori` (70013500) describes `DataExchange.Import.Run` references precisely: `storageCode` and `path` receive syntax checks, but no storage/file lookup occurs, neither reference is stored on the entry header, and no file content is read. This selects issue #122 AC01's documentation alternative and preserves the existing header-only behavior.
- `Storage Request Mgt ori` (10035662) checks files and subdirectories before deleting a directory. A non-empty directory returns localized `PreconditionFailed` details identifying `path`, the empty-directory precondition and a recovery step; its contract documents that refusal. Linked-attachment checks remain first. `Storage Refusal122 Tests ori` (96228) covers unknown import references in LCIDs 1033/1039, contract wording, files, child directories, base paths and empty-directory success. Test execution evidence is recorded separately.
- `Storage Refusal122 Tests ori` (96228) restores the test runner's original permissions before creating each owned fixture and inserts the temporary message argument before reading its response Blob, retaining restrictive actor checks. Failed import assertions include the bounded response for the self-created request so an earlier dispatch refusal is diagnosable.

### Fixed (2026-10-14) - safe publisher telemetry (#121)

- `Storage Attachment Mgt ori` (10035635) logs a fixed native-field assignment failure code and the set/clear operation instead of raw error text. `BFA-EXTSTOR-01` and the attachment system ID remain stable.
- `Storage Takeover ori` (10035676) removes the company name and free-text error dimension from `ORI-BIF-0002`. It retains the table ID and lifecycle phase and adds fixed read/write permission-denial codes and the takeover operation. Caller behavior and the session-local skip diagnostic remain unchanged.
- `Storage Telemetry121 Tests ori` (96227) checks the bounded metadata fields, offload/restore operation distinction and read/write denial categories. No public message contract or user-facing label changes.


### Fixed (2026-10-14) - native refusal diagnostics and published help evidence (#70, #79, #82)

- `DataExch Refusal82 Tests ori` (96226) includes bounded response status/code and collected-error counts in failed response assertions. Rollback checks, including the later delete in the chained import/delete case, report an unexpected returned response while still requiring the exact injected fault and unchanged state readback. `Storage 79 Perm Tests ori` (96218) reports the refusal code when its real-dispatch role canary fails. No assertion, permission or licensing requirement is relaxed; the retained 268/212/56/0 owned result remains failed until a supported exact-tip rerun.
- Attachments help pages are published through businesscentralal/bifrost PR100. At docs main `af179cc00f2842a15d8ea9bace890ae51031c171`, the unmodified `Test-HelpLinks.ps1` checks 7 pages with 0 problems in both locale trees; the 10 EN/IS help and landing URLs return HTTP 200. These are help checks, separate from native/UI/MCP acceptance.

### Fixed (2026-10-13) - help guides, Data Exchange contracts and refusals (#69, #70, #72, #75, #76, #77, #81, #82, #115)

- `Help.Storage.Get` and `Help.DataExchange.Get` return a Markdown guide instead of an empty string: getting started, every shipped message type, chunked uploads, linked files, errors and permissions; the Data Exchange guide covers the pipeline, a decision table and chaining (#115). `Help.DataExchange.Get` has a translated description.
- Data Exchange contracts report `permissionSet = BIFROST DataExch ori` (storage types keep `BIFROST Attach ori`), use a Data Exchange envelope subject instead of the storage wording, and their preconditions no longer claim that `DataExchange.Import.Run` uses storage (#115).
- `DataExchange.Definition.Export` uses the shared contract chapters and the structured reader: a missing, wrong-typed, overlong or unknown `code` is refused with `MissingParameter`, `InvalidParameterFormat`, `InvalidParameter` or `RecordNotFound` instead of a plain error or a truncated code, and `type` is the enum name instead of `Format()` (#82). Its description no longer promises an export for reinstall. The flat response shape `{status, code, name, type}` is unchanged.
- `DataExchange.Export.Run` describes what it does: it creates a Data Exch. entry and does not run the export or write to storage.
- The four Data Exchange mutations (`Type.Set`, `Import.Run`, `Export.Run`, `Definition.Delete`) refuse non-object `data` in `ExecuteBifrostTask` and read the request with `GetRequestJson()`, and `Entry.List`/`Entry.Get` read `skip`/`take` themselves with Foundation's defaults (skip 0, take 100, 0 means 100, above 1000 refused). Behaviour is unchanged; `tools/Test-ContractParameterKeys.ps1` now passes with an empty allow-list (#69).
- Removed: the unbound codeunits 70013544 `DataExch Entry Del Impl ori` and 70013545 `DataExch Def Import Impl ori`. No message type was bound to them (they belong to the parked roadmap #24/#26); both ids are retired, not reused.
- Upgrade: enums `Storage Attachment Target ori` (10035635) and `Storage Upload Status ori` (10035637), the `Storage Setup ori` (10035636) procedures `ClearFileAccount`, `HasFileAccount`, `TestConnection` and the `Storage Account Lookup ori` (10035635) procedures `SetConnector`, `GetSelectedAccount` are Internal. There is no published Attachments baseline (#83), so no consumer is affected (#77). `API-SURFACE.md`, `api-surface-objects.json` and `api-surface-procedures.csv` are refreshed.
- The mirrored external path check on Document Attachment compares canonical paths, so a slash variant of a linked path no longer persists Stored Internally (#75).
- Azure Blob and File Share writes work on every installed connector build. They were refused with `PreconditionFailed` ("provider information that has not been verified") unless the connector was exactly 28.5.54151.55751; the account table, field numbers, names and types are still verified before any read (#75). `Storage Integrity 75 Tests ori` (96225) adds a regression test.
- Take-over telemetry: the skip event no longer says "at install", carries a `phase` dimension (install, upgrade or manual) and says that the take-over is retried on the next upgrade; the two probe texts are named as telemetry (#76, #72). `tools/Test-MixedLanguageLabels.ps1` passes.
- The generator notes in `StorageTakeover.Codeunit.al`, `AGENTS.md` and `.claude/CLAUDE.md` point at the real archive (`D:\Git\Private\_bifrost-migration-archive\hnitbjorg`) and state which parts are hand-maintained (#72).
- `app.json` points `help`, `contextSensitiveHelpUrl`, `EULA` and `privacyStatement` at `docs.bifrost.origo.is`, the same contract Foundation ships; the release checklist and source inventory follow (#70, #81). EULA and privacy answer 200. The Attachments help publication and current HelpLinks result are recorded in the 2026-10-14 entry above.
- `app/docs/appsource/source-inventory.json` is regenerated from the current source (#81): the 06.10 inventory still listed renamed files and the duplicate ordinals 70013516/70013519. `tools/generate_source_inventory.py` rebuilds the derived fields from a commit, refuses duplicate message-type ordinals or names, and `--check` reports a stale inventory; `tools/tests/test_source_inventory.py` covers it.
- `test/AppSourceCop.json` declares the `ori` affix so CodeCop AA0215 accepts suffix-free test file names.
- Changed contract and help objects: `Storage Help Get Impl ori` (10035655), `DataExch Help Get Impl ori` (70013521), `Storage Contract Parts ori` (70013500), `Data Exchange Query ori` (70013520), `DataExch Def List Impl ori` (70013522), `DataExch Def Get Impl ori` (70013523), `DataExch Type List Impl ori` (70013524), `DataExch Def Export Impl ori` (70013536), `DataExch Type Set Impl ori` (70013531), `DataExch Import Run Impl ori` (70013540), `DataExch Export Run Impl ori` (70013534), `DataExch Def Delete Impl ori` (70013543), `DataExch Entry List Impl ori` (70013525), and `DataExch Entry Get Impl ori` (70013526).
- Changed storage objects: `Storage Attachment Subscr ori` (10035636), `Storage Ext File Impl ori` (10035661), `Storage Request Reader ori` (10035682), and `Storage Takeover ori` (10035676).
- Changed test objects include `Data Exch Discovery Tests` (96213), `Storage Native Fields Tests` (96217), `DataExch Refusal82 Tests ori` (96226), and `Attachments Build Tests ori` (96274).
- Tests: Definition.Export refusals and header (96226), Entry.List paging defaults, help guide coverage of every registered type, Data Exchange permission set and subject (96213), inner double slash / backslash / dot segment refusals (96225), the canonical mirrored path (96217); the build tests (96274) drop the removed codeunits.

### Fixed (2026-10-13) - compiler catalog measurement capacity (#109)

- `tools/appsource_gate.py` and `tools/AppSourceBuildGate.md`: give the complete compiler catalog and alias normalization a finite 180-second window after the BC28.5 Windows runner exceeded the former 60-second window. Individual package and app-cache measurements remain limited to 60 seconds. Package counts, disk bytes, expanded bytes, entry limits and conflict refusal are unchanged; normalization enforces the existing expanded-work bound before removing aliases. No AL objects or IDs change. `tools/tests/test_symbol_policy.py` covers the separate deadlines and expanded-work enforcement.

### Fixed (2026-10-13) - missing Icelandic labels (#109)

- Add the ten missing is-IS translation units generated from the existing bilingual labels in `Data Exchange Query ori` (70013520), `Storage Attachment Mgt ori` (10035635) and `Storage Request Reader ori` (10035682). Existing translation units are unchanged.

### Fixed (2026-10-13) - Default build verification (#109)

- `tools/appsource_gate.py` preserves both rejected duplicate compiler symbol inputs in bounded diagnostics, documented in `tools/AppSourceBuildGate.md` and covered by `tools/tests/test_symbol_policy.py`.
- `.AL-Go/settings.json` adds `.github/workflows/**` to `fullBuildPatterns`; `tools/Test-BifrostPipeline.ps1` asserts that workflow and guard changes run Default/Test.
- `tools/tests/test_appsource_gate.py` exercises the rejection-receipt hash-I/O failure with a valid NAVX package after compiler-symbol normalization validates package headers first. Both receipt-write and hash-I/O failures retain the original gate refusal. No AL objects or IDs change.

### Changed (2026-10-13) - API surface inventory provenance

- Refresh 13 stale file hashes in `api-surface-objects.json` and add `hashSourceSha` (`079378953494ce569db7d1139543955dc6843c73`) to record hash provenance separately from the reviewed inventory decisions. Update `API-SURFACE.md` with the provenance note. No AL objects or IDs change.

### Fixed (2026-10-12) - compiler symbol filename aliases

- The AppSource before-compile gate treats a compiler-symbol filename alias as one package when the bytes match, the package entries match, a ReadyToRun wrapper embeds that package, or the same app id and version has the same SymbolReference and canonical compiler manifest. The versioned filename is kept. Build timestamps and TRANSLATIONFILE/LCGTRANSLATIONFILE packaging flags are not compiler conflicts. A different symbol reference, compiler manifest, or version still fails, and no alias is removed in that case. The app-symbol cache still rejects every duplicate. No AL objects or IDs change.
- The Current compiler catalog Base Application 28.5.54151.55751 (SHA256 a2e638554f9c97d37f760d6ab42703e1ed136fd229676e79bb1d1a8224a23d23, 98891185 disk bytes) is an exact measured ReadyToRun profile. That wrapper and its embedded app allow 16384 entries and 512 MiB expanded. The embedded app has 8602 entries and 373064901 expanded bytes; the wrapper adds 261371054. A compiler-catalog copy of that package is not charged again against the app-cache 512 MiB expanded bound. Package count and disk bytes still include the copy. When the Foundation TestApps package is extracted onto the approved Apps filename, BeforeCompile restores the pinned Apps bytes (28.0.3.530, zero friend grants) before the symbol cache is read. Any other Foundation hash still fails and is not replaced.

### Changed (2026-10-12) - pin the Current compile artifact to BC 28.5

- The Current AL-Go build and `.github/Test Current.settings.json` resolve artifacts from `/sandbox/28.5.54151.55751/w1/latest` (one leading slash, so storage stays the default). The pin selects the compiler artifact only. The COSMO Alpaca test container is unchanged. `.github/AL-Go-Settings.json` is unchanged. Next Minor and Next Major keep their workflow artifact overrides. Runtime 17.0 and application/platform 28.0.0.0 are already set in `app.json`; the app version is unchanged. PostCompile reads the Windows compiler from `compiler/extension/bin/win32` when that file's version equals the compiler banner. A Linux runner uses `bin/alc` and, when the executable has no file version, the banner printed as `Microsoft (R) AL Compiler version`. The compiler package.json version is not that banner. BcContainerHelper 6.1.19 stamps `SourceCommit` and `BuildUrl` only when the compiler file version is at least 12.0.12.41479. A Linux `alc` has no PE file version, so the compile callback supplies that threshold and the manifest stamps are written. PostCompile hashes the helper script when that patched command has no file path.

### Changed (2026-10-12) - Data Exchange permissions

- Upgrade: permissionsetextension 10035635 `Storage Full ori` no longer grants the eight Data Exchange tables. AppSourceCop AA0050 and AS0110 reject those grants on a permission set extension. Holders of `BIFROST Full ori` who read or change Data Exchange data need permissionset 70013548 `BIFROST DataExch ori` assigned as well. The tables stay on that assignable set.
- A missing required parameter now includes `expected` and `nextStep`. Codeunit 10035682 `Storage Request Reader ori` collects that shape. Discovery reads in codeunit 70013523 `DataExch Def Get Impl ori` and codeunit 70013526 `DataExch Entry Get Impl ori`, and writes in codeunit 70013534 `DataExch Export Run Impl ori`, codeunit 70013540 `DataExch Import Run Impl ori`, codeunit 70013531 `DataExch Type Set Impl ori` and codeunit 10035635 `Storage Attachment Mgt ori`, answer `PermissionDenied` before the platform throws.

### Fixed (2026-10-12) - BC 28.5 test contracts

- Test message-argument buffers named `TempArgument` are temporary records, which CodeCop AA0237 requires.
- Data Exchange related chapters use Foundation `RelatedEntry` objects. Plain strings were read as message type "". `DataExchange.Export.Run` names `Storage.File.Create`. `DataExchange.Definition.Export` names `DataExchange.Definition.List`. `DataExchange.Definition.Import` is not a registered message type. The mutation envelopes include `messageType` on codeunit 70013543 `DataExch Def Delete Impl ori`, codeunit 70013536 `DataExch Def Export Impl ori`, codeunit 70013534 `DataExch Export Run Impl ori`, codeunit 70013540 `DataExch Import Run Impl ori` and codeunit 70013531 `DataExch Type Set Impl ori`. Type.List rows keep the seven shipped fields. A negative `skip` is `InvalidParameter` on parameter `skip`. Codeunit 70013520 `Data Exchange Query ori` reports `%1 must be zero or greater.` when the parsed integer is below zero. A value that is not an integer stays `'%1' must be an integer.`
- Icelandic refusals go through `EnqueueAndProcess` with the language id. `Execute` resets the session to the Foundation setup language, so `GlobalLanguage` alone came back in English. The fileName refusal text is the current label. Alias fixtures delete the committed `X75ALIAS` setup and its links before the next test. A missing file account on the setup card is committed before the expected error, so the Icelandic pass still finds the row.
- `Lang Setup Read ori` (96235) and the `Setup ori` read on `Storage79 Test ori` (96218) are temporary test workarounds for core issue https://github.com/OrigoSoftwareSolutions/bc-origo-bifrost-core/issues/959. Remove them once that fix ships. `Dispatcher ori.Execute` reads Foundation `Setup ori` through `GetDefaultLanguageId`, and a `Permissions` property does not grant that cross-app read. Story 79 mock readback includes the connection base path. An empty upload commit is persisted before the refusal so the session remains. The native-mirror failure fixture keeps a leaf file name, and the test expects that error so it can check the rollback. Abort discards the session.
- Changed test codeunits: 96213 Data Exch Discovery Tests, 96226 DataExch Refusal82 Tests ori, 96218 Storage 79 Perm Tests ori, 96206 Storage Attach Record Tests, 96203 Storage Attachment Field Tests, 96204 Storage Connector Tests, 96216 Storage Contract Batch2 Tests, 96212 Storage Error Response Tests, 96225 Storage Integrity 75 Tests ori, 96214 Storage Link Guard Tests, 96217 Storage Native Fields Tests, 96207 Storage Setup Page Tests and 96205 Storage Upload Tests.

### Fixed (2026-10-12) - offloaded document attachment reads

- Offloaded document-attachment reads stay on the Bifrost link when External Storage - Document Attachments is installed. That module claims a row when Stored Externally is set, Stored Internally is not, the media is empty and the external path is filled, and it does not look at IsHandled. The read marks Stored Internally only in memory so the Microsoft subscriber leaves the bytes alone. Codeunit 10035636 `Storage Attachment Subscr ori` writes the persisted false back before Modify, including Modify(false), so a read and a later save leave the stored row unchanged. Test codeunit 96217 `Storage Native Fields Tests` covers that read, both Modify calls, and a Microsoft-offloaded row with no Bifrost link. A Microsoft-offloaded row with no Bifrost link is not rewritten. On the BC 28.0 test container that module does not subscribe to OnBeforeHasContent, so HasContent stays false and the stored flags, path, empty media and missing link are unchanged after the read and after Modify.
- Codeunit 10035636 `Storage Attachment Subscr ori` clears that in-memory Stored Internally mark on insert when a Bifrost link exists for the record SystemId or, after Insert assigns a new SystemId, for the mirrored external path. TransferFields from a just-read record followed by Insert therefore stores the persisted false. Rename only writes the primary key and does not run OnInsert or OnModify, so it cannot store the mark. Test codeunit 96217 `Storage Native Fields Tests` covers that insert.




### Fixed (2026-10-10) - UAT dependency installation (#109)

- UAT feature-app deployment uses the Foundation app already deployed by its own pipeline in Dev scope, avoiding an unauthorized AppSource Foundation installation. `.github/AL-Go-Settings.json`: `DeployToBifrost.DependencyInstallMode = "ignore"`. AppSource delivery is unchanged; no AL objects or IDs change.

### Fixed (2026-10-08) - build gate completion and rejection custody (#78)

- Require the native action's exact completion marker before permitting compilation while preserving exact Foundation candidate identity, hash and provenance checks. Pin artifact lookup to workflow version `1.0.3.530`, containing app `28.0.3.530`. Rejection receipts prioritize the package that failed parsing, including failures beyond the 128-item diagnostic cap. Native callback and genuine-package mutation regressions cover silent success and retained offending bytes. Failure-receipt workflow upload remains with the pipeline owner for infrastructure review. No AL objects or IDs change; actual runner manifest diagnosis, Windows trust and product/runtime verification remain pending.

### Fixed (2026-10-07) - bounded build-input evidence (#78)

- Separate the complete compiler catalog from the resolved app cache in `tools/appsource_gate.py`, stream bounded NAVX hashes/CRC checks, and compare genuine helper additions with dependency resolution. Keep complete sanitized measurements and explicit failure truncation. No AL objects or IDs change. Add an internally reviewed exact-hash BC29 Base Application resource profile and exact immutable Apps530 Foundation candidate/staging profile; retain523as a separate controlled fixture and reject the same-version TestApps collision. Exercise every manifest identity field with genuine Base and Foundation bytes, and align the documented catalog/cache and profile limits. Pipeline/signing settings and actual Windows runner/runtime/trust gates remain unchanged.


### Fixed (2026-10-07) - selective Data Exchange localization (#72, #74)

- Localize discovery text in `DataExch Type Set Impl ori` (70013531), `DataExch Export Run Impl ori` (70013534), `DataExch Def Export Impl ori` (70013536), `DataExch Entry Del Impl ori` (70013544) and `DataExch Def Import Impl ori` (70013545), plus six existing refusal labels in Definition Export, Definition Import and Entry Delete. `Attachments Build Tests ori` (96274) asserts exact discovery text in English and Icelandic; `Storage Setup Page Tests` (96207) orders Record declarations before TestPage without changing assertions. Eight TypeSet/ExportRun execution contexts remain deferred. Compiled shipping translations and runtime verification remain pending.

### Fixed (2026-10-07) - registered parameter metadata (#69)

- Delegate parameter chapters in `DataExch Type Set Impl ori` (70013531), `DataExch Export Run Impl ori` (70013534) and `DataExch Def Export Impl ori` (70013536) to `Storage Contract Parts ori` (70013500), documenting the shipped optional `description` and JSON string types without changing wire keys or execution. `Storage Contract Batch2 Tests` (96216) asserts exact registered parameter counts, types, requiredness and uniqueness. The tests also verify replacement of stale metadata and the canonical `error` property for single/collected bilingual refusals; runtime verification remains pending.

### Fixed (2026-10-07) - duplicate Data Exchange type-list contract case

- Remove the redundant `DataExchange.Type.List` response branch from `Storage Contract Parts ori` (70013500), preserving the localized `count` and `types` fields returned by `Data Exchange Query ori` (70013520). `Storage Contract Batch2 Tests` (96216) covers unique typed response metadata, a deterministically empty parameterless request and exactly two seeded public-dispatcher rows with integer count, array shape and row contents. Full company rows are preserved/restored in the owned disposable test company; runtime verification remains required.

### Fixed (2026-10-07) - canonical compilation and regression fixtures (#74)

- Isolate `Attachments Build Tests ori` (96274) fixture keys across dispatcher calls, create valid Data Exchange header/line/field relationships for the direct license-refusal check, and use standard XMLport 1225 exported XML for the import-refusal fixture. Preserve all response and persisted-state assertions; runtime verification remains required.
- Persist the two license-refusal fixtures in `Attachments Build Tests ori` (96274) before `asserterror`, so error rollback cannot remove their setup. Preserve license and row-content assertions, verify the exported definition remains, and delete only each test's fixture afterward. Amended runtime verification remains pending.

### Fixed (2026-10-06) - main AL compile failures after #68 and #73

- Restore Microsoft symbol resolution in `Storage Data Restriction ori` (10035663), `DataExch Type Set Impl ori` (70013531), `DataExch Export Run Impl ori` (70013534) and `DataExch Def Export Impl ori` (70013536) by importing the namespaces that own their tables.
- Remove codeunit ID collisions: `DataExch Entry Del Impl ori` uses 70013544 and `DataExch Def Import Impl ori` uses 70013545. Existing Help Get (70013521) and Type List (70013524) keep their IDs. Correct colliding message-type ordinals in `DataExch Import MsgType ori` (70013511, Import.Run 70013522) and `DataExch DefDel MsgType ori` (70013514, Definition.Delete 70013523); message names and implementation bindings stay the same.
- Use standard XMLport 1225 (`Imp / Exp Data Exch Def & Map`) for the existing unregistered `DataExch Def Import Impl ori` (70013545), retaining UTF-8 input. Protect both `Data Exch.` incoming-document relationship fields in the existing unregistered `DataExch Entry Del Impl ori` (70013544), including stale pointers.
- Shorten enumextension 70013519 to `DataExch Export MsgType ori`; retain `DataExchange.Export.Run` ordinal 70013519, its locked caption and all interface bindings. Align touched AL filenames with their declared names.
- Adopt `Attachments Build Tests ori` (96274) from PR87 with its five existing contract/dispatch tests, and add registered-message persisted-state and unlicensed direct-interface regressions. Correct the three `Force=false` calls in `Storage Link Guard Tests` (96214) and `Storage Upload Tests` (96205), and align dispatcher response buffers with Foundation's `Text[100]` signature. No test-only registration or licensing bypass is added; complete licensed direct-interface/runtime verification remains pending.
- Add `tools/Test-UniqueObjectIds.ps1` to detect duplicate object IDs and duplicate value ordinals across extensions of the same enum, with synthetic positive and negative cases. The free-ID ledger in `.claude/CLAUDE.md` records the repaired allocations.

### Fixed (2026-10-06) - compilation inputs (#74)

- Resolve Microsoft Data Exchange tables through `System.IO` in `DataExch Type Set Impl ori` (70013531), `DataExch Export Run Impl ori` (70013534), and `DataExch Def Export Impl ori` (70013536).
- Add `Attachments Build Tests ori` (96274) for existing Data Exchange dispatch, stored results, and refusal paths. Add a build-input guard for duplicate object IDs, overlapping enum ordinals, unallocated IDs, self dependencies, and the Foundation 28.0.1.0 floor, with synthetic regression fixtures.


## [28.0.0.4] — 2026-10-07

### Fixed

- `Storage Contract Parts ori` (70013500) removes unused storage requirements from Data Exchange queries and record uploads, documents conditional attachment sources and accepted address aliases, and adds shared shipped Data Exchange mutation chapters for integration by #82.
- `Data Exchange Query ori` (70013520) collects malformed filters, flags, dates and paging values before querying, refuses overlong codes and page sizes above 1000, preserves the zero/default page size of 100, and returns localized actionable error details.
- Read/query discovery wording is localized in `DataExch Def List Impl ori` (70013522), `DataExch Def Get Impl ori` (70013523), `DataExch Type List Impl ori` (70013524), `DataExch Entry List Impl ori` (70013525), and `DataExch Entry Get Impl ori` (70013526). `Storage Contract Batch2 Tests` (96216) adds #69 contract and full-dispatch regression coverage; exact-tip execution and final XLF integration remain verification gates.


### Fixed (2026-10-06) - retry skipped legacy take-over on upgrade (#76)

- `Storage Link Upgrade ori` (10035683) retries the permission-probed `Storage Takeover ori` (10035676) on every company upgrade, before checking the orphan-purge tag. A denied probe remains telemetry-only; a later permitted upgrade can copy legacy data and re-grant roles. Existing destination data and assignments retain the take-over routine's preservation rules. Generated mapping and grant code are unchanged.
- `Storage Takeover Probe Tests` (96210) covers tagged and untagged upgrades, both legacy read-denial paths, denied-then-permitted role re-grant, idempotent retry and populated destination preservation with the existing probe seam. Untagged denial still purges only invalid links and records the purge tag; later retries preserve that one-time boundary. Absent-legacy no-op fixtures explicitly require no residual legacy roles. Genuine restricted-identity install/upgrade and legacy-data lifecycle certification remain required; seam tests do not certify permissions.

### Fixed (2026-10-06) - localized storage refusals (#72)

- Translate response prose and expected-value conjunctions in `Storage Upload Mgt ori` (10035665), `Storage Attachment Mgt ori` (10035635), and `Storage Request Mgt ori` (10035662), preserving embedded wire tokens.
- Harvest the existing Icelandic connection-test messages into source comments in `Storage Setup ori` (table 10035636). Add bilingual dispatch regression cases to `Storage Error Response Tests` (96212) and setup-action TestPage cases to `Storage Setup Page Tests` (96207).
- Correct the agent instructions to locate the archived Foundation takeover generator; generated takeover source remains subject to its separate owner and generator approval.

### Fixed (2026-10-06) - attachment path integrity (#75)
- #75 source continuation: `Storage Ext File Impl ori` (10035661) validates verified Azure account metadata and Blob/File Share address budgets; `Storage Request Mgt ori` (10035662), `Storage Request Reader ori` (10035682) and `Storage Attachment Mgt ori` (10035635) preserve case, protect disabled/root/account aliases, derive each moved link's relative path and check installed native field capacity. External linked moves and unresolved provider capabilities remain explicitly fenced in this incomplete draft; runtime and provider recovery are not certified. `Storage Integrity 75 Tests ori` (96225), `Storage Mock Impl` (96200) and `Storage Mock State` (96201) add real-operation alias and copy-fault readbacks plus provider boundary validation tests.

- `Storage Request Mgt ori` (10035662), `Storage Request Reader ori` (10035682) and `Storage Ext File Impl ori` (10035661) use a shared outer-slash identity, reject unsafe paths, and validate complete base-prefixed addresses. Raw create/copy/move and upload commit refuse attachment-backed destinations with an actionable error; copy/move onto the same canonical source is also refused.
- `Storage Attachment Mgt ori` (10035635) matches legacy slash-spelled links, validates generated offload paths and complete filenames before writes, and prepares link/native path updates before a remote move. `Storage Upload Mgt ori` (10035665) validates names and generated paths before inserting a session and rechecks linked targets before commit.
- `Storage Mock Impl` (96200), `Storage Mock State` (96201) and `Storage Integrity 75 Tests ori` (96225) exercise slash/base resolution, protected destinations, retained upload sessions, path/name boundaries and pre-write connector failure rollback. Runtime verification and provider-specific limit/case policy remain release blockers; this entry does not certify AppSource readiness.

- `DataExch Import Run Impl ori` (70013540) and `DataExch Def Delete Impl ori` (70013543) collect complete input refusals before changing data. `Storage Request Reader ori` (10035682) adds strict mutation readers that reject wrong JSON types, raw values beyond their bounds, and code spellings that Business Central would uppercase or trim. Import remains header-only and deletion preserves reference checks and standard triggers (#82).
- `DataExch Refusal82 Tests ori` (96226) adds dispatched happy/error/boundary, reference readback and postwrite rollback tests for these two operations. ExportRun/TypeSet integration and runtime acceptance remain separately gated; this source change is not release certification.


### Added (2026-10-07) - restricted-role regression preparation (#79)

- Test codeunit `Storage 79 Perm Tests ori` (96218) adds 28 `TestPermissions = Restrictive` regressions for the setup card, setup I/M/D refusal, account discovery, files/directories, upload state and bytes, native creation/offload/open/restore, and shipped Data Exchange discovery/read/write denial. Dedicated test permission sets `Storage79 Test/Setup/Source/Target/Link ori` (96218–96222) and `Storage79 Entry/Column/Def/Field/FldMap/Line/Map/Type ori` (96227–96234) isolate the effective grants without changing product roles. The test app declares its Microsoft Permissions Mock dependency.
- `test/permissions-79.md` records the least-role matrix, actual Foundation API role union, observer versus actor phases, and outstanding canonical PR84, genuine SaaS/provider/legacy and release gates. All existing broad disabled suites are preserved. These are authored regressions; runtime verification is pending, and they do not certify real identities or provider permissions.

### Changed (2026-10-07) - AppSource build evidence (#78)

- Add bounded immutable Foundation Apps/TestApps staging, deterministic helper-file selection, substitution/stale-receipt checks and sanitized rejected-input receipts. Preserve signed Apps bytes and remove only the exact Foundation product collision from test inputs. Genuine collision fixtures cover both download orders and modes; PR91 pipeline application and real verification remain blocked. No AL objects or IDs change.

- Enable CodeCop, UICop and test-app analyzers with `failOn=warning`; add compiler/package hooks and tooling that reject incomplete compiles, wrong inputs, stale receipts and surviving compiled Default friend grants. Preserve the exact Test friend and existing signing policy. Integrate PR87's hash-pinned allocation/dependency guard and all eight regressions. No product AL objects or IDs change. Workflow application, actual product/runtime verification and release readiness remain blocked pending PR84 and infrastructure approval; see `tools/AppSourceBuildGate.md`.

## [28.0.0.4] — 2026-10-06

### Fixed (2026-10-07) - API audit attribution (#77)

- Distinguish provider table `Storage Setup ori` (10035636) from UI page `Storage Setup ori` (10035637); label consumer counts as bounded lexical matches and guard matrix identity/attribution. Preserve all AL access and the publication/registration hold.

### Added (2026-10-06) - AppSource API audit (#77)

- `API-SURFACE.md` and the object/procedure inventories record the shipped AL contract and consumers. `Storage Connector ori` (interface), `Storage Type ori` (enum 10035636) and `Storage Setup ori` (table 10035636) remain public; the provider enum remains extensible. Proposed access reductions for `Storage Attachment Target ori` (enum 10035635) and `Storage Upload Status ori` (enum 10035637) are held pending authoritative publication/baseline and consumer evidence. No AL surface or IDs change.
- Release checklist #83 must obtain authoritative registration for both 10035635–10035684 and 70013500–70013549 plus the `ori` affix. Source declarations and catalog absence do not establish registration. Product/test compilation and runtime verification remain dependent on current-main repair #74 and a usable Foundation package.


### Changed (2026-10-07) - AppSource working-material evidence (#81)

- Refresh the approved internal submission workspace with Foundation 28.0.2.523 provenance, source/asset hashes and issue/PR input owners. Preserve immutable internal-QA and explicit release gates for formal scenarios and the smoke dry-run. No AL objects or IDs changed.

### Added (2026-10-06) - AppSource submission planning (#81)

- Add the Attachments release checklist, independent scenario coverage plan, source market inventory and gated validator sandbox smoke script in `app/docs/appsource/`. Formal scenarios await internal QA. No AL objects or IDs changed.
- Record Gunnar's confirmed new-offer plan: Attachments has no Partner Center offer or existing product ID. Keep `deliverToAppSource` unconfigured until separately authorized offer creation supplies the genuine Attachments ID; creation, submission and publication remain outside #81. No AL objects or IDs changed.

### Changed (2026-10-05) - align with Bifrost Foundation 28.0.1

- The Foundation dependency floor is **28.0.1.0** in `app/app.json` and `test/app.json`, the same floor Bifrost Language Models uses for Foundation 28.0.1. Every 28.0.1.x build is accepted.
- Every table and page now declares `Extensible`. The ones nothing extends are `Extensible = false`; opening one later is non-breaking. `Storage Type ori` stays `Extensible = true` because connector apps extend it.
- `tools/` carries Foundation's source guards (copied from the Language Models alignment, pointed at this app). `Test-HelpLinks` defaults to `attachments`. The Source Guards workflow runs the checks that already pass on this app: no call stack in answers, validated table views, no obsolete, permission coverage, and Icelandic keyword counts. Contract-parameter and mixed-language guards are in `tools/` but not in the workflow yet: shared contract chapters declare keys list types do not read, and several Locked telemetry labels predate that rule. Help Links is not wired in: `businesscentralal/bifrost` main has no `help/attachments` folder yet.
- `.claude/CLAUDE.md`, `AGENTS.md` and the README now name Foundation 28.0.1.0 and the published `attachments` help route, not `hnitbjorg`.
- Document Attachment offload, born-offloaded create and restore now mirror BC 28 `Stored Externally`, `External File Path`, `External Upload Date` and `Stored Internally` when Microsoft's External Storage - Document Attachments app is installed (#11). The link table is unchanged. Incoming documents are not mirrored. Generic `Data.Records` writes to fields 8750-8753 are blocked. A failed mirror is logged as `BFA-EXTSTOR-01` and does not fail the offload or restore.
- Icelandic discovery keywords for `Storage.Upload.Begin`, `Storage.Upload.Commit` and `Storage.Directory.Exists` now have one entry per English keyword (attachments#10).

### Changed (2026-10-04) - CI/CD builds only main; every pull request gets a Pull Request Build

- Build policy only, no app change. `CI/CD` runs on pushes to `main` only, and `Pull Request Build` runs for pull requests into any branch. `.github/AL-Go-Settings.json` sets `CICDPushBranches` to `main` and `CICDPullRequestBranches` to `**`, so Update AL-Go System Files keeps the triggers.



### Issue #72 source localization continuation
- Correct placeholder metadata ordering in "Storage Upload Purge ori" (10035679) so Icelandic purge notifications retain the existing sentence without English placeholder notes; final generated XLF remains with worker7.
- Localized descriptions and selection prose in "Storage Account List Impl ori" (10035639), "Storage Att. Offload Impl ori" (10035641), "Storage Att. Restore Impl ori" (10035642), "Storage Attach Link Impl ori" (10035640), "Storage Attach Record Impl ori" (10035667), "Storage Dir Create Impl ori" (10035644), "Storage Dir Delete Impl ori" (10035645), "Storage Dir Exists Impl ori" (10035646), "Storage Dir List Impl ori" (10035647), "Storage File Copy Impl ori" (10035648), "Storage File Create Impl ori" (10035649), "Storage File Delete Impl ori" (10035650), "Storage File Exists Impl ori" (10035651), "Storage File Get Impl ori" (10035652), "Storage File List Impl ori" (10035653), "Storage File Move Impl ori" (10035654), "Storage Help Get Impl ori" (10035655), "Storage Upload Abort Impl ori" (10035656), "Storage Upload Append Impl ori" (10035657), "Storage Upload Begin Impl ori" (10035658), "Storage Upload Commit Impl ori" (10035659), "Storage Upload Commit Rec ori" (10035669), "Storage Upload Status Impl ori" (10035660). Public wire names, enum values and implementation bindings are unchanged.
- Added English/Icelandic exact production-interface discovery assertions to "Storage Error Response Tests" (96212), and aligned its response content type with the real Foundation Text[100] signature. Final XLF remains worker7-owned; runtime/compiler/guard acceptance is blocked pending canonical PR84 and other owner deliveries.


### Removed (2026-10-01) - markdown help procedure (#61)

- Every message type codeunit drops `GetMessageHelpAsMarkdownDocument`. Foundation removed it from `Msg Interface ori` (core#198); help is the contract chapters that `Help.Implementation.Get` returns. No chapter changed.
- Bifrost Foundation dependency raised to 28.0.0.186, the first Foundation build without the procedure, in `app/app.json` and `test/app.json`.
- The metadata tests in `Storage Connector Tests` and `Storage Upload Tests` iterated the legacy Cloud Events ordinals (72620-72641), so they ran no assertion. They now cover the real message types: direction, description, contract present, response chapter and `storageCode` parameter.
- AGENTS.md, README.md and .claude/CLAUDE.md describe contracts instead of the deleted domain help codeunits; freed ids 10035643 and 10035670-10035675 are recorded.

### Changed (2026-10-01) - external storage writes declare effect irreversible (#65)

- `Storage.File.Create`, `Storage.File.Copy`, `Storage.File.Move`, `Storage.Directory.Create`, `Storage.Upload.Commit` and `Storage.Attachment.Offload` now declare effect `irreversible`: they write to the external storage outside the Business Central transaction, so the Orchestrator's Omit Commit guard refuses them in a rollback chain.
- The effect `changes` text now says what each type changes: the external store, Business Central records only, or nothing.

- **Message type contracts, Batch 1** (`Help.Storage.Get`, `Storage.Account.List`, all
  `Storage.File.*` and `Storage.Directory.*` types): added structured contract chapters
  and contract validation tests.
- **Message type contracts, Batch 2** (Attachments, Upload and DataExchange types): added
  structured contract chapters, bilingual discovery keywords and contract validation tests.
- **Foundation CI probe** (`.AL-Go/settings.json`): the `bc-origo-bifrost-core` `appDependencyProbingPaths` entry uses `"version": "latest"` (`release_status` stays `latestBuild`), so the app builds against the latest Foundation CI build with a Foundation floor of `28.0.0.0`.
- **Install permission-probe diagnostics** in `Storage Takeover ori`: the `WriteDeniedErr` and `ReadDeniedErr` texts are now `Locked` labels. The text is identical, and they only feed telemetry, so there's no translation (xlf) change.
- **Page help links** (`ContextSensitiveHelpPage` on `Attachments Setup ori` and `Storage Conn. Part ori`) now use the renamed docs route `attachments-setup` (`hnitbjorg-setup` renamed to `attachments-setup`).
- **`app.json`**: `help`, `privacyStatement`, `EULA` and `contextSensitiveHelpUrl` now point at the published Bifröst docs (`attachments` routes and Foundation privacy/EULA); `applicationInsightsConnectionString` now uses the shared Application Insights connection string.

### Fixed (2026-09-30) - pin Foundation to 28.0.0.166 (#63)

- The app and the test app are both pinned to Bifrost Foundation 28.0.0.166. Contract batch tests resolve message types with `Enum::"Message Type ori".FromInteger`, so the test app compiles against that pin.

### Fixed (2026-09-29) - Restore main build after #45/#47 AddError conflict (#55)

- `Storage.Directory.Delete` and `Storage.File.Delete` help pass an error code and a resolution to `AddError`, so those calls compile against the three-parameter form.
### Fixed (2026-09-29) - help names current tools and characters (#12)

- `Help.DataExchange.Get` tells the caller to use `invoke_message_type`. The tool-name test now covers every Data Exchange help type, and rendered Storage and Data Exchange help must not contain a literal `\u` escape.
- `Storage.Attachment.Offload` discovers candidates with `Data.Records.Get` (`tableName` and `tableView`) instead of `get_records`.
### Fixed (2026-09-28) - Upload.Begin rejects a fileName that contains folders (#16)

- `Storage.Upload.Begin` rejects a `fileName` that contains `/` or `\` (`fileName must be a file name without folders; use path or folderPath for the destination folder.`) and does not create a session. Help states the default root `bifrost-uploads/`.
### Changed (2026-09-28) - CreateForRecord accepts contentBase64 (#15)

- `Storage.Attachment.CreateForRecord` accepts `contentBase64` as the canonical inline content name and keeps `content` as an alias. Sending both names returns "Supply contentBase64 or content, not both."

### Security (2026-09-29) - generic writes blocked on Storage Attachment Link ori; orphan links purged (#9)

- Generic `Data.Records.Set` writes to `Storage Attachment Link ori` are refused. The error names `Storage.Attachment.Offload / Storage.Attachment.CreateLinked / Storage.Attachment.CreateForRecord`. Reads stay allowed.
- Install and the next per-company upgrade (`Storage Link Upgrade ori`, 10035683, tag `Origo.Bifrost.Attachments-PurgeOrphanLinks-20260928`) delete link rows whose Table ID is 0 or whose Record System Id is empty.
### Changed (2026-09-28) - message types behave like Bifröst Foundation's (Foundation #138, #135, #136, #144, #146)

- **Structured errors.** Every storage message type now answers a bad request the way Foundation does:
  `status` = `Error` with a stable `code` (`MissingParameter`, `InvalidParameterFormat`, `InvalidParameter`,
  `RecordNotFound`, `PreconditionFailed`, `PermissionDenied`, `LimitExceeded`, `BusinessCentralError`),
  `parameter`, `received`, `expected` and `nextStep`. All problems of a request are reported at once
  (`MultipleErrors` with `errors[]`). Examples: an unknown `storageCode` is `RecordNotFound` pointing to
  `Storage.Account.List`; a disabled connection or a closed upload session is `PreconditionFailed`; a
  path with a `..` segment is `InvalidParameter`. Storage connector failures stay `BusinessCentralError`
  with the connector's own text. **Breaking for callers that matched error texts**: several messages were
  reworded, and upload/attachment errors that used to be raised are now answered. Everything the request
  and the data can show is checked before the first database write; a failure after a write is still
  raised, so the write rolls back.
- **Strict request values** (new `Storage Request Reader ori`, codeunit 10035682). Integers are a JSON
  number or a string of digits, GUIDs must parse, base64 must decode. A present but invalid value never
  falls back to a default any more (before, an invalid `incomingDocumentEntryNo` or `tableId` was treated
  as "not given").
- **Search keywords.** The 22 business types implement Foundation's `Msg Discovery ori`: English keywords
  with Icelandic translations, and a selection description that separates each type from its siblings.
  `Help.Storage.Get` stays technical and has none. The Icelandic keywords are a first draft for review.
- **Chunks as large as one call allows.** A chunk (and a single `Storage.File.Create` or inline
  `content`) may carry up to 240 MiB (251,658,240 bytes); the base64 text then stays under Business
  Central online's 350 MB OData request limit. `Storage.Upload.Begin` returns `chunkSizeHint` (was
  49,152) and the new `maxChunkBytes`, both 240 MiB, so a file takes as few billable messages as possible.
  Larger content is refused with `LimitExceeded`.
- **Filter tables.** `Storage.Attachment.Offload` and `Restore` report `Document Attachment`,
  `Storage.Attachment.CreateLinked` reports `Incoming Document` (was 0).
- **Help.** Every help document has Foundation's sections (Overview, Request Parameters, Response Shape,
  Errors with a `code` column, Related Message Types); the old `{status, error}` failure block is gone
  because Foundation appends the shared error section. Fixed: `invoke_message_type` tool name (was
  `call_message_type`), line breaks that rendered as a literal `\`, and `→`/`—` shown as text in
  the overview. `Help.Storage.Get`'s own help is now a standard help document followed by the overview.
- **Tests.** New `Storage Msg Conformance Tests` (96211, Foundation's rules 1-6 plus keyword coverage for
  every type, no allow-list) and `Storage Error Response Tests` (96212) and setup-action TestPage cases to `Storage Setup Page Tests` (96207). Existing tests assert the
  structured answers instead of raised texts.
- **Foundation.** Requires a Foundation build with `Msg Discovery ori` and `Bifrost Error Code ori`
  (#149, #153) and the structured-error hand-over of core#153, #164 and #165; built and tested against the stack up to #169.

### Added (2026-09-28) - Data Exchange Phase 0 (#22)

- Read-only discovery message types `Help.DataExchange.Get`, `DataExchange.Definition.List`, `DataExchange.Definition.Get`, `DataExchange.Type.List`, `DataExchange.Entry.List` and `DataExchange.Entry.Get`. Generic `Data.Records.Set` on `Data Exch.` is blocked and the error names `DataExchange.Import.Run / Storage.Upload.CommitToDataExchange`.
- New permission set `BIFROST DataExch ori` (70013548), also granted through `Storage Full ori`.
- `app.json` `idRanges` gains 70013500–70013549.

### Changed (2026-09-28) - document linked-attachment delete guards (#14)

- `Storage.File.Delete` and `Storage.Directory.Delete` help list the linked-attachment guard errors and the resolution: restore with `Storage.Attachment.Restore` or delete the BC attachment first, then delete the file. The overview Connector notes mention the same guard.

### Fixed (2026-09-28) - Help.Storage.Get reports the installed app version (#13)

- `Help.Storage.Get` prints the installed module version (`NavApp.GetCurrentModuleInfo`, culture-invariant major.minor.build.revision) and drops the hard-coded `28.0.11.0` / "Initial release" line.

### Fixed (2026-09-28) - Storage help uses the MCP tool names from Foundation (#12)

- Storage help no longer names `call_message_type` or `get_message_type_help`. It uses `invoke_message_type` and `describe_message_type`, matching Bifrost Foundation after core#64.

### Changed (2026-09-24) - Storage.Upload help after Abort (#17)

- Storage.Upload help: Abort notes now point to the Status not-found result, and the not-found error names `Storage.Upload.Begin`.

### Changed (2026-09-22) - Outbound storage Side effects in help (#18)

- **`Help.Storage.Get` overview** states that Direction describes Business Central data;
  File and Directory Create, Delete, Copy and Move still change external storage even though
  they are Outbound, and agents should treat them as writes when asking for confirmation.
- **Per-type help** for `Storage.File.Create`/`Delete`/`Copy`/`Move` and
  `Storage.Directory.Create`/`Delete` adds a `## Side effects` section via
  `Storage Help Builder ori`.`SetSideEffects`.
- **Tests** extend `Storage Connector Tests` (96204): overview AC01 assertion +
  `MutatingOutboundStorageHelpDocumentsSideEffects` for AC02.

### Changed

- App logo: new Bifröst wordmark with "Powered by origo." tagline; app-name line unchanged.
- Generic `Data.Records.Set` writes to `Storage Setup ori` are now blocked by `Storage Data Restriction ori` (table-write restriction). Reads stay allowed, and callers must use the Bifrost Storage Setup page/flow for setup changes; `Storage.Account.List` behavior is unchanged.

### Changed - docs: CLAUDE.md Foundation pin + next free test id

- **`.claude/CLAUDE.md`**: Bifrost Foundation dependency pin **28.0.0.87** → **28.0.0.102**; next free test id **96211** (drop stale `Test No Source Read` / 96212 bookkeeping after #29).

### Changed (2026-09-15) - permission-tolerant legacy take-over probe (#8)

- **`Storage Takeover ori` probes legacy tabledata before copy** (`TryProbeTakeOverPermissions` /
  `TryRunTakeOverAtInstall`), mirroring Foundation core#43. Sources remain only Cloud Events
  tables 10075985 / 10075986; Access Control write is probed when `CE Storage` role pairs would
  move. First denial skips the whole take-over with one telemetry event (`ORI-BIF-0002`), never
  `Error`. Ambiguity A1: telemetry only + idempotent re-run (no pending flag on multi-row setup).
- **`Storage Takeover State ori` (10035681)** — SingleInstance probe-denial / last-skip seam for
  unit tests (same role as Foundation `Take-Over State ori`).
- **`Storage Install ori`** calls `TryRunTakeOverAtInstall` instead of bare `TakeOverAll`.
- **Tests** `Storage Takeover Probe Tests` (96210) cover AC01 probe-denied, AC02 probe-OK, AC03
  legacy absent; probe-denial seam + `TestPermissions = Disabled` (standing HARD — no
  `Test No Source Read`). Existing Access Control mapping tests (96209) unchanged.
- **Dependencies**: Bifrost Foundation pin → **28.0.0.102** (app + test); `.AL-Go` core probing
  `release_status` → **latestBuild** (prerelease only had 28.0.0.87). App version stays
  **28.0.0.0**.

### Fixed (2026-09-11) - install Setup ori read + Access Control take-over grant

- **`Storage Install ori` grants `tabledata "Setup ori" = R`.** Deploy of 28.0.0.18 failed on
  Bifrost with `TableData 10077901 Setup ori Read` denied at
  `RegisterChangeLogGuardExceptions` during `OnInstallAppPerCompany`. The grant lives on the
  install codeunit's `Permissions` property (not a user-assignable permission set).
- **`Storage Takeover ori` grants `tabledata "Access Control" = RI`.** Legacy-tenant take-over
  inserts matching `BIFROST Attach ori` rows for holders of `CE Storage`; without the grant the
  whole publish rolls back. No delete of legacy rows, so R+I is sufficient.
- **Take-over unit tests TC001–TC003** (`Storage Takeover Tests`, 96209) seed Access Control via
  `RecordRef.Open(2000000053)` and cover grant, idempotent re-run, and empty-legacy exit.

### Security

- Default (release) builds no longer ship the test app's internalsVisibleTo grant; the strip moved to PipelineInitialize.ps1 because Alpaca never ran PreCompileApp.ps1 (core#129).

## [28.0.0.0] - 2026-09-07

### Added (2026-09-07) - Setup Wizard action

- **`Attachments Setup ori` gained a promoted `Setup Wizard` action** that opens Bifröst
  Foundation's `Setup Wizard ori`, matching the pattern already shipped on the other Bifröst
  apps' own setup pages. It enables outbound HTTP client requests for every registered Bifröst
  app and walks through each app's credentials in one optional, skippable flow - the
  administrator no longer has to find the shared **Bifröst Setup** page separately to run it.

### Changed (2026-09-07) - setup notifications and wizard

Across the Bifröst family, a setup notification is now raised in exactly one place: Bifröst
Foundation's shared **Bifröst Setup** page, with a single action, *Start setup wizard*. A module
no longer nags on its own setup page, so an administrator sees one list of what still needs
configuring instead of one notification per app, each in a different place.

- **New codeunit `Attachments Registration ori` (10035680).** It subscribes to Foundation's
  `App Registry ori.OnRegisterApps` and registers this app with its id, its display name and
  `Attachments Setup ori` as the page to open. Without it, the shared setup page cannot name this
  module or point the administrator anywhere. Added to `BIFROST Attach ori` and `Storage Full ori`.
- **`Attachments Setup ori` no longer raises the "Allow HttpClient Requests" notification.** Its
  `OnOpenPage` trigger, the `ShowHttpClientNotification` procedure and the three labels behind it
  are gone; Foundation reports the same condition through `App Registry ori.IsHttpEnabled`.
- **Codeunit `Storage Http Notif. Action ori` (10035666) deleted.** It existed only to carry the
  two notification actions. Its id is free but is not reused. (Permission set 10035666
  `BIFROST Attach ori` is unaffected - object types have separate id spaces.)
- **Tests.** New codeunit `Storage App Registry Tests` (96208) asserts that
  `App Registry ori.GetApps` lists this app under the id from `NavApp.GetCurrentModuleInfo` and
  points at page `Attachments Setup ori`. `Storage Setup Page Tests` (96207) dropped its
  `SendNotificationHandler` - opening the setup page no longer sends anything to handle.

### Changed (2026-09-07) - tests run on Foundation's public API

- The test app no longer depends on Bifröst Foundation's internals: Bifrost Attachments - Tests has been removed
  from Foundation's `internalsVisibleTo`, and the test suite compiles and runs against a Foundation
  package that does not grant it. No test code had to change - the suite never touched a Foundation internal.


### Changed (2026-09-07)

- **Restoring an attachment now removes the database link before it deletes the remote copy** (`Storage.Attachment.Restore`). The remote delete is the only irreversible step, so it runs last: if anything after it had failed, the transaction would have rolled the record back to the offloaded state with the only copy of the file already gone. In this order a failing delete rolls the whole restore back instead — the attachment stays offloaded and its remote copy stays where the link says it is. The same discipline `Storage.Attachment.Offload` already followed.
- **Reads narrowed.** `SetLoadFields` on every attachment-link lookup in `Storage Attachment Mgt ori` and `Storage Attachment Subscr ori` (the subscribers run on every attachment the user opens), on the `NAV App Setting` read behind the setup wizard's HTTP-client check, and `ReadIsolation = ReadCommitted` on the `Storage.Account.List` scan and the permission take-over scan.

### Fixed (2026-09-07)

- **Assisted-setup wizard strings corrected to the app's current name.** The assisted setup entry registered by `Storage Install ori` (title and short title) and the wizard page `Storage Setup Wizard ori` itself (page caption, welcome step, HTTP step instructional text) still said "Bifrost Storage" / "Bifröst geymsla" - a leftover from before the app was renamed to Bifrost Attachments. They now say "Bifrost Attachments" / "Bifröst viðhengi", matching the rest of the app. References to the separate, still-named `Storage Setup ori` page and the shared Bifröst Setup page were left untouched, since those objects were not renamed.

### Security (2026-09-07)

- **Relative path segments are rejected.** A connection's `Base Path` is its only confinement boundary, so a caller-supplied path whose segments include `.` or `..` — in either slash direction — is now refused. `Storage.File.*` and `Storage.Directory.*` answer `status = Error` naming the rejected path; the attachment and upload folder helpers raise the same error. The production connector re-checks the path in `ResolvePath`, so every route into external file storage is covered, not just the message types. Dots inside a file name (`my..archive.v1.txt`) stay legal — only whole segments are rejected. Four unit tests cover it.

### Renamed before release (2026-09-06)

The app was called **Bifrost Hnitbjorg** while it was being built. Bifröst apps are named after what they do, not after a Norse hall, so everything below was renamed before the first release. Nothing has shipped, so there is no upgrade path to keep: no object id changed, and no `Storage.*` message type key changed. Object names still start with `Storage` - that is the domain, not a brand.

- App `Bifrost Hnitbjorg` -> **`Bifrost Attachments`** (Icelandic "Bifröst viðhengi"); test app `Bifrost Attachments - Tests`.
- Namespace `Origo.Bifrost.Hnitbjorg` -> **`Origo.Bifrost.Attachments`** (tests `Origo.Bifrost.Attachments.Test`).
- Repository `businesscentralal/bc-origo-bifrost-hnitbjorg` -> `businesscentralal/bc-origo-bifrost-attachments`.
- Page `Hnitbjorg Setup ori` -> **`Attachments Setup ori`** (id 10035677 unchanged).
- Permission set `BIFROST Hnitbj. ori` -> **`BIFROST Attach ori`** (id 10035666 unchanged). `Storage Takeover ori` re-grants the new role id to every user who held the legacy `CE Storage` set.
- Upgrade tag `Origo.Bifrost.Hnitbjorg-Initial-20260905` -> `Origo.Bifrost.Attachments-Initial-20260905`.
- The documentation site slug stays `hnitbjorg` for now (`help`, `contextSensitiveHelpUrl` and `ContextSensitiveHelpPage = 'hnitbjorg-setup'`); the folders in `businesscentralal/bifrost` are renamed in a separate change, and the app.json URLs follow then.

### Changed (2026-09-06)

- **Take-over hardened and install simplified** (PR #1 review). Every `DataTransfer` field in `Storage Takeover ori` is now guarded by `RecordRef.FieldExist`, the pattern Nornir already uses: the published Cloud Events Storage schema is not byte-identical across environments, and a missing field would otherwise fail the whole install. `Storage Takeover ori` is no longer an install codeunit - it exposes `TakeOverAll()`, which `Storage Install ori.OnInstallAppPerCompany` calls before it registers anything of its own, so the app has one install entry point with a visible step order.
- **`BIFROST Attach ori` is now a complete role.** It granted only `tabledata "Storage Setup ori"`, so nobody could use the app with it alone. It now carries the four tables, all 43 codeunits and all six pages. `Storage Full ori`, the extension of Foundation's `BIFROST Full ori`, was missing four codeunits and the setup wizard page; both lists are now complete and identical.
- **`keyVaultUrls` removed from `app.json`.** No AL code in this app reads an Azure key vault - secrets go through Foundation's `Secret Store ori`.

- **Own setup page, one entry on the Bifröst Setup page.** Bifrost Attachments now follows the
  shared platform setup pattern. A new page `Attachments Setup ori` (10035677, help slug
  `hnitbjorg-setup`) is the single place where the module is configured: it embeds the storage
  connections in the new list part `Storage Conn. Part ori` (10035678) and carries the four
  actions that used to sit on the shared Bifröst Setup page - Storage Setup Wizard, Storage
  Setup (file accounts), Bifrost Storage Setup and Purge Upload Sessions - plus the
  "HttpClient requests are not enabled" notification, which now appears when this page is
  opened instead of on the shared page.
- `Setup Ext. ori` (10035635) is reduced to exactly one action: a `Bifrost Attachments Setup`
  entry in the Apps group that opens `Attachments Setup ori`, with the matching promoted
  actionref in `Category_Apps`. The `Storage` navigation group, its four actions, the
  `OnOpenPage` trigger and the notification were removed from the extension, so the shared
  Bifröst Setup page stays owned by Bifröst Foundation.
- The inline purge logic moved out of the page extension into the new codeunit
  `Storage Upload Purge ori` (10035679), which deletes abandoned upload sessions and their
  chunks and reports the counts. It is unit-tested; the page action only calls it.
- `Storage Setup ori` is no longer searchable (`UsageCategory = None`). Dependent-app setup pages are reached only from the Bifröst Setup page so that Tell Me is not crowded (portfolio rule).
- Help and documentation moved to <https://businesscentralal.github.io/bifrost>. The `app/Help/` and `app/docs/` folders were removed from this repository; all public content now lives in the businesscentralal/bifrost site repository. `help` in `app.json` points at <https://businesscentralal.github.io/bifrost/en-us/hnitbjorg/> and `contextSensitiveHelpUrl` at `https://businesscentralal.github.io/bifrost/{0}/help/hnitbjorg/`.
- Context-sensitive help pages are now addressed by Docusaurus page slug instead of an HTML file name: `hnitbjorg-setup` (Attachments Setup ori, Storage Conn. Part ori), `storage-setup` (Storage Setup ori, Storage Setup Wizard ori), `storage-card` (Storage Card ori) and `storage-account-lookup` (Storage Account Lookup ori).

### Rebrand: Origo Cloud Events Storage -> Bifrost Attachments

This release replaces the published AppSource app *Origo Cloud Events Storage* with a new app,
**Bifrost Attachments**, the storage module of the Bifröst platform. The two apps can be installed
side by side; the new app takes the old app's data over on its first install, so no manual data
migration is needed before the old app is uninstalled.

### Added

- **Data take-over on first install.** A new install codeunit `Storage Takeover ori`
  (10035676) runs once per company when the app is installed. It copies
  `CE Storage Attachment Link` (10075985) into `Storage Attachment Link ori` (10035635) and
  `Cloud Events Storage Setup` (10075986) into `Storage Setup ori` (10035636) with
  `DataTransfer`, but only when the old table still exists in the database and the new table is
  empty, so re-installing never overwrites live data. Every user that held the old
  `CE Storage` permission set is granted `BIFROST Attach ori` through the `Access Control`
  table. Transient tables — upload sessions and upload chunks — are deliberately not copied;
  an upload in flight during the switch must be restarted. The codeunit is generated by
  `tools/gen_install.py` and is not hand-edited.
- **Six domain help codeunits.** `Storage Account Help ori` (10035670),
  `Storage File Help ori` (10035671), `Storage Dir Help ori` (10035672),
  `Storage Attachment Help ori` (10035673), `Storage Upload Help ori` (10035674) and
  `Storage Overview Help ori` (10035675) now hold the Markdown help contract for their domain.
  Every `* Impl ori` codeunit routes its `GetMessageHelpAsMarkdownDocument` to the help codeunit
  of its domain instead of building the document inline, so the request contract for a whole
  domain is described in one place and stays consistent across its message types.

### Changed

- **New app identity.** App id `672df32a-a0c5-4a22-b591-0efa38023e95` (was
  `7acf9361-f558-442b-a516-f5e5dd92aecb`); test app `Bifrost Attachments - Tests`, id
  `7cdb530b-b74b-446b-9ece-80e2b911bfb3`. Version reset to 28.0.0.0. App name
  `Origo Cloud Events Storage` -> **Bifrost Attachments**, shown to users as *Bifröst viðhengi*.
- **New object ID range** 10035635–10035684, migrated from the Cloud Events Storage range
  10075985–10076034 with an offset of −40350; object numbers keep their relative order. The
  test app moves from 92700–92799 to 96200–96299 (offset +3500), so the Bifröst test app can be
  installed next to the legacy Cloud Events test app.
- **Dependency swapped** from `Origo Cloud Events Core` to **Bifrost Foundation**
  (`7505e808-6e52-4b96-a328-82573391297a`, version 28.0.0.0). The message-type interface is
  Foundation's `Msg Interface ori` and the enum extended is Foundation's `Message Type ori`.
- **Namespace** `Origo.APP.CloudEvents.Storage` -> `Origo.Bifrost.Attachments`; the test app uses
  `Origo.Bifrost.Attachments.Test`.
- **Object names.** The `CE` prefix and the words "Cloud Events" were dropped from every object
  name, and every object now carries the mandatory AppSource affix ` ori` — for example
  `CE Storage Attachment Link` -> `Storage Attachment Link ori`,
  `Cloud Events Storage Setup` -> `Storage Setup ori`,
  `Cloud Events Storage Card` -> `Storage Card ori`,
  `Cloud Events Storage Type` -> `Storage Type ori`,
  `Cloud Events Setup Ext.` -> `Setup Ext. ori`,
  and the interface `CE Storage Connector` -> `Storage Connector ori`.
  Two names would have exceeded the 30-character limit with the suffix and were abbreviated:
  `CE Storage Attach Offload Impl` -> **`Storage Att. Offload Impl ori`** and
  `CE Storage Attach Restore Impl` -> **`Storage Att. Restore Impl ori`**.
- **Permission sets renamed.** The assignable set `CE Storage` -> `BIFROST Attach ori`, and the
  permission set extension `CE Storage Full` -> `Storage Full ori`, which now extends
  Foundation's `BIFROST Full ori` instead of `CE Full Access ori`.
- **Default storage folders rebranded.** Attachments offloaded without an explicit
  `folderPath` now land under `bifrost-attachments` (was `cloud-events-attachments`), and
  chunked uploads committed without an explicit `path` or `folderPath` land under
  `bifrost-uploads` (was `cloud-events-uploads`). Files written by the old app keep their
  existing paths — the link table records the full path, so offloaded attachments stay
  readable after the take-over. Only newly written files use the new defaults.
- **Icelandic captions** now say "Bifröst".
- **Message type keys are unchanged.** All 23 keys — `Help.Storage.Get`,
  `Storage.Account.List`, the seven `Storage.File.*`, the four `Storage.Directory.*`, the four
  `Storage.Attachment.*` and the six `Storage.Upload.*` types — keep their names, so existing
  callers keep working once they are pointed at the Bifröst API route
  (`origo/bifrost/v1.0`, which Foundation serves alongside the legacy route).
  The JSON request and response shapes are unchanged.

### Upgrade notes

- Install Bifrost Attachments alongside Origo Cloud Events Storage. On the first install per
  company the data and role assignments are taken over automatically.
- Verify the storage connections on **Bifrost Storage Setup** and re-run **Test Connection**
  before uninstalling the old app.
- Complete or abandon any open chunked upload sessions before the switch — sessions and chunks
  are not carried over.
- The old app remains installed and functional until it is removed; both apps read the same
  external storage accounts, so no files need to be moved.

- Clears absent Notes output in "DataExch Entry Del Impl ori" (70013544), retaining false and the real interface signature; adds seeded/repeated/empty-output regression to "Attachments Build Tests ori" (96274) under the bounded internal analyzer disposition.


# Changelog

All notable changes to Bifrost Attachments are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this app uses
Business Central release versioning (`major.minor.build.revision`).

## [Unreleased]

### Fixed (2026-10-16) - storage write direction (#130)

- External storage writes were declared Outbound, so they used the read path and skipped the write gate. `Storage.File.Create` (10035649), `Storage.File.Delete` (10035650), `Storage.File.Copy` (10035648), `Storage.File.Move` (10035654), `Storage.Directory.Create` (10035644) and `Storage.Directory.Delete` (10035645) now report message direction Inbound. Read types stay Outbound. Contract effects are unchanged.
- `Storage Direction130 Tests ori` (96229) asserts that every Storage write or irreversible effect is Inbound, and that every Attachments type matches its contract effect, in LCIDs 1033 and 1039. `Storage Connector Tests` (96204) uses the same effect rule.

### Fixed (2026-10-16) - explicit import references and non-empty directory refusals (#122)

- `Storage Contract Parts ori` (70013500) describes `DataExchange.Import.Run` references precisely: `storageCode` and `path` receive syntax checks, but no storage/file lookup occurs, neither reference is stored on the entry header, and no file content is read. This selects issue #122 AC01's documentation alternative and preserves the existing header-only behavior.
- `Storage Request Mgt ori` (10035662) checks files and subdirectories before deleting a directory. A non-empty directory returns localized `PreconditionFailed` details identifying `path`, the empty-directory precondition and a recovery step; its contract documents that refusal. Linked-attachment checks remain first. `Storage Refusal122 Tests ori` (96228) covers unknown import references in LCIDs 1033/1039, contract wording, files, child directories, base paths and empty-directory success. Test execution evidence is recorded separately.
- `Storage Refusal122 Tests ori` (96228) restores the test runner's original permissions before creating each owned fixture and inserts the temporary message argument before reading its response Blob, retaining restrictive actor checks. Failed import assertions include the bounded response for the self-created request so an earlier dispatch refusal is diagnosable.

### Fixed (2026-10-14) - safe publisher telemetry (#121)

- `Storage Attachment Mgt ori` (10035635) logs a fixed native-field assignment failure code and the set/clear operation instead of raw error text. `BFA-EXTSTOR-01` and the attachment system ID remain stable.
- `Storage Takeover ori` (10035676) removes the company name and free-text error dimension from `ORI-BIF-0002`. It retains the table ID and lifecycle phase and adds fixed read/write permission-denial codes and the takeover operation. Caller behavior and the session-local skip diagnostic remain unchanged.
- `Storage Telemetry121 Tests ori` (96227) checks the bounded metadata fields, offload/restore operation distinction and read/write denial categories. No public message contract or user-facing label changes.


### Fixed (2026-10-14) - native refusal diagnostics and published help evidence (#70, #79, #82)

- `DataExch Refusal82 Tests ori` (96226) includes bounded response status/code and collected-error counts in failed response assertions. Rollback checks, including the later delete in the chained import/delete case, report an unexpected returned response while still requiring the exact injected fault and unchanged state readback. `Storage 79 Perm Tests ori` (96218) reports the refusal code when its real-dispatch role canary fails. No assertion, permission or licensing requirement is relaxed; the retained 268/212/56/0 owned result remains failed until a supported exact-tip rerun.
- Attachments help pages are published through businesscentralal/bifrost PR100. At docs main `af179cc00f2842a15d8ea9bace890ae51031c171`, the unmodified `Test-HelpLinks.ps1` checks 7 pages with 0 problems in both locale trees; the 10 EN/IS help and landing URLs return HTTP 200. These are help checks, separate from native/UI/MCP acceptance.
## [Unreleased]

### Fixed (2026-10-16) - provider path preflight (#122)

- `Storage Ext File Impl ori` (10035661) checks mutation path budgets using the configured base path without reading connector account tables. Provider facades still validate accounts; physical identity resolution and linked-attachment alias protection remain unchanged. Existing SharePoint and File Share Unicode refusals remain in place.
- `Storage Refusal122 Tests ori` (96228) covers account-independent path preflight, complete Blob path bounds and unchanged provider capability refusals. Real-provider UAT is tracked separately from these native regressions.


### Fixed (2026-10-16) - indirect read of external account tables (#124)

- `BIFROST Attach ori` (10035666) grants indirect read (`r`) on table 4560 `Ext. Blob Storage Account` and table 4570 `Ext. File Share Account`. `Storage Ext File Impl ori` (10035661) keeps its Permissions property, which only raises an indirect permission the user already has, so a user with no permission on those tables gets nothing. `RecordRef.ReadPermission` does not observe that property and returned `PermissionDenied` for SUPER on storageCode TEST, so the account is opened by number and read inside a TryFunction. A genuine read failure is `PermissionDenied`. `Storage Full ori` (10035635) cannot carry the grant: a permission set extension may not grant another application's tables (AA0050/AS0110) or include `BIFROST Attach ori` once it does (AA0052/AS0112). The connector tables are always present: there is no absent-table path. Per Gunnar's 16 Oct 2026 ruling the app depends on every Microsoft SaaS External File Storage connector so Attachments storage setup can always offer them: Azure Blob Service Connector (`c9ce86fe-cb70-4b79-be03-d21856b1a4ca`) and Azure File Service Connector (`79447b11-8301-4d02-a546-2261eb811296`) are read for address resolution; SharePoint Connector (`34bfcef7-f8ed-449f-94be-74024cadba3b`) and SFTP Connector (`e0df20ef-75a2-4fae-8e3a-88140ab29507`) are declared for that reason and their account tables are not read. `Storage 124 Addr Tests ori` (96236) uses permission set `Storage124 Read ori` (96236), which includes `BIFROST Attach ori` and has no direct read on those tables, and resolves a Blob address and a File Share address as a non-SUPER user. The minimum version of those four dependencies is 28.0.0.0.

### Fixed (2026-10-16) - explicit import references and non-empty directory refusals (#122)

- `Storage Contract Parts ori` (70013500) describes `DataExchange.Import.Run` references precisely: `storageCode` and `path` receive syntax checks, but no storage/file lookup occurs, neither reference is stored on the entry header, and no file content is read. This selects issue #122 AC01's documentation alternative and preserves the existing header-only behavior.
- `Storage Request Mgt ori` (10035662) checks files and subdirectories before deleting a directory. A non-empty directory returns localized `PreconditionFailed` details identifying `path`, the empty-directory precondition and a recovery step; its contract documents that refusal. Linked-attachment checks remain first. `Storage Refusal122 Tests ori` (96228) covers unknown import references in LCIDs 1033/1039, contract wording, files, child directories, base paths and empty-directory success. Test execution evidence is recorded separately.
- `Storage Refusal122 Tests ori` (96228) restores the test runner's original permissions before creating each owned fixture and inserts the temporary message argument before reading its response Blob, retaining restrictive actor checks. Failed import assertions include the bounded response for the self-created request so an earlier dispatch refusal is diagnosable.

### Fixed (2026-10-14) - safe publisher telemetry (#121)

- `Storage Attachment Mgt ori` (10035635) logs a fixed native-field assignment failure code and the set/clear operation instead of raw error text. `BFA-EXTSTOR-01` and the attachment system ID remain stable.
- `Storage Takeover ori` (10035676) removes the company name and free-text error dimension from `ORI-BIF-0002`. It retains the table ID and lifecycle phase and adds fixed read/write permission-denial codes and the takeover operation. Caller behavior and the session-local skip diagnostic remain unchanged.
- `Storage Telemetry121 Tests ori` (96227) checks the bounded metadata fields, offload/restore operation distinction and read/write denial categories. No public message contract or user-facing label changes.


### Fixed (2026-10-14) - native refusal diagnostics and published help evidence (#70, #79, #82)

- `DataExch Refusal82 Tests ori` (96226) includes bounded response status/code and collected-error counts in failed response assertions. Rollback checks, including the later delete in the chained import/delete case, report an unexpected returned response while still requiring the exact injected fault and unchanged state readback. `Storage 79 Perm Tests ori` (96218) reports the refusal code when its real-dispatch role canary fails. No assertion, permission or licensing requirement is relaxed; the retained 268/212/56/0 owned result remains failed until a supported exact-tip rerun.
- Attachments help pages are published through businesscentralal/bifrost PR100. At docs main `af179cc00f2842a15d8ea9bace890ae51031c171`, the unmodified `Test-HelpLinks.ps1` checks 7 pages with 0 problems in both locale trees; the 10 EN/IS help and landing URLs return HTTP 200. These are help checks, separate from native/UI/MCP acceptance.
## [Unreleased]

### Fixed (2026-10-18) - connection root refusal for Storage.Directory.Delete (#125)

- `Storage Dir Delete Impl ori` (10035645) refuses a `Storage.Directory.Delete` request whose `path` resolves to the connection root with `InvalidParameter` before any connector call: `parameter` is `path`, `received` holds the raw sent value, and `expected`/`nextStep` are localized in lcid 1033 and 1039. The refusal fires after setup and path validation and before the provider mutation preflight, so an empty root can no longer reach the connector. The raw received value comes from `Storage Request Reader ori` (10035682) `TokenText`, which the SourceGuards `ContractParameterKeys` analysis counts as a proven request read.
- `Help.Storage.Get` lists the root-path refusal in its errors chapter with the `InvalidParameter` code.
- `Storage Mock State` (96201) and `Storage Mock Impl` (96200) count connector `DeleteDirectory` and `ListEntries` calls; `Storage Refusal 125 Tests ori` (96238) covers `/`, `''` and `//` against an empty root, asserts the raw received value, the localized 1039 details and zero connector calls, and checks the help errors chapter. Test execution evidence is recorded separately.
### Fixed (2026-10-16) - Icelandic glossary and grammar (#72)

- Align Icelandic source comments with the BC/Foundation glossary: Skjal í innleið, Gerð gagnaskipta, skilaboðategund, bútur and staðfesta. Keep Bifröst undeclined, correct the reported accusative/import grammar and credentials terminology, and add the missing NoAccountErr translation. English text, wire keys, executable statements and object identities are unchanged.
- Regenerate the is-IS XLF and update the existing exact Icelandic discovery assertion in Attachments Build Tests ori (96274) and the missing-account page-action assertion in Storage Setup Page Tests (96207). Native/UI/MCP execution evidence remains separate; no language-runtime pass is inferred from source changes. Also correct the reported file-account/storage spelling, compound help word, linked-move wording and upload-session gender. Offload terminology (T10) remains for native-language review; no advisory closure is inferred.
- Affected shipping object IDs: 10035635, 10035636, 10035637, 10035638, 10035640, 10035645, 10035648, 10035649, 10035650, 10035655, 10035656, 10035657, 10035658, 10035659, 10035660, 10035661, 10035662, 10035665, 10035669, 10035677, 10035679, 10035682, 70013500, 70013522, 70013523, 70013524, 70013525, 70013531, 70013543.


### Fixed (2026-10-16) - indirect read of external account tables (#124)

- `BIFROST Attach ori` (10035666) grants indirect read (`r`) on table 4560 `Ext. Blob Storage Account` and table 4570 `Ext. File Share Account`. `Storage Ext File Impl ori` (10035661) keeps its Permissions property, which only raises an indirect permission the user already has, so a user with no permission on those tables gets nothing. `RecordRef.ReadPermission` does not observe that property and returned `PermissionDenied` for SUPER on storageCode TEST, so the account is opened by number and read inside a TryFunction. A genuine read failure is `PermissionDenied`. `Storage Full ori` (10035635) cannot carry the grant: a permission set extension may not grant another application's tables (AA0050/AS0110) or include `BIFROST Attach ori` once it does (AA0052/AS0112). The connector tables are always present: there is no absent-table path. Per Gunnar's 16 Oct 2026 ruling the app depends on every Microsoft SaaS External File Storage connector so Attachments storage setup can always offer them: Azure Blob Service Connector (`c9ce86fe-cb70-4b79-be03-d21856b1a4ca`) and Azure File Service Connector (`79447b11-8301-4d02-a546-2261eb811296`) are read for address resolution; SharePoint Connector (`34bfcef7-f8ed-449f-94be-74024cadba3b`) and SFTP Connector (`e0df20ef-75a2-4fae-8e3a-88140ab29507`) are declared for that reason and their account tables are not read. `Storage 124 Addr Tests ori` (96236) uses permission set `Storage124 Read ori` (96236), which includes `BIFROST Attach ori` and has no direct read on those tables, and resolves a Blob address and a File Share address as a non-SUPER user. The minimum version of those four dependencies is 28.0.0.0.

### Fixed (2026-10-16) - explicit import references and non-empty directory refusals (#122)

- `Storage Contract Parts ori` (70013500) describes `DataExchange.Import.Run` references precisely: `storageCode` and `path` receive syntax checks, but no storage/file lookup occurs, neither reference is stored on the entry header, and no file content is read. This selects issue #122 AC01's documentation alternative and preserves the existing header-only behavior.
- `Storage Request Mgt ori` (10035662) checks files and subdirectories before deleting a directory. A non-empty directory returns localized `PreconditionFailed` details identifying `path`, the empty-directory precondition and a recovery step; its contract documents that refusal. Linked-attachment checks remain first. `Storage Refusal122 Tests ori` (96228) covers unknown import references in LCIDs 1033/1039, contract wording, files, child directories, base paths and empty-directory success. Test execution evidence is recorded separately.
- `Storage Refusal122 Tests ori` (96228) restores the test runner's original permissions before creating each owned fixture and inserts the temporary message argument before reading its response Blob, retaining restrictive actor checks. Failed import assertions include the bounded response for the self-created request so an earlier dispatch refusal is diagnosable.

### Fixed (2026-10-14) - safe publisher telemetry (#121)

- `Storage Attachment Mgt ori` (10035635) logs a fixed native-field assignment failure code and the set/clear operation instead of raw error text. `BFA-EXTSTOR-01` and the attachment system ID remain stable.
- `Storage Takeover ori` (10035676) removes the company name and free-text error dimension from `ORI-BIF-0002`. It retains the table ID and lifecycle phase and adds fixed read/write permission-denial codes and the takeover operation. Caller behavior and the session-local skip diagnostic remain unchanged.
- `Storage Telemetry121 Tests ori` (96227) checks the bounded metadata fields, offload/restore operation distinction and read/write denial categories. No public message contract or user-facing label changes.


### Fixed (2026-10-14) - native refusal diagnostics and published help evidence (#70, #79, #82)

- `DataExch Refusal82 Tests ori` (96226) includes bounded response status/code and collected-error counts in failed response assertions. Rollback checks, including the later delete in the chained import/delete case, report an unexpected returned response while still requiring the exact injected fault and unchanged state readback. `Storage 79 Perm Tests ori` (96218) reports the refusal code when its real-dispatch role canary fails. No assertion, permission or licensing requirement is relaxed; the retained 268/212/56/0 owned result remains failed until a supported exact-tip rerun.
- Attachments help pages are published through businesscentralal/bifrost PR100. At docs main `af179cc00f2842a15d8ea9bace890ae51031c171`, the unmodified `Test-HelpLinks.ps1` checks 7 pages with 0 problems in both locale trees; the 10 EN/IS help and landing URLs return HTTP 200. These are help checks, separate from native/UI/MCP acceptance.

### Fixed (2026-10-13) - help guides, Data Exchange contracts and refusals (#69, #70, #72, #75, #76, #77, #81, #82, #115)

- `Help.Storage.Get` and `Help.DataExchange.Get` return a Markdown guide instead of an empty string: getting started, every shipped message type, chunked uploads, linked files, errors and permissions; the Data Exchange guide covers the pipeline, a decision table and chaining (#115). `Help.DataExchange.Get` has a translated description.
- Data Exchange contracts report `permissionSet = BIFROST DataExch ori` (storage types keep `BIFROST Attach ori`), use a Data Exchange envelope subject instead of the storage wording, and their preconditions no longer claim that `DataExchange.Import.Run` uses storage (#115).
- `DataExchange.Definition.Export` uses the shared contract chapters and the structured reader: a missing, wrong-typed, overlong or unknown `code` is refused with `MissingParameter`, `InvalidParameterFormat`, `InvalidParameter` or `RecordNotFound` instead of a plain error or a truncated code, and `type` is the enum name instead of `Format()` (#82). Its description no longer promises an export for reinstall. The flat response shape `{status, code, name, type}` is unchanged.
- `DataExchange.Export.Run` describes what it does: it creates a Data Exch. entry and does not run the export or write to storage.
- The four Data Exchange mutations (`Type.Set`, `Import.Run`, `Export.Run`, `Definition.Delete`) refuse non-object `data` in `ExecuteBifrostTask` and read the request with `GetRequestJson()`, and `Entry.List`/`Entry.Get` read `skip`/`take` themselves with Foundation's defaults (skip 0, take 100, 0 means 100, above 1000 refused). Behaviour is unchanged; `tools/Test-ContractParameterKeys.ps1` now passes with an empty allow-list (#69).
- Removed: the unbound codeunits 70013544 `DataExch Entry Del Impl ori` and 70013545 `DataExch Def Import Impl ori`. No message type was bound to them (they belong to the parked roadmap #24/#26); both ids are retired, not reused.
- Upgrade: enums `Storage Attachment Target ori` (10035635) and `Storage Upload Status ori` (10035637), the `Storage Setup ori` (10035636) procedures `ClearFileAccount`, `HasFileAccount`, `TestConnection` and the `Storage Account Lookup ori` (10035635) procedures `SetConnector`, `GetSelectedAccount` are Internal. There is no published Attachments baseline (#83), so no consumer is affected (#77). `API-SURFACE.md`, `api-surface-objects.json` and `api-surface-procedures.csv` are refreshed.
- The mirrored external path check on Document Attachment compares canonical paths, so a slash variant of a linked path no longer persists Stored Internally (#75).
- Azure Blob and File Share writes work on every installed connector build. They were refused with `PreconditionFailed` ("provider information that has not been verified") unless the connector was exactly 28.5.54151.55751; the account table, field numbers, names and types are still verified before any read (#75). `Storage Integrity 75 Tests ori` (96225) adds a regression test.
- Take-over telemetry: the skip event no longer says "at install", carries a `phase` dimension (install, upgrade or manual) and says that the take-over is retried on the next upgrade; the two probe texts are named as telemetry (#76, #72). `tools/Test-MixedLanguageLabels.ps1` passes.
- The generator notes in `StorageTakeover.Codeunit.al`, `AGENTS.md` and `.claude/CLAUDE.md` point at the real archive (`D:\Git\Private\_bifrost-migration-archive\hnitbjorg`) and state which parts are hand-maintained (#72).
- `app.json` points `help`, `contextSensitiveHelpUrl`, `EULA` and `privacyStatement` at `docs.bifrost.origo.is`, the same contract Foundation ships; the release checklist and source inventory follow (#70, #81). EULA and privacy answer 200. The Attachments help publication and current HelpLinks result are recorded in the 2026-10-14 entry above.
- `app/docs/appsource/source-inventory.json` is regenerated from the current source (#81): the 06.10 inventory still listed renamed files and the duplicate ordinals 70013516/70013519. `tools/generate_source_inventory.py` rebuilds the derived fields from a commit, refuses duplicate message-type ordinals or names, and `--check` reports a stale inventory; `tools/tests/test_source_inventory.py` covers it.
- `test/AppSourceCop.json` declares the `ori` affix so CodeCop AA0215 accepts suffix-free test file names.
- Changed contract and help objects: `Storage Help Get Impl ori` (10035655), `DataExch Help Get Impl ori` (70013521), `Storage Contract Parts ori` (70013500), `Data Exchange Query ori` (70013520), `DataExch Def List Impl ori` (70013522), `DataExch Def Get Impl ori` (70013523), `DataExch Type List Impl ori` (70013524), `DataExch Def Export Impl ori` (70013536), `DataExch Type Set Impl ori` (70013531), `DataExch Import Run Impl ori` (70013540), `DataExch Export Run Impl ori` (70013534), `DataExch Def Delete Impl ori` (70013543), `DataExch Entry List Impl ori` (70013525), and `DataExch Entry Get Impl ori` (70013526).
- Changed storage objects: `Storage Attachment Subscr ori` (10035636), `Storage Ext File Impl ori` (10035661), `Storage Request Reader ori` (10035682), and `Storage Takeover ori` (10035676).
- Changed test objects include `Data Exch Discovery Tests` (96213), `Storage Native Fields Tests` (96217), `DataExch Refusal82 Tests ori` (96226), and `Attachments Build Tests ori` (96274).
- Tests: Definition.Export refusals and header (96226), Entry.List paging defaults, help guide coverage of every registered type, Data Exchange permission set and subject (96213), inner double slash / backslash / dot segment refusals (96225), the canonical mirrored path (96217); the build tests (96274) drop the removed codeunits.

### Fixed (2026-10-13) - compiler catalog measurement capacity (#109)

- `tools/appsource_gate.py` and `tools/AppSourceBuildGate.md`: give the complete compiler catalog and alias normalization a finite 180-second window after the BC28.5 Windows runner exceeded the former 60-second window. Individual package and app-cache measurements remain limited to 60 seconds. Package counts, disk bytes, expanded bytes, entry limits and conflict refusal are unchanged; normalization enforces the existing expanded-work bound before removing aliases. No AL objects or IDs change. `tools/tests/test_symbol_policy.py` covers the separate deadlines and expanded-work enforcement.

### Fixed (2026-10-13) - missing Icelandic labels (#109)

- Add the ten missing is-IS translation units generated from the existing bilingual labels in `Data Exchange Query ori` (70013520), `Storage Attachment Mgt ori` (10035635) and `Storage Request Reader ori` (10035682). Existing translation units are unchanged.

### Fixed (2026-10-13) - Default build verification (#109)

- `tools/appsource_gate.py` preserves both rejected duplicate compiler symbol inputs in bounded diagnostics, documented in `tools/AppSourceBuildGate.md` and covered by `tools/tests/test_symbol_policy.py`.
- `.AL-Go/settings.json` adds `.github/workflows/**` to `fullBuildPatterns`; `tools/Test-BifrostPipeline.ps1` asserts that workflow and guard changes run Default/Test.
- `tools/tests/test_appsource_gate.py` exercises the rejection-receipt hash-I/O failure with a valid NAVX package after compiler-symbol normalization validates package headers first. Both receipt-write and hash-I/O failures retain the original gate refusal. No AL objects or IDs change.

### Changed (2026-10-13) - API surface inventory provenance

- Refresh 13 stale file hashes in `api-surface-objects.json` and add `hashSourceSha` (`079378953494ce569db7d1139543955dc6843c73`) to record hash provenance separately from the reviewed inventory decisions. Update `API-SURFACE.md` with the provenance note. No AL objects or IDs change.

### Fixed (2026-10-12) - compiler symbol filename aliases

- The AppSource before-compile gate treats a compiler-symbol filename alias as one package when the bytes match, the package entries match, a ReadyToRun wrapper embeds that package, or the same app id and version has the same SymbolReference and canonical compiler manifest. The versioned filename is kept. Build timestamps and TRANSLATIONFILE/LCGTRANSLATIONFILE packaging flags are not compiler conflicts. A different symbol reference, compiler manifest, or version still fails, and no alias is removed in that case. The app-symbol cache still rejects every duplicate. No AL objects or IDs change.
- The Current compiler catalog Base Application 28.5.54151.55751 (SHA256 a2e638554f9c97d37f760d6ab42703e1ed136fd229676e79bb1d1a8224a23d23, 98891185 disk bytes) is an exact measured ReadyToRun profile. That wrapper and its embedded app allow 16384 entries and 512 MiB expanded. The embedded app has 8602 entries and 373064901 expanded bytes; the wrapper adds 261371054. A compiler-catalog copy of that package is not charged again against the app-cache 512 MiB expanded bound. Package count and disk bytes still include the copy. When the Foundation TestApps package is extracted onto the approved Apps filename, BeforeCompile restores the pinned Apps bytes (28.0.3.530, zero friend grants) before the symbol cache is read. Any other Foundation hash still fails and is not replaced.

### Changed (2026-10-12) - pin the Current compile artifact to BC 28.5

- The Current AL-Go build and `.github/Test Current.settings.json` resolve artifacts from `/sandbox/28.5.54151.55751/w1/latest` (one leading slash, so storage stays the default). The pin selects the compiler artifact only. The COSMO Alpaca test container is unchanged. `.github/AL-Go-Settings.json` is unchanged. Next Minor and Next Major keep their workflow artifact overrides. Runtime 17.0 and application/platform 28.0.0.0 are already set in `app.json`; the app version is unchanged. PostCompile reads the Windows compiler from `compiler/extension/bin/win32` when that file's version equals the compiler banner. A Linux runner uses `bin/alc` and, when the executable has no file version, the banner printed as `Microsoft (R) AL Compiler version`. The compiler package.json version is not that banner. BcContainerHelper 6.1.19 stamps `SourceCommit` and `BuildUrl` only when the compiler file version is at least 12.0.12.41479. A Linux `alc` has no PE file version, so the compile callback supplies that threshold and the manifest stamps are written. PostCompile hashes the helper script when that patched command has no file path.

### Changed (2026-10-12) - Data Exchange permissions

- Upgrade: permissionsetextension 10035635 `Storage Full ori` no longer grants the eight Data Exchange tables. AppSourceCop AA0050 and AS0110 reject those grants on a permission set extension. Holders of `BIFROST Full ori` who read or change Data Exchange data need permissionset 70013548 `BIFROST DataExch ori` assigned as well. The tables stay on that assignable set.
- A missing required parameter now includes `expected` and `nextStep`. Codeunit 10035682 `Storage Request Reader ori` collects that shape. Discovery reads in codeunit 70013523 `DataExch Def Get Impl ori` and codeunit 70013526 `DataExch Entry Get Impl ori`, and writes in codeunit 70013534 `DataExch Export Run Impl ori`, codeunit 70013540 `DataExch Import Run Impl ori`, codeunit 70013531 `DataExch Type Set Impl ori` and codeunit 10035635 `Storage Attachment Mgt ori`, answer `PermissionDenied` before the platform throws.

### Fixed (2026-10-12) - BC 28.5 test contracts

- Test message-argument buffers named `TempArgument` are temporary records, which CodeCop AA0237 requires.
- Data Exchange related chapters use Foundation `RelatedEntry` objects. Plain strings were read as message type "". `DataExchange.Export.Run` names `Storage.File.Create`. `DataExchange.Definition.Export` names `DataExchange.Definition.List`. `DataExchange.Definition.Import` is not a registered message type. The mutation envelopes include `messageType` on codeunit 70013543 `DataExch Def Delete Impl ori`, codeunit 70013536 `DataExch Def Export Impl ori`, codeunit 70013534 `DataExch Export Run Impl ori`, codeunit 70013540 `DataExch Import Run Impl ori` and codeunit 70013531 `DataExch Type Set Impl ori`. Type.List rows keep the seven shipped fields. A negative `skip` is `InvalidParameter` on parameter `skip`. Codeunit 70013520 `Data Exchange Query ori` reports `%1 must be zero or greater.` when the parsed integer is below zero. A value that is not an integer stays `'%1' must be an integer.`
- Icelandic refusals go through `EnqueueAndProcess` with the language id. `Execute` resets the session to the Foundation setup language, so `GlobalLanguage` alone came back in English. The fileName refusal text is the current label. Alias fixtures delete the committed `X75ALIAS` setup and its links before the next test. A missing file account on the setup card is committed before the expected error, so the Icelandic pass still finds the row.
- `Lang Setup Read ori` (96235) and the `Setup ori` read on `Storage79 Test ori` (96218) are temporary test workarounds for core issue https://github.com/OrigoSoftwareSolutions/bc-origo-bifrost-core/issues/959. Remove them once that fix ships. `Dispatcher ori.Execute` reads Foundation `Setup ori` through `GetDefaultLanguageId`, and a `Permissions` property does not grant that cross-app read. Story 79 mock readback includes the connection base path. An empty upload commit is persisted before the refusal so the session remains. The native-mirror failure fixture keeps a leaf file name, and the test expects that error so it can check the rollback. Abort discards the session.
- Changed test codeunits: 96213 Data Exch Discovery Tests, 96226 DataExch Refusal82 Tests ori, 96218 Storage 79 Perm Tests ori, 96206 Storage Attach Record Tests, 96203 Storage Attachment Field Tests, 96204 Storage Connector Tests, 96216 Storage Contract Batch2 Tests, 96212 Storage Error Response Tests, 96225 Storage Integrity 75 Tests ori, 96214 Storage Link Guard Tests, 96217 Storage Native Fields Tests, 96207 Storage Setup Page Tests and 96205 Storage Upload Tests.

### Fixed (2026-10-12) - offloaded document attachment reads

- Offloaded document-attachment reads stay on the Bifrost link when External Storage - Document Attachments is installed. That module claims a row when Stored Externally is set, Stored Internally is not, the media is empty and the external path is filled, and it does not look at IsHandled. The read marks Stored Internally only in memory so the Microsoft subscriber leaves the bytes alone. Codeunit 10035636 `Storage Attachment Subscr ori` writes the persisted false back before Modify, including Modify(false), so a read and a later save leave the stored row unchanged. Test codeunit 96217 `Storage Native Fields Tests` covers that read, both Modify calls, and a Microsoft-offloaded row with no Bifrost link. A Microsoft-offloaded row with no Bifrost link is not rewritten. On the BC 28.0 test container that module does not subscribe to OnBeforeHasContent, so HasContent stays false and the stored flags, path, empty media and missing link are unchanged after the read and after Modify.
- Codeunit 10035636 `Storage Attachment Subscr ori` clears that in-memory Stored Internally mark on insert when a Bifrost link exists for the record SystemId or, after Insert assigns a new SystemId, for the mirrored external path. TransferFields from a just-read record followed by Insert therefore stores the persisted false. Rename only writes the primary key and does not run OnInsert or OnModify, so it cannot store the mark. Test codeunit 96217 `Storage Native Fields Tests` covers that insert.




### Fixed (2026-10-10) - UAT dependency installation (#109)

- UAT feature-app deployment uses the Foundation app already deployed by its own pipeline in Dev scope, avoiding an unauthorized AppSource Foundation installation. `.github/AL-Go-Settings.json`: `DeployToBifrost.DependencyInstallMode = "ignore"`. AppSource delivery is unchanged; no AL objects or IDs change.

### Fixed (2026-10-08) - build gate completion and rejection custody (#78)

- Require the native action's exact completion marker before permitting compilation while preserving exact Foundation candidate identity, hash and provenance checks. Pin artifact lookup to workflow version `1.0.3.530`, containing app `28.0.3.530`. Rejection receipts prioritize the package that failed parsing, including failures beyond the 128-item diagnostic cap. Native callback and genuine-package mutation regressions cover silent success and retained offending bytes. Failure-receipt workflow upload remains with the pipeline owner for infrastructure review. No AL objects or IDs change; actual runner manifest diagnosis, Windows trust and product/runtime verification remain pending.

### Fixed (2026-10-07) - bounded build-input evidence (#78)

- Separate the complete compiler catalog from the resolved app cache in `tools/appsource_gate.py`, stream bounded NAVX hashes/CRC checks, and compare genuine helper additions with dependency resolution. Keep complete sanitized measurements and explicit failure truncation. No AL objects or IDs change. Add an internally reviewed exact-hash BC29 Base Application resource profile and exact immutable Apps530 Foundation candidate/staging profile; retain523as a separate controlled fixture and reject the same-version TestApps collision. Exercise every manifest identity field with genuine Base and Foundation bytes, and align the documented catalog/cache and profile limits. Pipeline/signing settings and actual Windows runner/runtime/trust gates remain unchanged.


### Fixed (2026-10-07) - selective Data Exchange localization (#72, #74)

- Localize discovery text in `DataExch Type Set Impl ori` (70013531), `DataExch Export Run Impl ori` (70013534), `DataExch Def Export Impl ori` (70013536), `DataExch Entry Del Impl ori` (70013544) and `DataExch Def Import Impl ori` (70013545), plus six existing refusal labels in Definition Export, Definition Import and Entry Delete. `Attachments Build Tests ori` (96274) asserts exact discovery text in English and Icelandic; `Storage Setup Page Tests` (96207) orders Record declarations before TestPage without changing assertions. Eight TypeSet/ExportRun execution contexts remain deferred. Compiled shipping translations and runtime verification remain pending.

### Fixed (2026-10-07) - registered parameter metadata (#69)

- Delegate parameter chapters in `DataExch Type Set Impl ori` (70013531), `DataExch Export Run Impl ori` (70013534) and `DataExch Def Export Impl ori` (70013536) to `Storage Contract Parts ori` (70013500), documenting the shipped optional `description` and JSON string types without changing wire keys or execution. `Storage Contract Batch2 Tests` (96216) asserts exact registered parameter counts, types, requiredness and uniqueness. The tests also verify replacement of stale metadata and the canonical `error` property for single/collected bilingual refusals; runtime verification remains pending.

### Fixed (2026-10-07) - duplicate Data Exchange type-list contract case

- Remove the redundant `DataExchange.Type.List` response branch from `Storage Contract Parts ori` (70013500), preserving the localized `count` and `types` fields returned by `Data Exchange Query ori` (70013520). `Storage Contract Batch2 Tests` (96216) covers unique typed response metadata, a deterministically empty parameterless request and exactly two seeded public-dispatcher rows with integer count, array shape and row contents. Full company rows are preserved/restored in the owned disposable test company; runtime verification remains required.

### Fixed (2026-10-07) - canonical compilation and regression fixtures (#74)

- Isolate `Attachments Build Tests ori` (96274) fixture keys across dispatcher calls, create valid Data Exchange header/line/field relationships for the direct license-refusal check, and use standard XMLport 1225 exported XML for the import-refusal fixture. Preserve all response and persisted-state assertions; runtime verification remains required.
- Persist the two license-refusal fixtures in `Attachments Build Tests ori` (96274) before `asserterror`, so error rollback cannot remove their setup. Preserve license and row-content assertions, verify the exported definition remains, and delete only each test's fixture afterward. Amended runtime verification remains pending.

### Fixed (2026-10-06) - main AL compile failures after #68 and #73

- Restore Microsoft symbol resolution in `Storage Data Restriction ori` (10035663), `DataExch Type Set Impl ori` (70013531), `DataExch Export Run Impl ori` (70013534) and `DataExch Def Export Impl ori` (70013536) by importing the namespaces that own their tables.
- Remove codeunit ID collisions: `DataExch Entry Del Impl ori` uses 70013544 and `DataExch Def Import Impl ori` uses 70013545. Existing Help Get (70013521) and Type List (70013524) keep their IDs. Correct colliding message-type ordinals in `DataExch Import MsgType ori` (70013511, Import.Run 70013522) and `DataExch DefDel MsgType ori` (70013514, Definition.Delete 70013523); message names and implementation bindings stay the same.
- Use standard XMLport 1225 (`Imp / Exp Data Exch Def & Map`) for the existing unregistered `DataExch Def Import Impl ori` (70013545), retaining UTF-8 input. Protect both `Data Exch.` incoming-document relationship fields in the existing unregistered `DataExch Entry Del Impl ori` (70013544), including stale pointers.
- Shorten enumextension 70013519 to `DataExch Export MsgType ori`; retain `DataExchange.Export.Run` ordinal 70013519, its locked caption and all interface bindings. Align touched AL filenames with their declared names.
- Adopt `Attachments Build Tests ori` (96274) from PR87 with its five existing contract/dispatch tests, and add registered-message persisted-state and unlicensed direct-interface regressions. Correct the three `Force=false` calls in `Storage Link Guard Tests` (96214) and `Storage Upload Tests` (96205), and align dispatcher response buffers with Foundation's `Text[100]` signature. No test-only registration or licensing bypass is added; complete licensed direct-interface/runtime verification remains pending.
- Add `tools/Test-UniqueObjectIds.ps1` to detect duplicate object IDs and duplicate value ordinals across extensions of the same enum, with synthetic positive and negative cases. The free-ID ledger in `.claude/CLAUDE.md` records the repaired allocations.

### Fixed (2026-10-06) - compilation inputs (#74)

- Resolve Microsoft Data Exchange tables through `System.IO` in `DataExch Type Set Impl ori` (70013531), `DataExch Export Run Impl ori` (70013534), and `DataExch Def Export Impl ori` (70013536).
- Add `Attachments Build Tests ori` (96274) for existing Data Exchange dispatch, stored results, and refusal paths. Add a build-input guard for duplicate object IDs, overlapping enum ordinals, unallocated IDs, self dependencies, and the Foundation 28.0.1.0 floor, with synthetic regression fixtures.


## [28.0.0.4] — 2026-10-07

### Fixed

- `Storage Contract Parts ori` (70013500) removes unused storage requirements from Data Exchange queries and record uploads, documents conditional attachment sources and accepted address aliases, and adds shared shipped Data Exchange mutation chapters for integration by #82.
- `Data Exchange Query ori` (70013520) collects malformed filters, flags, dates and paging values before querying, refuses overlong codes and page sizes above 1000, preserves the zero/default page size of 100, and returns localized actionable error details.
- Read/query discovery wording is localized in `DataExch Def List Impl ori` (70013522), `DataExch Def Get Impl ori` (70013523), `DataExch Type List Impl ori` (70013524), `DataExch Entry List Impl ori` (70013525), and `DataExch Entry Get Impl ori` (70013526). `Storage Contract Batch2 Tests` (96216) adds #69 contract and full-dispatch regression coverage; exact-tip execution and final XLF integration remain verification gates.


### Fixed (2026-10-06) - retry skipped legacy take-over on upgrade (#76)

- `Storage Link Upgrade ori` (10035683) retries the permission-probed `Storage Takeover ori` (10035676) on every company upgrade, before checking the orphan-purge tag. A denied probe remains telemetry-only; a later permitted upgrade can copy legacy data and re-grant roles. Existing destination data and assignments retain the take-over routine's preservation rules. Generated mapping and grant code are unchanged.
- `Storage Takeover Probe Tests` (96210) covers tagged and untagged upgrades, both legacy read-denial paths, denied-then-permitted role re-grant, idempotent retry and populated destination preservation with the existing probe seam. Untagged denial still purges only invalid links and records the purge tag; later retries preserve that one-time boundary. Absent-legacy no-op fixtures explicitly require no residual legacy roles. Genuine restricted-identity install/upgrade and legacy-data lifecycle certification remain required; seam tests do not certify permissions.

### Fixed (2026-10-06) - localized storage refusals (#72)

- Translate response prose and expected-value conjunctions in `Storage Upload Mgt ori` (10035665), `Storage Attachment Mgt ori` (10035635), and `Storage Request Mgt ori` (10035662), preserving embedded wire tokens.
- Harvest the existing Icelandic connection-test messages into source comments in `Storage Setup ori` (table 10035636). Add bilingual dispatch regression cases to `Storage Error Response Tests` (96212) and setup-action TestPage cases to `Storage Setup Page Tests` (96207).
- Correct the agent instructions to locate the archived Foundation takeover generator; generated takeover source remains subject to its separate owner and generator approval.

### Fixed (2026-10-06) - attachment path integrity (#75)
- #75 source continuation: `Storage Ext File Impl ori` (10035661) validates verified Azure account metadata and Blob/File Share address budgets; `Storage Request Mgt ori` (10035662), `Storage Request Reader ori` (10035682) and `Storage Attachment Mgt ori` (10035635) preserve case, protect disabled/root/account aliases, derive each moved link's relative path and check installed native field capacity. External linked moves and unresolved provider capabilities remain explicitly fenced in this incomplete draft; runtime and provider recovery are not certified. `Storage Integrity 75 Tests ori` (96225), `Storage Mock Impl` (96200) and `Storage Mock State` (96201) add real-operation alias and copy-fault readbacks plus provider boundary validation tests.

- `Storage Request Mgt ori` (10035662), `Storage Request Reader ori` (10035682) and `Storage Ext File Impl ori` (10035661) use a shared outer-slash identity, reject unsafe paths, and validate complete base-prefixed addresses. Raw create/copy/move and upload commit refuse attachment-backed destinations with an actionable error; copy/move onto the same canonical source is also refused.
- `Storage Attachment Mgt ori` (10035635) matches legacy slash-spelled links, validates generated offload paths and complete filenames before writes, and prepares link/native path updates before a remote move. `Storage Upload Mgt ori` (10035665) validates names and generated paths before inserting a session and rechecks linked targets before commit.
- `Storage Mock Impl` (96200), `Storage Mock State` (96201) and `Storage Integrity 75 Tests ori` (96225) exercise slash/base resolution, protected destinations, retained upload sessions, path/name boundaries and pre-write connector failure rollback. Runtime verification and provider-specific limit/case policy remain release blockers; this entry does not certify AppSource readiness.

- `DataExch Import Run Impl ori` (70013540) and `DataExch Def Delete Impl ori` (70013543) collect complete input refusals before changing data. `Storage Request Reader ori` (10035682) adds strict mutation readers that reject wrong JSON types, raw values beyond their bounds, and code spellings that Business Central would uppercase or trim. Import remains header-only and deletion preserves reference checks and standard triggers (#82).
- `DataExch Refusal82 Tests ori` (96226) adds dispatched happy/error/boundary, reference readback and postwrite rollback tests for these two operations. ExportRun/TypeSet integration and runtime acceptance remain separately gated; this source change is not release certification.


### Added (2026-10-07) - restricted-role regression preparation (#79)

- Test codeunit `Storage 79 Perm Tests ori` (96218) adds 28 `TestPermissions = Restrictive` regressions for the setup card, setup I/M/D refusal, account discovery, files/directories, upload state and bytes, native creation/offload/open/restore, and shipped Data Exchange discovery/read/write denial. Dedicated test permission sets `Storage79 Test/Setup/Source/Target/Link ori` (96218–96222) and `Storage79 Entry/Column/Def/Field/FldMap/Line/Map/Type ori` (96227–96234) isolate the effective grants without changing product roles. The test app declares its Microsoft Permissions Mock dependency.
- `test/permissions-79.md` records the least-role matrix, actual Foundation API role union, observer versus actor phases, and outstanding canonical PR84, genuine SaaS/provider/legacy and release gates. All existing broad disabled suites are preserved. These are authored regressions; runtime verification is pending, and they do not certify real identities or provider permissions.

### Changed (2026-10-07) - AppSource build evidence (#78)

- Add bounded immutable Foundation Apps/TestApps staging, deterministic helper-file selection, substitution/stale-receipt checks and sanitized rejected-input receipts. Preserve signed Apps bytes and remove only the exact Foundation product collision from test inputs. Genuine collision fixtures cover both download orders and modes; PR91 pipeline application and real verification remain blocked. No AL objects or IDs change.

- Enable CodeCop, UICop and test-app analyzers with `failOn=warning`; add compiler/package hooks and tooling that reject incomplete compiles, wrong inputs, stale receipts and surviving compiled Default friend grants. Preserve the exact Test friend and existing signing policy. Integrate PR87's hash-pinned allocation/dependency guard and all eight regressions. No product AL objects or IDs change. Workflow application, actual product/runtime verification and release readiness remain blocked pending PR84 and infrastructure approval; see `tools/AppSourceBuildGate.md`.

## [28.0.0.4] — 2026-10-06

### Fixed (2026-10-07) - API audit attribution (#77)

- Distinguish provider table `Storage Setup ori` (10035636) from UI page `Storage Setup ori` (10035637); label consumer counts as bounded lexical matches and guard matrix identity/attribution. Preserve all AL access and the publication/registration hold.

### Added (2026-10-06) - AppSource API audit (#77)

- `API-SURFACE.md` and the object/procedure inventories record the shipped AL contract and consumers. `Storage Connector ori` (interface), `Storage Type ori` (enum 10035636) and `Storage Setup ori` (table 10035636) remain public; the provider enum remains extensible. Proposed access reductions for `Storage Attachment Target ori` (enum 10035635) and `Storage Upload Status ori` (enum 10035637) are held pending authoritative publication/baseline and consumer evidence. No AL surface or IDs change.
- Release checklist #83 must obtain authoritative registration for both 10035635–10035684 and 70013500–70013549 plus the `ori` affix. Source declarations and catalog absence do not establish registration. Product/test compilation and runtime verification remain dependent on current-main repair #74 and a usable Foundation package.


### Changed (2026-10-07) - AppSource working-material evidence (#81)

- Refresh the approved internal submission workspace with Foundation 28.0.2.523 provenance, source/asset hashes and issue/PR input owners. Preserve immutable internal-QA and explicit release gates for formal scenarios and the smoke dry-run. No AL objects or IDs changed.

### Added (2026-10-06) - AppSource submission planning (#81)

- Add the Attachments release checklist, independent scenario coverage plan, source market inventory and gated validator sandbox smoke script in `app/docs/appsource/`. Formal scenarios await internal QA. No AL objects or IDs changed.
- Record Gunnar's confirmed new-offer plan: Attachments has no Partner Center offer or existing product ID. Keep `deliverToAppSource` unconfigured until separately authorized offer creation supplies the genuine Attachments ID; creation, submission and publication remain outside #81. No AL objects or IDs changed.

### Changed (2026-10-05) - align with Bifrost Foundation 28.0.1

- The Foundation dependency floor is **28.0.1.0** in `app/app.json` and `test/app.json`, the same floor Bifrost Language Models uses for Foundation 28.0.1. Every 28.0.1.x build is accepted.
- Every table and page now declares `Extensible`. The ones nothing extends are `Extensible = false`; opening one later is non-breaking. `Storage Type ori` stays `Extensible = true` because connector apps extend it.
- `tools/` carries Foundation's source guards (copied from the Language Models alignment, pointed at this app). `Test-HelpLinks` defaults to `attachments`. The Source Guards workflow runs the checks that already pass on this app: no call stack in answers, validated table views, no obsolete, permission coverage, and Icelandic keyword counts. Contract-parameter and mixed-language guards are in `tools/` but not in the workflow yet: shared contract chapters declare keys list types do not read, and several Locked telemetry labels predate that rule. Help Links is not wired in: `businesscentralal/bifrost` main has no `help/attachments` folder yet.
- `.claude/CLAUDE.md`, `AGENTS.md` and the README now name Foundation 28.0.1.0 and the published `attachments` help route, not `hnitbjorg`.
- Document Attachment offload, born-offloaded create and restore now mirror BC 28 `Stored Externally`, `External File Path`, `External Upload Date` and `Stored Internally` when Microsoft's External Storage - Document Attachments app is installed (#11). The link table is unchanged. Incoming documents are not mirrored. Generic `Data.Records` writes to fields 8750-8753 are blocked. A failed mirror is logged as `BFA-EXTSTOR-01` and does not fail the offload or restore.
- Icelandic discovery keywords for `Storage.Upload.Begin`, `Storage.Upload.Commit` and `Storage.Directory.Exists` now have one entry per English keyword (attachments#10).

### Changed (2026-10-04) - CI/CD builds only main; every pull request gets a Pull Request Build

- Build policy only, no app change. `CI/CD` runs on pushes to `main` only, and `Pull Request Build` runs for pull requests into any branch. `.github/AL-Go-Settings.json` sets `CICDPushBranches` to `main` and `CICDPullRequestBranches` to `**`, so Update AL-Go System Files keeps the triggers.



### Issue #72 source localization continuation
- Correct placeholder metadata ordering in "Storage Upload Purge ori" (10035679) so Icelandic purge notifications retain the existing sentence without English placeholder notes; final generated XLF remains with worker7.
- Localized descriptions and selection prose in "Storage Account List Impl ori" (10035639), "Storage Att. Offload Impl ori" (10035641), "Storage Att. Restore Impl ori" (10035642), "Storage Attach Link Impl ori" (10035640), "Storage Attach Record Impl ori" (10035667), "Storage Dir Create Impl ori" (10035644), "Storage Dir Delete Impl ori" (10035645), "Storage Dir Exists Impl ori" (10035646), "Storage Dir List Impl ori" (10035647), "Storage File Copy Impl ori" (10035648), "Storage File Create Impl ori" (10035649), "Storage File Delete Impl ori" (10035650), "Storage File Exists Impl ori" (10035651), "Storage File Get Impl ori" (10035652), "Storage File List Impl ori" (10035653), "Storage File Move Impl ori" (10035654), "Storage Help Get Impl ori" (10035655), "Storage Upload Abort Impl ori" (10035656), "Storage Upload Append Impl ori" (10035657), "Storage Upload Begin Impl ori" (10035658), "Storage Upload Commit Impl ori" (10035659), "Storage Upload Commit Rec ori" (10035669), "Storage Upload Status Impl ori" (10035660). Public wire names, enum values and implementation bindings are unchanged.
- Added English/Icelandic exact production-interface discovery assertions to "Storage Error Response Tests" (96212), and aligned its response content type with the real Foundation Text[100] signature. Final XLF remains worker7-owned; runtime/compiler/guard acceptance is blocked pending canonical PR84 and other owner deliveries.


### Removed (2026-10-01) - markdown help procedure (#61)

- Every message type codeunit drops `GetMessageHelpAsMarkdownDocument`. Foundation removed it from `Msg Interface ori` (core#198); help is the contract chapters that `Help.Implementation.Get` returns. No chapter changed.
- Bifrost Foundation dependency raised to 28.0.0.186, the first Foundation build without the procedure, in `app/app.json` and `test/app.json`.
- The metadata tests in `Storage Connector Tests` and `Storage Upload Tests` iterated the legacy Cloud Events ordinals (72620-72641), so they ran no assertion. They now cover the real message types: direction, description, contract present, response chapter and `storageCode` parameter.
- AGENTS.md, README.md and .claude/CLAUDE.md describe contracts instead of the deleted domain help codeunits; freed ids 10035643 and 10035670-10035675 are recorded.

### Changed (2026-10-01) - external storage writes declare effect irreversible (#65)

- `Storage.File.Create`, `Storage.File.Copy`, `Storage.File.Move`, `Storage.Directory.Create`, `Storage.Upload.Commit` and `Storage.Attachment.Offload` now declare effect `irreversible`: they write to the external storage outside the Business Central transaction, so the Orchestrator's Omit Commit guard refuses them in a rollback chain.
- The effect `changes` text now says what each type changes: the external store, Business Central records only, or nothing.

- **Message type contracts, Batch 1** (`Help.Storage.Get`, `Storage.Account.List`, all
  `Storage.File.*` and `Storage.Directory.*` types): added structured contract chapters
  and contract validation tests.
- **Message type contracts, Batch 2** (Attachments, Upload and DataExchange types): added
  structured contract chapters, bilingual discovery keywords and contract validation tests.
- **Foundation CI probe** (`.AL-Go/settings.json`): the `bc-origo-bifrost-core` `appDependencyProbingPaths` entry uses `"version": "latest"` (`release_status` stays `latestBuild`), so the app builds against the latest Foundation CI build with a Foundation floor of `28.0.0.0`.
- **Install permission-probe diagnostics** in `Storage Takeover ori`: the `WriteDeniedErr` and `ReadDeniedErr` texts are now `Locked` labels. The text is identical, and they only feed telemetry, so there's no translation (xlf) change.
- **Page help links** (`ContextSensitiveHelpPage` on `Attachments Setup ori` and `Storage Conn. Part ori`) now use the renamed docs route `attachments-setup` (`hnitbjorg-setup` renamed to `attachments-setup`).
- **`app.json`**: `help`, `privacyStatement`, `EULA` and `contextSensitiveHelpUrl` now point at the published Bifröst docs (`attachments` routes and Foundation privacy/EULA); `applicationInsightsConnectionString` now uses the shared Application Insights connection string.

### Fixed (2026-09-30) - pin Foundation to 28.0.0.166 (#63)

- The app and the test app are both pinned to Bifrost Foundation 28.0.0.166. Contract batch tests resolve message types with `Enum::"Message Type ori".FromInteger`, so the test app compiles against that pin.

### Fixed (2026-09-29) - Restore main build after #45/#47 AddError conflict (#55)

- `Storage.Directory.Delete` and `Storage.File.Delete` help pass an error code and a resolution to `AddError`, so those calls compile against the three-parameter form.
### Fixed (2026-09-29) - help names current tools and characters (#12)

- `Help.DataExchange.Get` tells the caller to use `invoke_message_type`. The tool-name test now covers every Data Exchange help type, and rendered Storage and Data Exchange help must not contain a literal `\u` escape.
- `Storage.Attachment.Offload` discovers candidates with `Data.Records.Get` (`tableName` and `tableView`) instead of `get_records`.
### Fixed (2026-09-28) - Upload.Begin rejects a fileName that contains folders (#16)

- `Storage.Upload.Begin` rejects a `fileName` that contains `/` or `\` (`fileName must be a file name without folders; use path or folderPath for the destination folder.`) and does not create a session. Help states the default root `bifrost-uploads/`.
### Changed (2026-09-28) - CreateForRecord accepts contentBase64 (#15)

- `Storage.Attachment.CreateForRecord` accepts `contentBase64` as the canonical inline content name and keeps `content` as an alias. Sending both names returns "Supply contentBase64 or content, not both."

### Security (2026-09-29) - generic writes blocked on Storage Attachment Link ori; orphan links purged (#9)

- Generic `Data.Records.Set` writes to `Storage Attachment Link ori` are refused. The error names `Storage.Attachment.Offload / Storage.Attachment.CreateLinked / Storage.Attachment.CreateForRecord`. Reads stay allowed.
- Install and the next per-company upgrade (`Storage Link Upgrade ori`, 10035683, tag `Origo.Bifrost.Attachments-PurgeOrphanLinks-20260928`) delete link rows whose Table ID is 0 or whose Record System Id is empty.
### Changed (2026-09-28) - message types behave like Bifröst Foundation's (Foundation #138, #135, #136, #144, #146)

- **Structured errors.** Every storage message type now answers a bad request the way Foundation does:
  `status` = `Error` with a stable `code` (`MissingParameter`, `InvalidParameterFormat`, `InvalidParameter`,
  `RecordNotFound`, `PreconditionFailed`, `PermissionDenied`, `LimitExceeded`, `BusinessCentralError`),
  `parameter`, `received`, `expected` and `nextStep`. All problems of a request are reported at once
  (`MultipleErrors` with `errors[]`). Examples: an unknown `storageCode` is `RecordNotFound` pointing to
  `Storage.Account.List`; a disabled connection or a closed upload session is `PreconditionFailed`; a
  path with a `..` segment is `InvalidParameter`. Storage connector failures stay `BusinessCentralError`
  with the connector's own text. **Breaking for callers that matched error texts**: several messages were
  reworded, and upload/attachment errors that used to be raised are now answered. Everything the request
  and the data can show is checked before the first database write; a failure after a write is still
  raised, so the write rolls back.
- **Strict request values** (new `Storage Request Reader ori`, codeunit 10035682). Integers are a JSON
  number or a string of digits, GUIDs must parse, base64 must decode. A present but invalid value never
  falls back to a default any more (before, an invalid `incomingDocumentEntryNo` or `tableId` was treated
  as "not given").
- **Search keywords.** The 22 business types implement Foundation's `Msg Discovery ori`: English keywords
  with Icelandic translations, and a selection description that separates each type from its siblings.
  `Help.Storage.Get` stays technical and has none. The Icelandic keywords are a first draft for review.
- **Chunks as large as one call allows.** A chunk (and a single `Storage.File.Create` or inline
  `content`) may carry up to 240 MiB (251,658,240 bytes); the base64 text then stays under Business
  Central online's 350 MB OData request limit. `Storage.Upload.Begin` returns `chunkSizeHint` (was
  49,152) and the new `maxChunkBytes`, both 240 MiB, so a file takes as few billable messages as possible.
  Larger content is refused with `LimitExceeded`.
- **Filter tables.** `Storage.Attachment.Offload` and `Restore` report `Document Attachment`,
  `Storage.Attachment.CreateLinked` reports `Incoming Document` (was 0).
- **Help.** Every help document has Foundation's sections (Overview, Request Parameters, Response Shape,
  Errors with a `code` column, Related Message Types); the old `{status, error}` failure block is gone
  because Foundation appends the shared error section. Fixed: `invoke_message_type` tool name (was
  `call_message_type`), line breaks that rendered as a literal `\`, and `→`/`—` shown as text in
  the overview. `Help.Storage.Get`'s own help is now a standard help document followed by the overview.
- **Tests.** New `Storage Msg Conformance Tests` (96211, Foundation's rules 1-6 plus keyword coverage for
  every type, no allow-list) and `Storage Error Response Tests` (96212) and setup-action TestPage cases to `Storage Setup Page Tests` (96207). Existing tests assert the
  structured answers instead of raised texts.
- **Foundation.** Requires a Foundation build with `Msg Discovery ori` and `Bifrost Error Code ori`
  (#149, #153) and the structured-error hand-over of core#153, #164 and #165; built and tested against the stack up to #169.

### Added (2026-09-28) - Data Exchange Phase 0 (#22)

- Read-only discovery message types `Help.DataExchange.Get`, `DataExchange.Definition.List`, `DataExchange.Definition.Get`, `DataExchange.Type.List`, `DataExchange.Entry.List` and `DataExchange.Entry.Get`. Generic `Data.Records.Set` on `Data Exch.` is blocked and the error names `DataExchange.Import.Run / Storage.Upload.CommitToDataExchange`.
- New permission set `BIFROST DataExch ori` (70013548), also granted through `Storage Full ori`.
- `app.json` `idRanges` gains 70013500–70013549.

### Changed (2026-09-28) - document linked-attachment delete guards (#14)

- `Storage.File.Delete` and `Storage.Directory.Delete` help list the linked-attachment guard errors and the resolution: restore with `Storage.Attachment.Restore` or delete the BC attachment first, then delete the file. The overview Connector notes mention the same guard.

### Fixed (2026-09-28) - Help.Storage.Get reports the installed app version (#13)

- `Help.Storage.Get` prints the installed module version (`NavApp.GetCurrentModuleInfo`, culture-invariant major.minor.build.revision) and drops the hard-coded `28.0.11.0` / "Initial release" line.

### Fixed (2026-09-28) - Storage help uses the MCP tool names from Foundation (#12)

- Storage help no longer names `call_message_type` or `get_message_type_help`. It uses `invoke_message_type` and `describe_message_type`, matching Bifrost Foundation after core#64.

### Changed (2026-09-24) - Storage.Upload help after Abort (#17)

- Storage.Upload help: Abort notes now point to the Status not-found result, and the not-found error names `Storage.Upload.Begin`.

### Changed (2026-09-22) - Outbound storage Side effects in help (#18)

- **`Help.Storage.Get` overview** states that Direction describes Business Central data;
  File and Directory Create, Delete, Copy and Move still change external storage even though
  they are Outbound, and agents should treat them as writes when asking for confirmation.
- **Per-type help** for `Storage.File.Create`/`Delete`/`Copy`/`Move` and
  `Storage.Directory.Create`/`Delete` adds a `## Side effects` section via
  `Storage Help Builder ori`.`SetSideEffects`.
- **Tests** extend `Storage Connector Tests` (96204): overview AC01 assertion +
  `MutatingOutboundStorageHelpDocumentsSideEffects` for AC02.

### Changed

- App logo: new Bifröst wordmark with "Powered by origo." tagline; app-name line unchanged.
- Generic `Data.Records.Set` writes to `Storage Setup ori` are now blocked by `Storage Data Restriction ori` (table-write restriction). Reads stay allowed, and callers must use the Bifrost Storage Setup page/flow for setup changes; `Storage.Account.List` behavior is unchanged.

### Changed - docs: CLAUDE.md Foundation pin + next free test id

- **`.claude/CLAUDE.md`**: Bifrost Foundation dependency pin **28.0.0.87** → **28.0.0.102**; next free test id **96211** (drop stale `Test No Source Read` / 96212 bookkeeping after #29).

### Changed (2026-09-15) - permission-tolerant legacy take-over probe (#8)

- **`Storage Takeover ori` probes legacy tabledata before copy** (`TryProbeTakeOverPermissions` /
  `TryRunTakeOverAtInstall`), mirroring Foundation core#43. Sources remain only Cloud Events
  tables 10075985 / 10075986; Access Control write is probed when `CE Storage` role pairs would
  move. First denial skips the whole take-over with one telemetry event (`ORI-BIF-0002`), never
  `Error`. Ambiguity A1: telemetry only + idempotent re-run (no pending flag on multi-row setup).
- **`Storage Takeover State ori` (10035681)** — SingleInstance probe-denial / last-skip seam for
  unit tests (same role as Foundation `Take-Over State ori`).
- **`Storage Install ori`** calls `TryRunTakeOverAtInstall` instead of bare `TakeOverAll`.
- **Tests** `Storage Takeover Probe Tests` (96210) cover AC01 probe-denied, AC02 probe-OK, AC03
  legacy absent; probe-denial seam + `TestPermissions = Disabled` (standing HARD — no
  `Test No Source Read`). Existing Access Control mapping tests (96209) unchanged.
- **Dependencies**: Bifrost Foundation pin → **28.0.0.102** (app + test); `.AL-Go` core probing
  `release_status` → **latestBuild** (prerelease only had 28.0.0.87). App version stays
  **28.0.0.0**.

### Fixed (2026-09-11) - install Setup ori read + Access Control take-over grant

- **`Storage Install ori` grants `tabledata "Setup ori" = R`.** Deploy of 28.0.0.18 failed on
  Bifrost with `TableData 10077901 Setup ori Read` denied at
  `RegisterChangeLogGuardExceptions` during `OnInstallAppPerCompany`. The grant lives on the
  install codeunit's `Permissions` property (not a user-assignable permission set).
- **`Storage Takeover ori` grants `tabledata "Access Control" = RI`.** Legacy-tenant take-over
  inserts matching `BIFROST Attach ori` rows for holders of `CE Storage`; without the grant the
  whole publish rolls back. No delete of legacy rows, so R+I is sufficient.
- **Take-over unit tests TC001–TC003** (`Storage Takeover Tests`, 96209) seed Access Control via
  `RecordRef.Open(2000000053)` and cover grant, idempotent re-run, and empty-legacy exit.

### Security

- Default (release) builds no longer ship the test app's internalsVisibleTo grant; the strip moved to PipelineInitialize.ps1 because Alpaca never ran PreCompileApp.ps1 (core#129).

## [28.0.0.0] - 2026-09-07

### Added (2026-09-07) - Setup Wizard action

- **`Attachments Setup ori` gained a promoted `Setup Wizard` action** that opens Bifröst
  Foundation's `Setup Wizard ori`, matching the pattern already shipped on the other Bifröst
  apps' own setup pages. It enables outbound HTTP client requests for every registered Bifröst
  app and walks through each app's credentials in one optional, skippable flow - the
  administrator no longer has to find the shared **Bifröst Setup** page separately to run it.

### Changed (2026-09-07) - setup notifications and wizard

Across the Bifröst family, a setup notification is now raised in exactly one place: Bifröst
Foundation's shared **Bifröst Setup** page, with a single action, *Start setup wizard*. A module
no longer nags on its own setup page, so an administrator sees one list of what still needs
configuring instead of one notification per app, each in a different place.

- **New codeunit `Attachments Registration ori` (10035680).** It subscribes to Foundation's
  `App Registry ori.OnRegisterApps` and registers this app with its id, its display name and
  `Attachments Setup ori` as the page to open. Without it, the shared setup page cannot name this
  module or point the administrator anywhere. Added to `BIFROST Attach ori` and `Storage Full ori`.
- **`Attachments Setup ori` no longer raises the "Allow HttpClient Requests" notification.** Its
  `OnOpenPage` trigger, the `ShowHttpClientNotification` procedure and the three labels behind it
  are gone; Foundation reports the same condition through `App Registry ori.IsHttpEnabled`.
- **Codeunit `Storage Http Notif. Action ori` (10035666) deleted.** It existed only to carry the
  two notification actions. Its id is free but is not reused. (Permission set 10035666
  `BIFROST Attach ori` is unaffected - object types have separate id spaces.)
- **Tests.** New codeunit `Storage App Registry Tests` (96208) asserts that
  `App Registry ori.GetApps` lists this app under the id from `NavApp.GetCurrentModuleInfo` and
  points at page `Attachments Setup ori`. `Storage Setup Page Tests` (96207) dropped its
  `SendNotificationHandler` - opening the setup page no longer sends anything to handle.

### Changed (2026-09-07) - tests run on Foundation's public API

- The test app no longer depends on Bifröst Foundation's internals: Bifrost Attachments - Tests has been removed
  from Foundation's `internalsVisibleTo`, and the test suite compiles and runs against a Foundation
  package that does not grant it. No test code had to change - the suite never touched a Foundation internal.


### Changed (2026-09-07)

- **Restoring an attachment now removes the database link before it deletes the remote copy** (`Storage.Attachment.Restore`). The remote delete is the only irreversible step, so it runs last: if anything after it had failed, the transaction would have rolled the record back to the offloaded state with the only copy of the file already gone. In this order a failing delete rolls the whole restore back instead — the attachment stays offloaded and its remote copy stays where the link says it is. The same discipline `Storage.Attachment.Offload` already followed.
- **Reads narrowed.** `SetLoadFields` on every attachment-link lookup in `Storage Attachment Mgt ori` and `Storage Attachment Subscr ori` (the subscribers run on every attachment the user opens), on the `NAV App Setting` read behind the setup wizard's HTTP-client check, and `ReadIsolation = ReadCommitted` on the `Storage.Account.List` scan and the permission take-over scan.

### Fixed (2026-09-07)

- **Assisted-setup wizard strings corrected to the app's current name.** The assisted setup entry registered by `Storage Install ori` (title and short title) and the wizard page `Storage Setup Wizard ori` itself (page caption, welcome step, HTTP step instructional text) still said "Bifrost Storage" / "Bifröst geymsla" - a leftover from before the app was renamed to Bifrost Attachments. They now say "Bifrost Attachments" / "Bifröst viðhengi", matching the rest of the app. References to the separate, still-named `Storage Setup ori` page and the shared Bifröst Setup page were left untouched, since those objects were not renamed.

### Security (2026-09-07)

- **Relative path segments are rejected.** A connection's `Base Path` is its only confinement boundary, so a caller-supplied path whose segments include `.` or `..` — in either slash direction — is now refused. `Storage.File.*` and `Storage.Directory.*` answer `status = Error` naming the rejected path; the attachment and upload folder helpers raise the same error. The production connector re-checks the path in `ResolvePath`, so every route into external file storage is covered, not just the message types. Dots inside a file name (`my..archive.v1.txt`) stay legal — only whole segments are rejected. Four unit tests cover it.

### Renamed before release (2026-09-06)

The app was called **Bifrost Hnitbjorg** while it was being built. Bifröst apps are named after what they do, not after a Norse hall, so everything below was renamed before the first release. Nothing has shipped, so there is no upgrade path to keep: no object id changed, and no `Storage.*` message type key changed. Object names still start with `Storage` - that is the domain, not a brand.

- App `Bifrost Hnitbjorg` -> **`Bifrost Attachments`** (Icelandic "Bifröst viðhengi"); test app `Bifrost Attachments - Tests`.
- Namespace `Origo.Bifrost.Hnitbjorg` -> **`Origo.Bifrost.Attachments`** (tests `Origo.Bifrost.Attachments.Test`).
- Repository `businesscentralal/bc-origo-bifrost-hnitbjorg` -> `businesscentralal/bc-origo-bifrost-attachments`.
- Page `Hnitbjorg Setup ori` -> **`Attachments Setup ori`** (id 10035677 unchanged).
- Permission set `BIFROST Hnitbj. ori` -> **`BIFROST Attach ori`** (id 10035666 unchanged). `Storage Takeover ori` re-grants the new role id to every user who held the legacy `CE Storage` set.
- Upgrade tag `Origo.Bifrost.Hnitbjorg-Initial-20260905` -> `Origo.Bifrost.Attachments-Initial-20260905`.
- The documentation site slug stays `hnitbjorg` for now (`help`, `contextSensitiveHelpUrl` and `ContextSensitiveHelpPage = 'hnitbjorg-setup'`); the folders in `businesscentralal/bifrost` are renamed in a separate change, and the app.json URLs follow then.

### Changed (2026-09-06)

- **Take-over hardened and install simplified** (PR #1 review). Every `DataTransfer` field in `Storage Takeover ori` is now guarded by `RecordRef.FieldExist`, the pattern Nornir already uses: the published Cloud Events Storage schema is not byte-identical across environments, and a missing field would otherwise fail the whole install. `Storage Takeover ori` is no longer an install codeunit - it exposes `TakeOverAll()`, which `Storage Install ori.OnInstallAppPerCompany` calls before it registers anything of its own, so the app has one install entry point with a visible step order.
- **`BIFROST Attach ori` is now a complete role.** It granted only `tabledata "Storage Setup ori"`, so nobody could use the app with it alone. It now carries the four tables, all 43 codeunits and all six pages. `Storage Full ori`, the extension of Foundation's `BIFROST Full ori`, was missing four codeunits and the setup wizard page; both lists are now complete and identical.
- **`keyVaultUrls` removed from `app.json`.** No AL code in this app reads an Azure key vault - secrets go through Foundation's `Secret Store ori`.

- **Own setup page, one entry on the Bifröst Setup page.** Bifrost Attachments now follows the
  shared platform setup pattern. A new page `Attachments Setup ori` (10035677, help slug
  `hnitbjorg-setup`) is the single place where the module is configured: it embeds the storage
  connections in the new list part `Storage Conn. Part ori` (10035678) and carries the four
  actions that used to sit on the shared Bifröst Setup page - Storage Setup Wizard, Storage
  Setup (file accounts), Bifrost Storage Setup and Purge Upload Sessions - plus the
  "HttpClient requests are not enabled" notification, which now appears when this page is
  opened instead of on the shared page.
- `Setup Ext. ori` (10035635) is reduced to exactly one action: a `Bifrost Attachments Setup`
  entry in the Apps group that opens `Attachments Setup ori`, with the matching promoted
  actionref in `Category_Apps`. The `Storage` navigation group, its four actions, the
  `OnOpenPage` trigger and the notification were removed from the extension, so the shared
  Bifröst Setup page stays owned by Bifröst Foundation.
- The inline purge logic moved out of the page extension into the new codeunit
  `Storage Upload Purge ori` (10035679), which deletes abandoned upload sessions and their
  chunks and reports the counts. It is unit-tested; the page action only calls it.
- `Storage Setup ori` is no longer searchable (`UsageCategory = None`). Dependent-app setup pages are reached only from the Bifröst Setup page so that Tell Me is not crowded (portfolio rule).
- Help and documentation moved to <https://businesscentralal.github.io/bifrost>. The `app/Help/` and `app/docs/` folders were removed from this repository; all public content now lives in the businesscentralal/bifrost site repository. `help` in `app.json` points at <https://businesscentralal.github.io/bifrost/en-us/hnitbjorg/> and `contextSensitiveHelpUrl` at `https://businesscentralal.github.io/bifrost/{0}/help/hnitbjorg/`.
- Context-sensitive help pages are now addressed by Docusaurus page slug instead of an HTML file name: `hnitbjorg-setup` (Attachments Setup ori, Storage Conn. Part ori), `storage-setup` (Storage Setup ori, Storage Setup Wizard ori), `storage-card` (Storage Card ori) and `storage-account-lookup` (Storage Account Lookup ori).

### Rebrand: Origo Cloud Events Storage -> Bifrost Attachments

This release replaces the published AppSource app *Origo Cloud Events Storage* with a new app,
**Bifrost Attachments**, the storage module of the Bifröst platform. The two apps can be installed
side by side; the new app takes the old app's data over on its first install, so no manual data
migration is needed before the old app is uninstalled.

### Added

- **Data take-over on first install.** A new install codeunit `Storage Takeover ori`
  (10035676) runs once per company when the app is installed. It copies
  `CE Storage Attachment Link` (10075985) into `Storage Attachment Link ori` (10035635) and
  `Cloud Events Storage Setup` (10075986) into `Storage Setup ori` (10035636) with
  `DataTransfer`, but only when the old table still exists in the database and the new table is
  empty, so re-installing never overwrites live data. Every user that held the old
  `CE Storage` permission set is granted `BIFROST Attach ori` through the `Access Control`
  table. Transient tables — upload sessions and upload chunks — are deliberately not copied;
  an upload in flight during the switch must be restarted. The codeunit is generated by
  `tools/gen_install.py` and is not hand-edited.
- **Six domain help codeunits.** `Storage Account Help ori` (10035670),
  `Storage File Help ori` (10035671), `Storage Dir Help ori` (10035672),
  `Storage Attachment Help ori` (10035673), `Storage Upload Help ori` (10035674) and
  `Storage Overview Help ori` (10035675) now hold the Markdown help contract for their domain.
  Every `* Impl ori` codeunit routes its `GetMessageHelpAsMarkdownDocument` to the help codeunit
  of its domain instead of building the document inline, so the request contract for a whole
  domain is described in one place and stays consistent across its message types.

### Changed

- **New app identity.** App id `672df32a-a0c5-4a22-b591-0efa38023e95` (was
  `7acf9361-f558-442b-a516-f5e5dd92aecb`); test app `Bifrost Attachments - Tests`, id
  `7cdb530b-b74b-446b-9ece-80e2b911bfb3`. Version reset to 28.0.0.0. App name
  `Origo Cloud Events Storage` -> **Bifrost Attachments**, shown to users as *Bifröst viðhengi*.
- **New object ID range** 10035635–10035684, migrated from the Cloud Events Storage range
  10075985–10076034 with an offset of −40350; object numbers keep their relative order. The
  test app moves from 92700–92799 to 96200–96299 (offset +3500), so the Bifröst test app can be
  installed next to the legacy Cloud Events test app.
- **Dependency swapped** from `Origo Cloud Events Core` to **Bifrost Foundation**
  (`7505e808-6e52-4b96-a328-82573391297a`, version 28.0.0.0). The message-type interface is
  Foundation's `Msg Interface ori` and the enum extended is Foundation's `Message Type ori`.
- **Namespace** `Origo.APP.CloudEvents.Storage` -> `Origo.Bifrost.Attachments`; the test app uses
  `Origo.Bifrost.Attachments.Test`.
- **Object names.** The `CE` prefix and the words "Cloud Events" were dropped from every object
  name, and every object now carries the mandatory AppSource affix ` ori` — for example
  `CE Storage Attachment Link` -> `Storage Attachment Link ori`,
  `Cloud Events Storage Setup` -> `Storage Setup ori`,
  `Cloud Events Storage Card` -> `Storage Card ori`,
  `Cloud Events Storage Type` -> `Storage Type ori`,
  `Cloud Events Setup Ext.` -> `Setup Ext. ori`,
  and the interface `CE Storage Connector` -> `Storage Connector ori`.
  Two names would have exceeded the 30-character limit with the suffix and were abbreviated:
  `CE Storage Attach Offload Impl` -> **`Storage Att. Offload Impl ori`** and
  `CE Storage Attach Restore Impl` -> **`Storage Att. Restore Impl ori`**.
- **Permission sets renamed.** The assignable set `CE Storage` -> `BIFROST Attach ori`, and the
  permission set extension `CE Storage Full` -> `Storage Full ori`, which now extends
  Foundation's `BIFROST Full ori` instead of `CE Full Access ori`.
- **Default storage folders rebranded.** Attachments offloaded without an explicit
  `folderPath` now land under `bifrost-attachments` (was `cloud-events-attachments`), and
  chunked uploads committed without an explicit `path` or `folderPath` land under
  `bifrost-uploads` (was `cloud-events-uploads`). Files written by the old app keep their
  existing paths — the link table records the full path, so offloaded attachments stay
  readable after the take-over. Only newly written files use the new defaults.
- **Icelandic captions** now say "Bifröst".
- **Message type keys are unchanged.** All 23 keys — `Help.Storage.Get`,
  `Storage.Account.List`, the seven `Storage.File.*`, the four `Storage.Directory.*`, the four
  `Storage.Attachment.*` and the six `Storage.Upload.*` types — keep their names, so existing
  callers keep working once they are pointed at the Bifröst API route
  (`origo/bifrost/v1.0`, which Foundation serves alongside the legacy route).
  The JSON request and response shapes are unchanged.

### Upgrade notes

- Install Bifrost Attachments alongside Origo Cloud Events Storage. On the first install per
  company the data and role assignments are taken over automatically.
- Verify the storage connections on **Bifrost Storage Setup** and re-run **Test Connection**
  before uninstalling the old app.
- Complete or abandon any open chunked upload sessions before the switch — sessions and chunks
  are not carried over.
- The old app remains installed and functional until it is removed; both apps read the same
  external storage accounts, so no files need to be moved.

- Clears absent Notes output in "DataExch Entry Del Impl ori" (70013544), retaining false and the real interface signature; adds seeded/repeated/empty-output regression to "Attachments Build Tests ori" (96274) under the bounded internal analyzer disposition.
