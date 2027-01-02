# Bifrost Attachments

**App name:** Bifrost Attachments (display form *Bifröst viðhengi*)  
**Publisher:** Origo — **Version:** 28.3.4.0 in source (AL-Go supplies the build revision) — **Target:** Cloud (BC 28.0 or later, runtime 17.0) — **Requires:** Bifrost Foundation 28.0.19.0\
**App ID:** `672df32a-a0c5-4a22-b591-0efa38023e95` — **Test app ID:** `7cdb530b-b74b-446b-9ece-80e2b911bfb3`  
**Object ID range:** 10035135–10035234 (tests 96200–96299) — **Namespace:** `Origo.Bifrost.Attachments`  
**Environments:** Business Central online (SaaS) and the COSMO Alpaca development containers `bc28-is` (CRONUS IS) and `bc28-w1` (CRONUS International Ltd.)

---

## Overview

Bifrost Attachments is the storage module of the Bifröst platform. It exposes the Business Central
External File Storage facade (Azure Blob Storage, Azure File Share, SharePoint) as 23 Bifröst
message types plus the Data Exchange types, so any external caller can read and write cloud storage, upload large files in
chunks and offload attachments through the same Queue → Task → Data pattern used by the rest of
Bifröst. It is the successor of *Origo Cloud Events Storage*.

The app never holds storage credentials. It stores a reference to a registered Business Central
**File Account**; the connector app that owns that account (Azure Blob Storage, Azure File Share or
SharePoint) owns the secrets.

---

## Functional Flow

Data Exchange read requests do not need a storage connection. For example,
`DataExchange.Definition.List` accepts `{ "direction": "Import" }` without `storageCode`.
`DataExchange.Entry.List` accepts optional definition/date filters and `skip`/`take`; `take` is
0–1000, and omitted or zero uses 100. Invalid values are reported together with
`code`, `parameter`, `received`, `expected` and an actionable `nextStep`.

`Storage.File.List` lists one level at the connection base path or optional `path`. Optional
`nameFilter` uses case-insensitive Business Central leaf-name filters (`*.csv|*.txt`). Each entry
has a relative `path` usable unchanged by Get, Import, CopyToStaging and Delete. Results sort by
case-insensitive leaf name, then exact path. `maxEntries` accepts 1–10000; there is **no cap when
omitted**. `truncated` is true when that cap or the provider page guard leaves entries unreturned.

For per-file transactions, import and perform every Business Central write first, then delete the
external file last. External writes are not rolled back. `process: true` on Import.Run or
CommitToDataExchange is refused under Omit Commit; use Orchestrator.CopyMapping.Run or allow commits.
A refused upload stays Open and retryable. Storage-path imports load the whole file into memory;
a failed read leaves no entry, and a reader failure rolls back the import. The 2 GiB product ceiling
is not a measured capacity for this path; single-call content and CopyToStaging keep their 240 MiB cap.

The Data Exchange types run the Business Central Data Exchange Framework without the user interface:
`DataExchange.Definition.Import` installs a definition from the standard definition XML and
`DataExchange.Definition.Export` writes it back; `DataExchange.Import.Run` (a stored file or inline
content up to 1 MB) and `Storage.Upload.CommitToDataExchange` (a chunked upload) create a Data Exch.
entry and parse its fields; `DataExchange.Entry.Process` applies the mappings to the business tables;
`DataExchange.Export.Run` exports records with a Generic Export definition and
`DataExchange.PaymentExport.Run` exports a payment journal batch, both to storage or inline (up to
1 MB). `DataExchange.Type.Set` binds a Generic Import definition to a type for incoming documents.
Every operation rejects malformed or overlong inputs before writing; a reader, mapping or storage
failure after a write rolls the call back. Omitting `description` in Type.Set preserves its existing
value; an empty string clears it.

For uploads destined for a record, omit `storageCode` in `Storage.Upload.Begin` and finish with
`Storage.Upload.CommitToRecord`. A storage destination requires a connection.
`Storage.Attachment.CreateForRecord` accepts one content source: `contentBase64` (or `content`),
`storageCode` with `path`, or `sourceTarget` with `sourceSystemId`. A JSON object or array in
`contentBase64`, `content`, `storageCode` or `path` is refused with `InvalidParameterFormat`.


1. **Configure a connection.** An administrator opens **Bifröst viðhengi Setup** (`Attachments Setup ori`),
   runs the Storage Setup Wizard to register a File Account, opens Bifrost Storage Setup, picks the
   File Account and saves it as a `Storage Setup ori` row with a short `storageCode`.
2. **Discover.** A caller invokes `Storage.Account.List` to learn which `storageCode` values exist,
   `Help.Storage.Get` for the module overview, and `Help.Implementation.Get` to read the contract
   chapters of any message type.
3. **Work with files and directories.** `Storage.File.*` and `Storage.Directory.*` list, read,
   write, copy, move, delete and probe entries under the connection's base path.
   **From staging (#244):** `Storage.File.CreateFromStaging` writes a Foundation staging row (`stagingId` from
   `Storage.Upload.CommitToStaging` or `Storage.File.CopyToStaging`) to a storage path, and
   `Storage.Attachment.CreateFromStaging` turns it into an offloaded attachment on a record or incoming document.
   Both consume the staging row only on success; any refusal or failure keeps it.
   **Record attachments from chat clients (#238):** `Storage.Attachment.CreateForRecord` and
   `Storage.Upload.CommitToRecord` accept optional `kind` (photo, signature, document, voiceNote), `capturedAt`
   (ISO 8601) and `caption`, stored in `Storage Attach. Meta ori` (no location). `Storage.Attachment.ListForRecord`
   (read) lists a record's document attachments with kind, size and capture metadata, newest first, paged.
   When Business Central copies an attachment while posting, converting a document or renaming a record, the
   copy gets its own row with the same values, also for users without storage rights (#349). Deleting one
   attachment deletes only its own row.
4. **Upload large files in chunks.** `Storage.Upload.Begin` opens a session, `Storage.Upload.Append`
   adds base64 chunks, `Storage.Upload.Status` reports progress, and `Storage.Upload.Commit`
   assembles the chunks and writes the finished file to storage. `Storage.Upload.Abort` discards a
   session. `Storage.Upload.CommitToRecord` commits straight to a Document Attachment or Incoming
   Document instead of to a path.
5. **Offload and restore attachments.** `Storage.Attachment.Offload` moves the content of a
   Document Attachment or an Incoming Document Attachment out of the BC database into cloud storage
   and leaves a `Storage Attachment Link ori` row behind. `Storage.Attachment.Restore` brings it
   back. Event subscribers serve the offloaded content transparently, so the standard BC UI keeps
   working. When Business Central copies an offloaded attachment while posting, converting a document
   or renaming a record, the copy receives its own link to the same storage file. Deleting or restoring
   one attachment preserves the file while another document or incoming-document attachment uses it,
   including through another connection to the same account. The last link deletes the file only if
   Bifröst created it; pre-existing files are preserved. CreateLinked and CreateForRecord continue to
   refuse files already linked to an attachment. Automatic link updates also work for Business Central
   users without storage rights. If such a user deletes the last attachment, the file stays in storage
   and the app logs why. Moving, fetching and deleting files directly still require storage rights.
6. **Link and create.** `Storage.Attachment.CreateLinked` registers an existing storage file as an
   attachment; `Storage.Attachment.CreateForRecord` creates an attachment on a record directly from
   supplied content.
7. **Exchange data.** Install a definition with `DataExchange.Definition.Import`, import a file with
   `DataExchange.Import.Run` or `Storage.Upload.CommitToDataExchange`, inspect the parsed fields with
   `DataExchange.Entry.Get`, write them with `DataExchange.Entry.Process` (or send `process: true`),
   and export records with `DataExchange.Export.Run` or a payment journal with
   `DataExchange.PaymentExport.Run`. `Help.DataExchange.Get` describes the whole pipeline.

---

Missing storage files and folders return `RecordNotFound` on `path` or `sourcePath`, with the caller's original path and a next step naming `Storage.File.List` or `Storage.File.Exists`. Provider failures use localized text without storage account URLs. For incoming documents created with `process: true`, `processErrors` contains objects with `code`, `message` and `nextStep`; `incomingDocumentStatus` reports the stable status name. A failed processing attempt keeps the incoming document for inspection and retry.

## Benefits

- **No database bloat.** Attachment content lives in cloud storage instead of the BC database, while
  the standard Document Attachment and Incoming Document pages behave exactly as before.
- **No credentials in this app.** Only a File Account id is stored; the connector app owns the
  secret, so there is one place to rotate and one place to audit.
- **Any registered connector.** Storage goes through Business Central's External File Storage
  interface; no minimum connector version or build is required.
- **Large files without timeouts.** Chunked uploads split a file into sessions and chunks, so a
  multi-hundred-megabyte upload never depends on a single request completing.
- **One contract for every caller.** The same 39 message types (23 storage, 16 Data Exchange) serve the BC client, the Bifröst MCP
  server and any external integration, and each type documents itself at runtime.
- **Bilingual captions.** The app carries en-US and is-IS caption resources and uses the ` ori`
  object affix. AppSource readiness and affix/range registration evidence remain open in [#83](https://github.com/businesscentralal/bc-origo-bifrost-attachments/issues/83).
- **Safe succession.** On first install the app takes its data over from the published *Origo Cloud
  Events Storage* app, so an existing tenant keeps its connections and attachment links.

---

## Logic Flow

```
caller ─► Bifröst Foundation (Queue → Task → Data)
             │
             ▼
        Message Type ori  (extended by "Storage Msg Type ori")
             │  binds to
             ▼
        "<Name> Impl ori" : Msg Interface ori
             │  ExecuteBifrostTask(Argument)
             ▼
        "Storage Request Mgt ori"
             │  ResolveSetup(storageCode) ──► "Storage Setup ori"
             │  RequireParam(...)          ──► RespondWithError on a bad request
             ▼
        Interface "Storage Connector ori"          ("Storage Type ori" selects the implementation)
             │
             ├─ production: "Storage Ext File Impl ori" ──► BC External File Storage facade ──► Azure Blob / File Share / SharePoint
             ├─ Mock:       "Storage Mock Impl ori"      ──► company-local storage, no HTTP
             └─ test:       "Storage Mock Impl"          ──► in-memory mock (test app only)
```

Supporting paths:

- **Uploads** — `Storage Upload Mgt ori` owns `Storage Upload Session ori` and
  `Storage Upload Chunk ori`; `Storage Upload Purge ori` and `Storage Reten. Policy ori` clean them
  up. `Storage Data Restriction ori` blocks both tables from the generic `Data.Records.*` message
  types so callers must use the dedicated `Storage.Upload.*` types.
  While Foundation setup mode is active (public facade `Bifrost Setup Mode ori`), the same codeunit opens only the Data Exchange setup/configuration tables (`Data Exchange Type` and the `Data Exch. Def`, line, column, mapping and field-mapping tables). Foundation logs successful `Data.Records.Set` writes; the restriction checks do not emit duplicate or premature write events. All other restricted tables stay closed (#232). `Help.Storage.Get` explains setup mode in English and Icelandic.
- **Attachments** — `Storage Attachment Mgt ori` owns offload/restore and the
  `Storage Attachment Link ori` table; `Storage Attachment Subscr ori` serves offloaded content back
  to the standard BC pages through event subscribers.
- **Help** — every message type implements Foundation's `Msg Contract ori`; `Help.Implementation.Get`
  returns its chapters (parameters, response, errors, effect, related and more). Shared chapter
  content is built once in `Storage Contract Parts ori`.
- **Lifecycle** — `Storage Install ori` registers the ChangeLog guard exception, the assisted setup
  entry and the upgrade tag; `Storage Takeover ori` copies data over from the published Cloud Events
  Storage app on first install per company.

---

## Setup & Configuration

| Step | Where | What |
| --- | --- | --- |
| 1 | Extension Management (page 2500) | Nothing for Bifrost Attachments: it makes no HTTP requests itself and registers as an app that does not need them. The storage connector is a separate app. If it cannot reach the storage, an administrator may need to turn on **Allow HttpClient Requests** for the connector app. |
| 2 | Business Central **File Accounts** | Register and configure the storage account in the Azure Blob Storage, Azure File Share or SharePoint connector app. That app owns the credentials. |
| 3 | **Bifröst** → **Setup** in the menu bar (or **Related**) → **Bifrost Attachments Setup**, or **Bifröst Setup** → *Apps* → **Bifröst viðhengi** | Open `Attachments Setup ori` (page 10035135), the single place this module is configured. |
| 4 | `Storage Conn. Part ori` on that page | Add one row per connection. |
| 5 | `Storage Card ori` | Fill in the connection and test it. |

`Storage Setup ori` (table 10035137) fields:

| Field | Purpose |
| --- | --- |
| `Code` | The `storageCode` callers pass in every message. |
| `Description` | Free text shown in lists and returned by `Storage.Account.List`. |
| `Storage Type` | Selects the `Storage Connector ori` implementation (*External File Storage* or credential-free *Mock*; partner extensions supported). |
| `Connector` | The BC `Ext. File Storage Connector` to use. |
| `File Account Id` / `File Account Name` | The registered File Account this connection resolves to. |
| `Base Path` | Root all paths are resolved against. |
| `Enabled` | Whether the connection accepts requests. |

Actions available from `Attachments Setup ori`: **Storage Setup Wizard**, **File Accounts**,
**Bifrost Storage Setup** and **Purge Upload Sessions**.

Permissions: assign **`BIFROST Attach ori`** (caption *Bifrost Storage*) to users who need the
module. Administrators who already hold Foundation's `BIFROST Full ori` role get the same grants
through `Storage Full ori` and need no second assignment.

---

Reading an attachment needs no Bifröst permission set: a user who may open it in Business Central
gets its content, also when the file is in external storage. The app grants that read only; the
storage tables and message types still require the permission set. If such a read fails, the user
sees a general message without the storage path, the connection or the provider's text.

## Protect attachment-backed files

`/invoices/scan.pdf/` and `invoices/scan.pdf` address the same file under the configured base path.
Raw file create, copy, move destinations and upload commit refuse a destination referenced by an attachment link.
Use `Storage.Attachment.*` to mutate attachments. A rejected upload commit retains the open session and its chunks.
Copy or move to the same canonical source path is refused before writing.
A connection that attachments keep their content in cannot be deleted or renamed; the message gives the number of attachments.
A link whose connection no longer exists does not stop file calls on other connections. A write, delete, move or link on a
non-Mock connection is refused with `PreconditionFailed` only when its full path equals the link path or ends with `/` plus it.
A permitted linked-source move updates the matching link and available native path metadata before the remote move.

Directory `/` denotes the connection root; a file path cannot denote that root. Relative segments,
backslashes, empty inner segments, control characters, segment-edge spaces and trailing dots are rejected.
Complete relative and base-prefixed paths must fit 2,048 characters; upload/link filenames must fit 250,
and attachment extensions must fit the native 30-character field. Generated offload paths are checked before
clearing local content. These storage-field limits do not certify provider compatibility: provider-specific
limits, account-root semantics, case aliases and real-provider verification remain open under #75.

---

## Example Scenario

A supplier portal has to attach a 40 MB signed contract PDF to purchase invoice `PI-100234` and
keep it out of the Business Central database.

1. `Storage.Account.List` → the portal learns the connection code `BLOB01` is enabled.
2. `Storage.Upload.Begin` with `{"storageCode":"BLOB01","fileName":"PI-100234-contract.pdf"}`
   → returns an `uploadId`.
3. `Storage.Upload.Append` × 20, each with the `uploadId` and one base64 2 MB chunk.
   `Storage.Upload.Status` can be polled at any point to confirm the chunk count received.
4. `Storage.Upload.CommitToRecord` with the `uploadId` and the purchase invoice's `recordSystemId`
   → the chunks are assembled, written to storage under the connection's base path, a
   `Document Attachment` row is created for the invoice and a `Storage Attachment Link ori` row
   records where the content actually lives.
5. A buyer opens the purchase invoice in Business Central and clicks the attachment. The event
   subscribers in `Storage Attachment Subscr ori` fetch the content from cloud storage and serve it
   as if it had been stored in the database all along.

If step 3 or 4 fails — bad `uploadId`, missing chunk, unreachable storage — the response comes back
as `status = Error` with a message naming the cause; no exception escapes to the API, and
`Storage.Upload.Abort` (or the retention policy) discards the half-finished session.

---

## Objects

92 objects, all inside range 10035135–10035234 (renumbered into this single block on 20.10.2026;
the earlier blocks 10035635–10035684 and 70013500–70013549 are released). Ids are unique per
object type, so the same number appears for different types. Ids 10035199–10035234 (36 ids) are used by no
object type and are free; lower ids are free only in the types that do not use them. Every
object carries the mandatory ` ori` affix.

### Tables

| ID | Name | Purpose |
| --- | --- | --- |
| 10035135 | `Storage Attachment Link ori` | Maps a BC attachment to the storage path that holds its content. |
| 10035137 | `Storage Setup ori` | One row per configured storage connection (`storageCode`). |
| 10035138 | `Storage Upload Chunk ori` | Transient chunk buffer for an in-flight chunked upload. |
| 10035139 | `Storage Upload Session ori` | Transient header of an in-flight chunked upload. |

### Table extensions

| ID | Name | Extends | Purpose |
| --- | --- | --- | --- |
| 10035135 | `Storage Doc. Attach. ori` | Document Attachment | Marks a document attachment as offloaded. |
| 10035136 | `Storage Inc. Doc. Attach. ori` | Incoming Document Attachment | Marks an incoming-document attachment as offloaded. |

### Pages

| ID | Name | Purpose |
| --- | --- | --- |
| 10035135 | `Attachments Setup ori` | The module's own setup page — the only place it is configured. |
| 10035136 | `Storage Account Lookup ori` | Picks a registered BC File Account for a connection. |
| 10035137 | `Storage Card ori` | Edits one storage connection and tests it. |
| 10035138 | `Storage Conn. Part ori` | List part embedded in the setup page showing the connections. |
| 10035139 | `Storage Setup ori` | List of storage connections; reached from the setup page, not searchable. |
| 10035140 | `Storage Setup Wizard ori` | Assisted setup: introduction, then the storage connections with the actions **Storage Setup Wizard** and **Bifrost Storage Setup**. It writes no connection. |

### Page extension

| ID | Name | Extends | Purpose |
| --- | --- | --- | --- |
| 10035135 | `Setup Ext. ori` | `Setup ori` (Foundation) | Adds exactly one *Apps* action pointing at `Attachments Setup ori`. |
| 10035136 | `Bifrost Ext. ori` | `Bifrost ori` (Foundation) | Adds **Bifrost Attachments Setup** immediately after **Bifrost Setup** in **Related**, and promotes it to **Setup** in the menu bar. |

### Enums

| ID | Name | Purpose |
| --- | --- | --- |
| 10035135 | `Storage Attachment Target ori` | `DocumentAttachment` / `IncomingDocument`. |
| 10035136 | `Storage Type ori` | Selects the `Storage Connector ori` implementation. |
| 10035137 | `Storage Upload Status ori` | State of a chunked upload session. |

### Enum extension

| ID | Name | Extends | Purpose |
| --- | --- | --- | --- |
| 10035142 | `Storage Msg Type ori` | `Message Type ori` (Foundation) | The 23 storage message types this app publishes (the 16 Data Exchange types are listed below). Captions are `Locked = true` — they are the public wire contract. |

### Interface

| Name | Purpose |
| --- | --- |
| `Storage Connector ori` | Abstraction over one storage backend: test, list, get, create, delete, copy, move, exists, and the directory equivalents. |

### Codeunits

| ID | Name | Purpose |
| --- | --- | --- |
| 10035135 | `Storage Attach Key Subscr ori` | Supplies the primary-key field for the attachment link table to the platform. |
| 10035136 | `Storage Attachment Mgt ori` | Offload, restore, link and create attachments; owns the link table. |
| 10035137 | `Storage Attachment Subscr ori` | Event subscribers that serve offloaded attachment content to the standard BC pages. |
| 10035145 | `Storage Takeover ori` | One-time data take-over from the published *Origo Cloud Events Storage* app. |
| 10035146 | `Storage Takeover State ori` | State seam for the take-over: telemetry-only skip, never Foundation's `Setup ori`. |
| 10035147 | `Storage Install ori` | ChangeLog guard exception, assisted setup entry, upgrade tag. |
| 10035148 | `Storage Link Upgrade ori` | Upgrade codeunit for the attachment link table. |
| 10035149 | `Storage Overview Subscr ori` | Registers the module in Foundation's message-type overview. |
| 10035150 | `Storage Account List Impl ori` | `Storage.Account.List` |
| 10035151 | `Storage Attach Link Impl ori` | `Storage.Attachment.CreateLinked` |
| 10035152 | `Storage Attach Record Impl ori` | `Storage.Attachment.CreateForRecord` |
| 10035153 | `Storage Att. Offload Impl ori` | `Storage.Attachment.Offload` |
| 10035154 | `Storage Att. Restore Impl ori` | `Storage.Attachment.Restore` |
| 10035171 | `Storage Dir Create Impl ori` | `Storage.Directory.Create` |
| 10035172 | `Storage Dir Delete Impl ori` | `Storage.Directory.Delete` |
| 10035173 | `Storage Dir Exists Impl ori` | `Storage.Directory.Exists` |
| 10035174 | `Storage Dir List Impl ori` | `Storage.Directory.List` |
| 10035175 | `Storage File Copy Impl ori` | `Storage.File.Copy` |
| 10035176 | `Storage File Create Impl ori` | `Storage.File.Create` |
| 10035177 | `Storage File Delete Impl ori` | `Storage.File.Delete` |
| 10035178 | `Storage File Exists Impl ori` | `Storage.File.Exists` |
| 10035179 | `Storage File Get Impl ori` | `Storage.File.Get` |
| 10035180 | `Storage File List Impl ori` | `Storage.File.List` |
| 10035181 | `Storage File Move Impl ori` | `Storage.File.Move` |
| 10035182 | `Storage Help Get Impl ori` | `Help.Storage.Get` — the module directory. |
| 10035183 | `Storage Contract Parts ori` | Builds the contract chapters (`Msg Contract ori`) shared by the storage and Data Exchange message types. |
| 10035184 | `Storage Upload Abort Impl ori` | `Storage.Upload.Abort` |
| 10035185 | `Storage Upload Append Impl ori` | `Storage.Upload.Append` |
| 10035186 | `Storage Upload Begin Impl ori` | `Storage.Upload.Begin` |
| 10035188 | `Storage Upload Commit Impl ori` | `Storage.Upload.Commit` |
| 10035189 | `Storage Upload Commit Rec ori` | `Storage.Upload.CommitToRecord` |
| 10035190 | `Storage Upload Status Impl ori` | `Storage.Upload.Status` |
| 10035191 | `Attachments Registration ori` | Registers this app with Foundation's `App Registry ori` so the shared Bifröst Setup page can list it and raise its setup notification. |
| 10035192 | `Storage Ext File Impl ori` | Production `Storage Connector ori` — delegates to the BC External File Storage facade. |
| 10035193 | `Storage Request Mgt ori` | Resolves `storageCode` to a connection and connector, validates parameters, wraps every backend call and shapes the response envelope. |
| 10035194 | `Storage Request Reader ori` | Reads and validates request values and collects structured errors on the argument. |
| 10035195 | `Storage Data Restriction ori` | Blocks the upload session and chunk tables from the generic `Data.Records.*` message types. Execute is inherent (#321): Foundation raises the guard events for every caller. |
| 10035196 | `Storage Reten. Policy ori` | Registers the retention policy for spent upload sessions. |
| 10035197 | `Storage Upload Mgt ori` | Owns the chunked-upload lifecycle and chunk assembly. |
| 10035198 | `Storage Upload Purge ori` | Purges spent upload sessions and their chunks. |
| 10035201 | `Storage File CreateFromStg ori` | `Storage.File.CreateFromStaging` (#244). |
| 10035204 | `Storage Att. CreateFromStg ori` | `Storage.Attachment.CreateFromStaging` (#244). |
| 10035206 | `Storage Att. ListForRecord ori` | `Storage.Attachment.ListForRecord` (#238). Table 10035140 `Storage Attach. Meta ori` and enum 10035138 `Storage Capture Kind ori` hold the capture metadata. |

### Data Exchange objects

| Type | ID | Name | Purpose |
| --- | --- | --- | --- |
| enumextension | 10035135, 10035136, 10035137, 10035138, 10035139, 10035140, 10035141 | `DataExch ... MsgType ori` | The 16 Data Exchange message types on `Message Type ori` (values 10035158–10035173). |
| table | 10035136 | `DataExch Entry Link ori` | Marks a Data Exch. entry created by a Bifröst type (upload, storage path, processed); its retention policy (30 days by default) deletes the entry with the marker. |
| table | 10035142 | `DataExch Entry Line ori` | One row per line definition that `DataExchange.Entry.Process` has completed on an entry; removed with the entry marker. |
| permissionset | 10035136 | `BIFROST DataExch ori` | Data Exchange reads and the type codeunits; table writes stay with the standard BC permissions. |
| codeunit | 10035138 | `Data Exchange Query ori` | Read queries behind the discovery types and `DataExchange.Definition.Export`. |
| codeunit | 10035139 | `DataExch Def Transfer ori` | Definition XML install and dump (XMLport `Imp / Exp Data Exch Def & Map`). |
| codeunit | 10035140 | `DataExch Export Mgt ori` | Generic export, payment export and the storage/inline delivery. |
| codeunit | 10035141 | `DataExch Import Mgt ori` | Import engine: definition checks, entry insert, reader, mappings and the processing result. |
| codeunit | 10035142 | `DataExch Pay Capture ori` | Captures the payment file the base-app export would download. |
| codeunit | 10035143 | `DataExch Process Worker ori` | Isolated run of the mappings for `process: true`. |
| codeunit | 10035144 | `DataExch View Filter ori` | Validates and applies the `tableView` of an export through Foundation. |
| codeunit | 10035155 | `DataExch Def Delete Impl ori` | `DataExchange.Definition.Delete` |
| codeunit | 10035156 | `DataExch Def Export Impl ori` | `DataExchange.Definition.Export` |
| codeunit | 10035158 | `DataExch Def Install Impl ori` | `DataExchange.Definition.Import` |
| codeunit | 10035157, 10035159, 10035161, 10035162, 10035169 | `DataExch Def List/Get, Entry List/Get, Type List Impl ori` | The discovery types. |
| codeunit | 10035160 | `DataExch Entry Delete Impl ori` | `DataExchange.Entry.Delete` |
| codeunit | 10035163 | `DataExch Entry Proc Impl ori` | `DataExchange.Entry.Process` |
| codeunit | 10035164 | `DataExch Export Run Impl ori` | `DataExchange.Export.Run` |
| codeunit | 10035165 | `DataExch Help Get Impl ori` | `Help.DataExchange.Get` |
| codeunit | 10035166 | `DataExch Import Run Impl ori` | `DataExchange.Import.Run` |
| codeunit | 10035167 | `DataExch Inc Doc Proc ori` | Isolated incoming-document processing (#23). |
| codeunit | 10035168 | `DataExch Pay Export Impl ori` | `DataExchange.PaymentExport.Run` |
| codeunit | 10035170 | `DataExch Type Set Impl ori` | `DataExchange.Type.Set` |
| codeunit | 10035187 | `Storage Upload Commit DX ori` | `Storage.Upload.CommitToDataExchange` |

### Permission sets

| Type | ID | Name | Purpose |
| --- | --- | --- | --- |
| permissionset | 10035135 | `BIFROST Attach ori` | Assignable set with everything the module needs (caption *Bifrost Storage*). |
| permissionsetextension | 10035135 | `Storage Full ori` | Adds the same grants to Foundation's `BIFROST Full ori` role. |

---

### Data Exchange request validation

`DataExchange.Import.Run` requires `dataExchDefCode` and one source: `storageCode` with `path` (without `contentBase64` both are required, as before) or `contentBase64` of at most 1 MB. The codes must be nonempty JSON strings of at most 20 characters, already in Business Central uppercase form without surrounding spaces. The path must be a nonempty string of at most 2048 characters with no `.` or `..` segments. The stored file is read and stays unchanged. Import inserts the Data Exch. entry with the file, runs the definition reader and returns `Accepted`, `entryNo`, `dataExchDefCode`, `fileName`, `lineCount`, `fieldCount` and `processed` (plus `processResult` with `process: true`). Bank Statement Import definitions are refused: load a bank statement file on the bank account reconciliation in the Web Client, or through a bank connection; export definitions are refused.

`DataExchange.Export.Run` accepts Generic Export definitions only (import definitions are refused, payment definitions point to `DataExchange.PaymentExport.Run`), `tableId`/`tableName` must be the mapping table, and the `tableView` is validated by Foundation like `Data.Records.Get`. An absent, null or empty `tableId` or `tableName`, and `tableId` 0, count as left out; an empty table ID falls through to `tableName`. For deciding whether a record source was supplied, only absent or null `recordIds` counts as left out; an empty string or empty array is refused with `InvalidParameterFormat`. Supply `tableId`/`tableName` or nonempty `recordIds`; otherwise the request is refused with `MissingParameter` on `tableId`. `tableView` and the key `recordIds` cannot be sent together, even when `recordIds` is null.

A definition written by codeunit 1283 `Export Generic XML`, 10035207 `DataExch Json Writer`, 10035208 `DataExch Csv Writer` or 10035209 `DataExch Xml Writer` can have more line definitions than the one that is run, such as a header. `lineFilters` filters them:

```json
{"dataExchDefCode":"INV-XML","lineDef":"DETAIL","tableId":113,"tableView":"WHERE(Document No.=FILTER(103035))","lineFilters":[{"lineDef":"HEADER","tableView":"WHERE(No.=FILTER(103035))"}],"output":"staged"}
```

- A header or footer line definition writes one record. On another table it must select exactly one record, or one group with Data Exch. Field Grouping; otherwise the call is refused with `PreconditionFailed`. On the source table without an item it takes the first record of the selection.
- A further Detail line definition without an item exports its whole table, or the selection when it is on the source table.
- Line definitions on the same table share one filter: name all of them with the same `tableView`, or none.
- The caller needs read permission to the table of every line definition and, with `lineFilters`, write permission to table 1233 `Data Exch. Table Filter`.
- The standard mapping codeunit 1269 applies the filter; another mapping codeunit must read "Table Filters" itself. Other writers refuse `lineFilters`.
- Export several documents with one call each, or as [one XML file with several headers](#xml-files-with-several-headers).

#### XML files with several headers

Codeunit 1283 writes one header per file. For several headers, each with only its own lines, set File Type Xml and Reading/Writing Codeunit 10035209 `DataExch Xml Writer`:

| Line definition | Parent Code | Data Line Tag | Columns (Path) | Field mapping |
|---|---|---|---|---|
| `ROOT` (Header) | | | `/Invoices`, `/Invoices/Company` | Company Information |
| `HEADER` (Header) | | `/Invoices` | `/Invoice/No` | table 112, field 3 `No.` |
| `LINES` (Detail) | `HEADER` | `/Invoices/Invoice` | blank Path (the key), `/Line/ItemNo` | table 113, field 3 `Document No.` with Target Table ID 112 and Target Field ID 3; field 6 `No.` |

```json
{"dataExchDefCode":"INVOICES-XML","lineDef":"LINES","tableId":113,"tableView":"WHERE(Document No.=FILTER(103034|103035))","lineFilters":[{"lineDef":"HEADER","tableView":"WHERE(No.=FILTER(103034|103035))"}],"output":"staged"}
```

```xml
<Invoices><Company>CRONUS</Company><Invoice><No>103034</No><Line><ItemNo>1000</ItemNo></Line></Invoice><Invoice><No>103035</No><Line><ItemNo>1001</ItemNo></Line></Invoice></Invoices>
```

- Exactly one line definition has a blank Data Line Tag and a blank Parent Code. It writes the root and is not the one that is run.
- Parent Code names the line definition of the header. Target Table ID and Target Field ID on the field mapping of the key name the key field of the header, which the header must map to a column too. Several such mappings are one composite key, and all must match. A key column with a blank Path is not written.
- The pages of Business Central show no Target fields. Set them by importing the definition with `DataExchange.Definition.Import`; `DataExchange.Definition.Get` returns `parentCode`, `targetTableId` and `targetFieldId`.
- The first part of the column paths is the element written once per record, so all columns of a line definition share it. Data Line Tag of linked lines is the header's Data Line Tag plus that element, or an element below it that a column of the header writes.
- Order: root, headers, other line definitions, then the line definition that is run. Headers and lines keep the order of their selections, and the codes of the line definitions do not matter.
- The headers come from their `lineFilters` item, or from the main selection when they are on the table that is run. Without an item on another table, more than one record is refused. The root and a header without linked lines write one record. `recordCount` counts the main selection.
- A header without lines is written. A selected line without a selected header, and two selected headers with the same key, are refused with `PreconditionFailed` on `lineFilters` before any write.
- A definition that cannot be written is refused with `PreconditionFailed` on `dataExchDefCode` before any write, with all problems in one answer: another File Type, no root or more than one, a missing mapping, a Parent Code that is unknown, is the root or is linked itself, a key that is missing or does not fit the header, and the path and tag rules above.
- A Data Line Tag that the file does not have, and mapped keys that differ (for example because of a transformation rule), fail the call and roll back. Codeunit 1283 leaves such lines out without an error.
- Declaration, Namespace, attributes in Path and Export If Not Blank work as with codeunit 1283. Event subscribers of codeunit 1283 are not called. The caller also needs read permission to table 1233 `Data Exch. Table Filter`.
- Definitions with codeunit 1283 keep their writer and their file. The JSON and CSV writers and codeunit 1283 ignore Parent Code.

#### JSON files

For a JSON file, set File Type Json and Reading/Writing Codeunit 10035207 `DataExch Json Writer` on the Generic Export definition. A Header line definition on Company Information with the column `/Export/CompanyName`, and a Detail line definition on Cust. Ledger Entry with the columns `/Export/Row/CustomerNo` and `/Export/Row/RemainingAmount`, give:

```json
{"Export":{"CompanyName":"CRONUS","Row":[{"CustomerNo":"10000","RemainingAmount":366.15}]}}
```

- Names come from the column's Path, split on `/` with empty parts dropped. The last part is the property name. A Path without a name (blank, `/` or `//`) uses the column Name.
- A Header or Footer line definition writes its first line as properties; the parts before the name are nested objects. The line definition that is run and every further Detail line definition write a list: the part before the name is the list, earlier parts are nested objects, and without one the line definition code names the list.
- Decimal gives a JSON number and Boolean gives `true` or `false`, both read in format 9, so a Data Format or transformation rule on such a column must give format 9 text. Text, Date and DateTime give a string as mapped. A Text column on a number, date or option field follows the session language.
- An empty value is `""` for Text and `null` for the other types, where a value of only spaces counts as empty. With Export If Not Blank the property is left out.
- The file is always UTF-8 without a byte order mark. File Encoding, Data Line Tag and Namespace are ignored.
- Refused before any write with `PreconditionFailed` on `dataExchDefCode`: another File Type, a column with neither Path nor Name, a Path containing `[` or `@`, columns of one list with different parent paths, one name used twice in the same place, and another line definition without a mapping.
- With more than one line definition the caller also needs read permission to table 1233 `Data Exch. Table Filter`. A further line definition that selects no records fails the call.

#### CSV files

For a CSV file, set File Type Variable Text, File Encoding UTF-8 and Reading/Writing Codeunit 10035208 `DataExch Csv Writer` on the Generic Export definition. A Header line definition on Company Information and a Detail line definition on Cust. Ledger Entry give:

```
"CRONUS"
"2851","10000","260.65"
```

- One field per column number from 1 to the Column Count of the line definition. A column number without a definition and an empty value are `""` in their own place, also with Export If Not Blank. Rows of different line definitions can have different lengths. Column captions are not written.
- Every value is in double quotes, a quote inside a value is doubled, and a line break stays inside the quotes. Column Separator (also Custom) and Line Separator of the definition are used; every row ends with the line separator.
- Order: other Header line definitions, the line definition that is run, other Detail and then other Footer line definitions, by code in each group. Another Header or Footer line definition writes its first line only. Send `lineDef` with the Detail line when the definition has Header or Footer lines.
- File Encoding is followed: UTF-8 without a byte order mark, UTF-16 little-endian without a byte order mark, WINDOWS or MS-DOS (code page 850). Business Central imports MS-DOS with a different character table; use UTF-8 for a file that Business Central will read again. A value or separator with a letter that WINDOWS or MS-DOS cannot hold fails with `BusinessCentralError` and rolls back. `Data.Content.Convert` needs UTF-8.
- A number or date without a Data Format follows the session language.
- Refused before any write with `PreconditionFailed` on `dataExchDefCode`: another File Type, no Column Separator, a Custom Column Separator that is blank or contains a double quote or a line break, a column number outside the Column Count, and another line definition without a mapping.
- With more than one line definition the caller also needs read permission to table 1233 `Data Exch. Table Filter`.
- Codeunit 1276 with XMLport 1230 also runs in the background, but writes Windows-1252 whatever File Encoding says, writes only the line definition that is run and does not double quotes.

`DataExchange.Definition.Delete` is disabled (#211, Gunnar's decision 05.11.2026): `IsEnabled` is false and every call is refused with `PreconditionFailed` (parameter `type`) in 1033 and 1039 without deleting anything; delete Data Exchange definitions in Business Central. The enum value is kept, so there is no breaking change. `DataExchange.Definition.Import` refuses an existing code unless `overwrite` is true.

Input problems are collected before any write with Foundation error codes and `parameter`, `received`, `expected` and `nextStep`. Multiple problems use `errors[]`. Database execution failures propagate through Foundation in the caller transaction; an `OmitCommit` chain must roll back as a unit. Only `process: true` commits, after the import and before the mappings run, so a processing error keeps the imported entry. `DataExchange.PaymentExport.Run` runs the base-app payment export, which commits its own steps.

## Dependencies

| App | ID | Purpose |
| --- | --- | --- |
| Bifrost Foundation | `7505e808-6e52-4b96-a328-82573391297a` | Origo 28.0.3.530 or later — the message-type kernel (`Message Type ori`, `Msg Interface ori`, `Message Argument ori`, the Queue → Task → Data API route). |

The test app additionally depends on Bifrost Attachments itself and on Microsoft's
Tests-TestLibraries, Application Test Library, Library Assert, Test Runner, Any and
Library Variable Storage. The dedicated #79 restrictive suite also declares Microsoft
Permissions Mock; its role fixtures and remaining verification gates are recorded in
[the #79 permission matrix](test/permissions-79.md).

At runtime, at least one Business Central external file storage connector app (Azure Blob
Storage, Azure File Share or SharePoint) must be installed and configured. Those apps own the
credentials — this app only stores a registered File Account id.

---

## Repository layout

| Folder | Content |
| --- | --- |
| `app/` | The AppSource app (`Bifrost Attachments`) |
| `app/src/MessageTypes/` | Message type implementations and the six domain help codeunits |
| `app/src/Storage/` | Connector interface, production implementation, request helper |
| `app/src/Attachments/` | Attachment offload/restore, link table, table extensions |
| `app/src/Upload/` | Chunked upload session and chunk tables, upload manager, retention policy |
| `app/src/Setup/` | Setup page, connection part, wizard, card and lookup pages |
| `app/src/Install/` | `Storage Takeover ori` — data take-over from the published legacy app |
| `app/src/Permissions/` | `BIFROST Attach ori` and the `Storage Full ori` extension |
| `test/` | Test app (`Bifrost Attachments - Tests`) |
| `test/reports/` | End-to-end message-type test reports and PR gateway reports (internal, not published) |
| `.AL-Go/`, `.github/` | AL-Go for GitHub / COSMO Alpaca pipeline configuration |

---

## Development

- Inventory #80 candidate receipts with [the offline collector](tools/CandidateEvidence.md).
  Its local consistency result does not certify a runner or release.

Story #79 adds test codeunit `Storage 79 Perm Tests ori` (96218) with 28 permission-enabled
regressions and 13 test-only permission sets (96218–96222, 96227–96234). All 120 existing
baseline tests remain unchanged. These tests are authored and await the canonical PR84
compile repair and runtime verification. Genuine SaaS identity/provider certification
remains a separate operator access gate; see [the permission matrix](test/permissions-79.md).


- AppSource compiler/package tooling and its verification holds are described in
  [tools/AppSourceBuildGate.md](tools/AppSourceBuildGate.md). The #78 hooks enforce
  final analyzer settings and current-run compiler/NAVX receipts; post-pipeline
  and post-Sign workflow wiring still requires infrastructure approval.
- Open `al.code-workspace` in VS Code.
- Development containers: COSMO Alpaca `bc28-is` (CRONUS IS) and `bc28-w1` (CRONUS International
  Ltd.), both defined in `app/.vscode/launch.json` — git-ignored and the authority for the
  instance ids. Publish and run the unit tests on **both**; select the target with
  `-LaunchConfiguration 'launch: bc28-w1'`.
- Compile locally with `alc.exe` plus CodeCop, UICop and AppSourceCop. Symbols live in
  `app/.alpackages`; test symbols in `test/.alpackages`, including the Bifrost Foundation `.app`.

  ```
  alc.exe /project:app /packagecachepath:app/.alpackages /out:app/output/attachments.app ^
          /analyzer:<CodeCop.dll> /analyzer:<UICop.dll> /analyzer:<AppSourceCop.dll>
  ```

- Publish and run tests without VS Code (pwsh 7, credential from the user-level env vars
  `BC28IS_USER` / `BC28IS_PASSWORD`, never from files):
  `bc-origo-bifrost-core/tools/Publish-BifrostApp.ps1 -AppFile <.app>` and
  `bc-origo-bifrost-core/tools/Run-BifrostTests.ps1`.
- Command-line `alc` does not raise AS0011 (mandatory affix); AL-Go CI is the gate, so check the
  ` ori` suffix yourself before pushing.
- `app.json` suppresses **AS0081** only — the advisory that `internalsVisibleTo` exposes internal
  objects, which is required so the test app can reach them. No other warning is suppressed.
- Standards: [Origo BC Development Standards](https://github.com/OrigoSoftwareSolutions/bc-dev-standards).
  Project rules are in `.claude/CLAUDE.md`; agent context is in [AGENTS.md](AGENTS.md).
- Every object carries the mandatory ` ori` suffix; the brand name is carried by the namespace,
  the app name and the captions, never by an object-name prefix.

---

## Documentation

All public documentation lives in the [businesscentralal/bifrost](https://github.com/businesscentralal/bifrost)
site repository and is published at <https://docs.bifrost.origo.is>. There are no `docs/` or `Help/`
folders in this repository — an approved deviation from Origo PR gateway check 8.

| What | Where |
| --- | --- |
| Product documentation (overview, message types, AppSource listing) | <https://docs.bifrost.origo.is/en-us/attachments/> |
| In-product help (context-sensitive help pages, en-US and is-IS) | <https://docs.bifrost.origo.is/en-us/help/attachments/> |
| Building on Bifröst (extensibility guide) | <https://docs.bifrost.origo.is/en-us/extensibility/> |
| Release notes | [CHANGELOG.md](CHANGELOG.md) |
| Maintainer API audit, bounded lexical matches and publication/registration holds (#77) | [API-SURFACE.md](API-SURFACE.md) |

Message-type contracts are also served by the app itself at runtime: `Help.Storage.Get` returns
the module directory, and every message type answers its contract chapters through
`describe_message_type` / `Help.Implementation.Get`.

### Context-Sensitive Help

`app.json` declares `contextSensitiveHelpUrl` =
`https://docs.bifrost.origo.is/{0}/help/attachments/` and `supportedLocales`
`["en-US", "is-IS"]`, so every help page must exist in both locales on the site.

| Slug | Pages that use it |
| --- | --- |
| `attachments-setup` | `Attachments Setup ori`, `Storage Conn. Part ori` |
| `storage-setup` | `Storage Setup ori`, `Storage Setup Wizard ori` |
| `storage-card` | `Storage Card ori` |
| `storage-account-lookup` | `Storage Account Lookup ori` |

---

© 2026 Origo ehf.

<!-- AUTO-UPDATE-START -->
# COSMO Alpaca AL-Go AppSource App Template

[![Use this template](https://github.com/microsoft/AL-Go/assets/10775043/ca1ecc85-2fd3-4ab5-a866-bd2e7e80259d)](https://github.com/new?template_name=Alpaca-AppSource-Template&template_owner=cosmoconsult)

This template repository can be used for managing AppSource Apps for Business Central.

It is a customized version of the [AL-Go-AppSource](https://github.com/microsoft/AL-Go-AppSource) template and is designed to be used with [COSMO Alpaca](https://cosmoconsult.com/cosmo-alpaca).

> [!NOTE]
> If you created this repository using the GitHub web UI (for example by clicking **Use this template** on GitHub.com) instead of creating it from the COSMO Alpaca VS Code extension, you must initialize it using the [COSMO Alpaca VS Code extension](https://marketplace.visualstudio.com/items?itemName=cosmoconsult.cosmo-alpaca). To do this, simply right-click on the repository in VS Code and select _Initialize_.

Please go to https://aka.ms/AL-Go and [COSMO Docs](https://docs.cosmoconsult.com/en-us/cloud-service/alpaca) to learn more.
<!-- AUTO-UPDATE-END -->

### Legacy take-over retry

Each company upgrade retries the permission-probed legacy take-over before checking the orphan-link purge tag. If a required legacy grant is missing, the retry logs a skip; after the grant is corrected, a later app upgrade tries again. Existing destination tables and role assignments follow the original take-over preservation rules. The retry reads only the supported legacy Cloud Events sources.

## AppSource submission preparation

The [submission working package](app/docs/appsource/README.md) contains the Attachments-specific
release checklist, scenario plan, source market inventory and gated validator sandbox smoke script
for #81. Formal scenarios follow exact-candidate internal QA; these planning files do not certify
AppSource readiness. Published product/help documentation remains with its established owners.

The internal submission workspace is approved with conditions for #81. Its inventory keeps Foundation 28.0.2.523 as historical input only; the current candidate (main `304a1c2`, package 28.0.0.109) requires Foundation 28.0.3.530, and named owners still hold the missing evidence. Formal scenarios and the dry-run remain held for immutable #80 QA and explicit release.

### Data Exchange processing and cleanup

`DataExchange.Entry.Process` accepts processing codeunits with no table requirement or with
`Data Exch.` (table 1220). Journal-specific mappings, including payroll mappings, must run
from their Business Central page. Each mapped line definition of an entry is processed once:
a run with `mappingLineDef` records that line, a completed line is refused, and after a partial run
a call without `mappingLineDef` is refused too. When no mapped line remains, the entry is marked
processed. Delete entries through `DataExchange.Entry.Delete` before
deleting their definition. `DataExchange.Type.Set` accepts optional `entityType` values
`Invoice` and `Credit Memo`; omission preserves an existing value and defaults a new type to Invoice.


## Playbook events

Attachments reports **File Arrived** and **Data Exchange Import Finished** through the Foundation
event contract. Orchestrator is optional: without a listener, existing responses and operations
remain unchanged. Both events disallow synchronous playbook execution. Event values contain
metadata, never file contents, credentials or storage access addresses.

File Arrived uses the storage connection as its main record. For example, filter its `Code` to
`IMPORT` to listen to one connection. Values are `path`, `fileName`, `contentType` (found from the
file extension, `application/octet-stream` when the extension is unknown), and `size` in bytes when
known. Copy and move omit `size`; they never download a file to determine it. Overwriting an
unlinked file counts as another arrival.

| Writing message type | Reports per successful storage write | Listener isolation |
|---|---:|---|
| Storage.File.Create | 1 | At delivery, only if no write transaction is open |
| Storage.File.CreateFromStaging | 1 | At delivery, only if no write transaction is open |
| Storage.File.Copy | 1 | At delivery, only if no write transaction is open |
| Storage.File.Move | 1 | At delivery, only if no write transaction is open |
| Storage.Upload.Commit | 1 | At delivery, only if no write transaction is open |
| Storage.Upload.CommitToDataExchange (`keepFileInStorage: true`) | 1, before processing | At delivery, only if no write transaction is open |
| Storage.Attachment.Offload | 1 | At delivery, only if no write transaction is open |
| Storage.Attachment.CreateFromStaging | 1 | At delivery, only if no write transaction is open |
| DataExchange.Definition.Export (storage delivery) | 1 | At delivery, only if no write transaction is open |
| DataExchange.Export.Run (storage delivery) | 1 | At delivery, only if no write transaction is open |
| DataExchange.PaymentExport.Run (storage delivery) | 1 | At delivery, only if no write transaction is open |

Refusals, previews, reads, inline-only exports and failed writes report no File Arrived. When the
storage answers a write or a move with an error, there is no event, even if the provider had already
written the file. Files placed directly into storage by another application are outside this event:
use a scheduled playbook that lists the folder. Local Business Central attachments are outside it:
use Orchestrator's record event on the attachment table.

Each File Arrived line can have its own Folder, Include Subfolders and File Name Filter. An absent
settings row matches every file of the connection. A new settings row includes subfolders by
default. Empty Folder with subfolders matches the whole connection, and without subfolders only the
files in its root. Empty File Name Filter matches all names. Folder boundaries and names are
compared without case, including Icelandic letters. Folder outer slashes use the same canonical path
rules as storage operations. The File Name Filter is a Business Central filter on the file name
without its folder, for example `*.csv` or `*.csv|*.txt`. A filter that is not valid is refused, on
the page and through the interface. The setup page is opened through the event setup interface and
is not searchable. The person who sets up a File Arrived line needs **BIFROST Attach ori** as well
as Orchestrator's own permission set. Read access is inherent; changes and deletion use the caller's
table rights. The settings give no extra storage or record permissions to the playbook's triggering
user.

Write playbook results to another folder to avoid starting the same line again. Orchestrator checks
its own event lineage and limits; these do not replace separating input and output folders. A rolled
back transaction produces no listener work that can be acted on. On a path with an open transaction,
an uncontained listener error rolls back the Business Central changes, but a file already written to
external storage stays there. No commit is added for isolation. Listeners must contain their own
failures. Outside a write transaction the reporter isolates listener errors and writes content-free
telemetry.

Data Exchange Import Finished uses `Data Exch.` as its main record; for example filter `Data Exch.
Def Code` to `CSVIMPORT`. Its values are `definition`, `lines`, `result` and `error`. Imported means
processing was not requested. Processed means no mapped line remains. PartlyProcessed means a mapped line completed and other
mapped lines remain. Failed means the mapping failed and its changes rolled back, or could not
start; the imported entry remains. When the mapping fails, `error` names the definition, the entry
and the platform error code, never the error text or values from the file. When the mapping cannot
start, `error` tells why, with the definition, line, table or codeunit.

Import and processing in one call produce one final import event. Successfully processing an
existing app-created entry produces another Processed or PartlyProcessed event. A failure after
mapping starts in DataExchange.Entry.Process reports Failed after rollback and preserves the error
answer. With Omit Commit or an open write transaction, the caller owns rollback and no Failed
event survives. A refusal before mapping starts reports no event. A
refused import before an entry exists, and Business Central's own imports or incoming-document
imports, report no import event.

Samples are read-only and never contact storage. File Arrived first uses the newest attachment link
written by the current user with Created Storage File set, then the newest own retained upload
import with a still-existing storage connection. Import samples use the newest entry that the
current user imported through this app. Missing read permissions or missing local examples return no
sample.


### Linked moves and listener failures (#346)

A successful `Storage.File.Move` of a file backing an attachment in external storage commits the updated Bifröst link and native Document Attachment path before reporting File Arrived. This also saves everything else open in the caller's transaction, even when the caller requested Omit Commit. Unlinked moves make no additional commit. Connectors whose file content shares the Business Central transaction keep the caller's rollback ownership.

When an isolated File Arrived listener fails, the move returns Success with optional `data.eventError`. A failed isolated run rolls back what **all** listeners of that event wrote; the event is not reported again. ATT301 records the error code and call stack, never the error text. Other storage writers keep their existing response shapes.

`CommitBehavior::Ignore` prevents the protective commit: a subsequent listener error reaches the caller, rolls links back and produces no success answer, while the external file remains moved. `CommitBehavior::Error` raises at that commit after the external move; links roll back and the event is not reported. These restrictions cannot make the external move transactional. File Arrived remains asynchronous-only (`IsSyncAllowed = false`). A failed connector preserves the source and links; the linked-move interface permits an additional target copy after a failed copy-then-delete attempt.

The #346 audit follows all nine direct File Arrived call sites plus Move, including indirect callers within this app. An external file survives a database rollback. For every writer that permits replacing an existing **unlinked** file, the previous external contents do not return after rollback; that is the existing #301 contract. Linked destinations remain protected.

| Message type | Database work undone by a listener failure in the caller's transaction | Content reachable after rollback; conclusion |
|---|---|---|
| `Storage.File.Create` | Any uncommitted caller work | The request still contains the bytes; the external destination also remains. Existing behavior is recoverable; an overwritten unlinked file's old bytes do not return. |
| `Storage.File.CreateFromStaging` | The staging Take and caller work | The staging row returns with its bytes, and the external destination remains. Recoverable; overwritten unlinked contents do not return. |
| `Storage.File.Copy` | Caller work | The source remains, as does the external copy. Recoverable; Copy refuses an existing target. Its native-copy and read/create fallback are two direct report sites. |
| `Storage.File.Move` | Unlinked: caller work. Linked external: the successful move commits before reporting; isolated listener writes roll back. | Linked source bytes have moved, so rolling its links back was the fault fixed here. Unlinked files remain reachable at the new path; no additional commit. With no open write transaction an unlinked move now returns Success with `eventError` on listener failure; inside the caller's write transaction the error still reaches the caller. Move refuses an existing target. CommitBehavior limits are described above. |
| `Storage.Upload.Commit` | Session completion and chunk deletion | The open upload and chunks return, and the external destination remains. Recoverable; overwritten unlinked contents do not return. |
| `Storage.Upload.CommitToDataExchange` with `keepFileInStorage: true` | Imported entry/link, session completion and chunk deletion, before processing | The upload and chunks return; the external destination remains. Recoverable; overwritten unlinked contents do not return. |
| `Storage.Attachment.Offload` | Link creation, content clearing and native external path fields | Original attachment content returns in Business Central; the external destination remains. Recoverable; overwritten unlinked contents do not return. |
| `Storage.Attachment.CreateFromStaging` | Staging Take, attachment creation, link creation and native path fields | Staged content returns; the external destination remains. Recoverable; overwritten unlinked contents do not return. |
| `DataExchange.Definition.Export` with storage delivery | Caller work and any uncommitted export work | The definition remains available to export again; the delivered external file remains. Recoverable; overwritten unlinked contents do not return. |
| `DataExchange.Export.Run` with storage delivery | Uncommitted export entry/fields/link and caller work | The source records remain available to export again; the external destination remains. Recoverable; overwritten unlinked contents do not return. |
| `DataExchange.PaymentExport.Run` with storage delivery | Only work after commits made by the base payment export, including an uncommitted app link | The base export commits its own steps; its source/payment export data and the external file remain reachable. Existing partial-commit behavior, not a new linked-move fault; overwritten unlinked contents do not return. |

File deletes report no File Arrived event. This audit found no additional fault within this app.
