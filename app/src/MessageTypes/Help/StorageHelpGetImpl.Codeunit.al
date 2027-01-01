namespace Origo.Bifrost.Attachments;

using Origo.Bifrost;

/// <summary>
/// Implementation of the <c>Help.Storage.Get</c> message type. Returns a Markdown overview
/// of the storage connector, release baseline, and every message type it exposes.
/// No request body is required.
/// </summary>
codeunit 10035182 "Storage Help Get Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    Access = Internal;

    procedure IsEnabled(): Boolean
    begin
        exit(true);
    end;

    procedure GetFilterTableNo(): Integer
    begin
        exit(0);
    end;

    procedure GetDescription(): Text[250]
    var
        DescriptionLbl: Label 'Returns a Markdown overview of the storage connector and all its message types. No request body is required.', Comment = 'is-IS=Skilar Markdown-yfirliti yfir geymslutengilinn og allar skilaboðategundir hans. Enginn meginmálshluti beiðni er nauðsynlegur.';
    begin
        exit(DescriptionLbl);
    end;

    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'storage help, storage message types, how to use storage, storage API overview, storage documentation', Comment = 'is-IS=geymsluhjálp, skilaboðategundir geymslu, hvernig á að nota geymslu, yfirlit yfir geymslu API, geymsluskjöl';
    begin
        exit(KeywordsLbl);
    end;

    procedure GetSelectionDescription(): Text
    var
        SelectionDescriptionLbl: Label 'Returns the storage connector guide and message type map; use a specific storage type to perform an operation.', Comment = 'is-IS=Skilar leiðbeiningum um geymslutengilinn og yfirliti yfir skilaboðategundir; notaðu tiltekna skilaboðategund geymslu til að framkvæma aðgerð.';
    begin
        exit(SelectionDescriptionLbl);
    end;

    procedure GetEnvelope(var Envelope: JsonObject): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Envelope := ContractParts.GetEnvelope(false);
        exit(true);
    end;

    procedure GetTarget(var Target: JsonArray): Boolean
    var
        Guide: Codeunit "Storage Contract Guide ori";
    begin
        exit(Guide.GetTarget('Help.Storage.Get', Target));
    end;

    procedure GetParameters(var Parameters: JsonArray): Boolean
    begin
        exit(false);
    end;

    procedure GetResponse(var Response: JsonObject): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Response := ContractParts.GetResponse('Help.Storage.Get');
        exit(true);
    end;

    procedure GetErrors(var Errors: JsonArray): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Errors := ContractParts.GetErrors('Help.Storage.Get');
        exit(true);
    end;

    procedure GetEffect(var Effect: JsonObject): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Effect := ContractParts.GetEffect('Help.Storage.Get');
        exit(true);
    end;

    procedure GetMetering(var Metering: JsonObject): Boolean
    begin
        exit(false);
    end;

    procedure GetRelated(var Related: JsonArray): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Related := ContractParts.GetRelated('Help.Storage.Get');
        exit(true);
    end;

    procedure GetWorkflow(var Workflow: JsonObject): Boolean
    var
        Guide: Codeunit "Storage Contract Guide ori";
    begin
        exit(Guide.GetWorkflow('Help.Storage.Get', Workflow));
    end;

    procedure GetExamples(var Examples: JsonArray): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
        Guide: Codeunit "Storage Contract Guide ori";
    begin
        Examples := ContractParts.GetExamples('Help.Storage.Get');
        Guide.PrependSuccessExample('Help.Storage.Get', Examples);
        exit(Examples.Count() > 0);
    end;

    procedure GetOverview(var Overview: Text): Boolean
    var
        OverviewLbl: Label 'Getting started: call Storage.Account.List, then use invoke_message_type and describe_message_type. Storage.Upload.Begin uses the bifrost-uploads/ default root.', Locked = true;
    begin
        Overview := OverviewLbl;
        exit(true);
    end;

    procedure GetNotes(var Notes: Text): Boolean
    var
        Guide: Codeunit "Storage Contract Guide ori";
    begin
        exit(Guide.GetNotes('Help.Storage.Get', Notes));
    end;

    procedure GetMessageDirection(): Enum "Msg Direction ori"
    begin
        exit(Enum::"Msg Direction ori"::Outbound);
    end;

    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    var
        RequestMgt: Codeunit "Storage Request Mgt ori";
        DataObject: JsonObject;
    begin
        Argument.AssertIsLicensed();
        Argument.AssertVersion1();
        DataObject.Add('format', 'markdown');
        DataObject.Add('markdown', BuildGuide());
        RequestMgt.RespondSuccess(Argument, DataObject);
    end;

    // Existing contract text remains in English; setup-mode guidance follows the session language.
    local procedure BuildGuide(): Text
    var
        Guide: TextBuilder;
        SetupModeHeadingLbl: Label '## Setup mode', Comment = 'is-IS=## Uppsetningarhamur';
        SetupModeGuidanceLbl: Label 'While Foundation setup mode is active for your approved session source, `Data.Records.Set` may write these Attachments setup/configuration tables: `Data Exchange Type`, `Data Exch. Def`, `Data Exch. Line Def`, `Data Exch. Column Def`, `Data Exch. Mapping` and `Data Exch. Field Mapping`. Each allowed write is logged. Everything else stays refused in setup mode: `Storage Setup ori` (connector, account, base path), upload sessions and chunks, `Data Exch.`, `Data Exch. Field`, `Storage Attachment Link ori`, `DataExch Entry Link ori`, and the Document Attachment and Incoming Document storage fields.', Comment = 'is-IS=Meðan uppsetningarhamur Bifröst er virkur fyrir samþykktan uppruna setu má `Data.Records.Set` skrifa í þessar uppsetningar- og stillingatöflur viðhengja: `Data Exchange Type`, `Data Exch. Def`, `Data Exch. Line Def`, `Data Exch. Column Def`, `Data Exch. Mapping` og `Data Exch. Field Mapping`. Öll leyfð skrif eru skráð. Allt annað er áfram lokað í uppsetningarham: `Storage Setup ori` (tengill, reikningur, grunnslóð), upphleðslusetur og bútar, `Data Exch.`, `Data Exch. Field`, `Storage Attachment Link ori`, `DataExch Entry Link ori` og geymslureitir Document Attachment og Incoming Document.';
    begin
        Guide.AppendLine('# Bifrost Attachments - storage message types');
        Guide.AppendLine();
        Guide.AppendLine('Read and write files in external storage (Azure Blob Storage, Azure File Share or SharePoint) through the Business Central external file storage connectors, stage large files in chunks and keep document attachments in storage instead of the database.');
        Guide.AppendLine();
        Guide.AppendLine('Storage file writes refuse an existing destination by default. Send overwrite: true only to intentionally replace an unlinked file. Copy and Move always refuse an existing destination. CreateForRecord and CreateLinked link pre-existing storage files without acquiring deletion ownership: Restore and attachment deletion preserve those files.');
        Guide.AppendLine();
        Guide.AppendLine('## Getting started');
        Guide.AppendLine();
        Guide.AppendLine('1. Call `Storage.Account.List` to see the storage connections set up on the Attachments Setup page. Each row has a `storageCode`.');
        Guide.AppendLine('2. Send that `storageCode` with every other storage call. Paths are relative to the base folder of the connection and use forward slashes; `.` and `..` segments, backslashes and double slashes are refused.');
        Guide.AppendLine('3. Read the full contract of one type with `Help.Implementation.Get` (subject = the message type).');
        Guide.AppendLine('Storage operations use the registered Business Central External File Storage connector interface. Attachments does not select behavior from connector IDs or inspect connector-owned account tables, and it requires no minimum connector version or build: any connector registered with External File Storage works. The registered connector owns credentials, provider-specific path rules and backend errors. Attachments validates its own request syntax and storage field lengths before calling the connector.');
        Guide.AppendLine('Attachment protection spans setups using the same registered account and canonical logical path. Reuse that registration for shared attachment storage and keep path spelling consistent. Separate account registrations are separate scopes, even if they reach the same physical files; the interface exposes no physical identity or case-comparison contract.');
        Guide.AppendLine('Storage.File.Copy and Storage.File.Move require a destination that the connector reports as absent. An existing destination returns PreconditionFailed before a write. Linked moves require the storage implementation to guarantee source preservation on failure; the platform facade cannot provide that guarantee.');
        Guide.AppendLine();
        Guide.AppendLine('## Message types');
        Guide.AppendLine();
        Guide.AppendLine('| Area | Message type | Purpose |');
        Guide.AppendLine('|---|---|---|');
        Guide.AppendLine('| Accounts | `Storage.Account.List` | Lists the configured storage connections. |');
        Guide.AppendLine('| Files | `Storage.File.List` | Lists the files in a folder. |');
        Guide.AppendLine('| Files | `Storage.File.Get` | Returns the content of one file as base64. |');
        Guide.AppendLine('| Files | `Storage.File.Exists` | Tells whether a file exists. |');
        Guide.AppendLine('| Files | `Storage.File.Create` | Writes a file from base64 content. |');
        Guide.AppendLine('| Files | `Storage.File.Copy` | Copies a file to a new path. |');
        Guide.AppendLine('| Files | `Storage.File.CopyToStaging` | Copies a file into one Foundation staging row and returns its stagingId. |');
        Guide.AppendLine('| Files | `Storage.File.CreateFromStaging` | Writes one Foundation staging row to a storage file and consumes the row. |');
        Guide.AppendLine('| Files | `Storage.File.Move` | Moves or renames a file; a linked file keeps its attachment link. |');
        Guide.AppendLine('| Files | `Storage.File.Delete` | Deletes a file that no attachment uses. |');
        Guide.AppendLine('| Directories | `Storage.Directory.List` | Lists the subfolders of a folder. |');
        Guide.AppendLine('| Directories | `Storage.Directory.Exists` | Tells whether a folder exists. |');
        Guide.AppendLine('| Directories | `Storage.Directory.Create` | Creates a folder. |');
        Guide.AppendLine('| Directories | `Storage.Directory.Delete` | Deletes a folder that holds no linked file. |');
        Guide.AppendLine('| Attachments | `Storage.Attachment.Offload` | Moves the content of a document attachment to storage and links it. |');
        Guide.AppendLine('| Attachments | `Storage.Attachment.Restore` | Writes linked content back into the attachment. Deletes a file created by Bifrost only after its last attachment link is removed; pre-existing files and legacy links are preserved. |');
        Guide.AppendLine('| Attachments | `Storage.Attachment.CreateLinked` | Attaches a stored file to a new or existing incoming document. Optional `dataExchangeType`, `process` and `vendorNo`. |');
        Guide.AppendLine('| Attachments | `Storage.Attachment.CreateForRecord` | Creates an attachment on a record from base64 content. |');
        Guide.AppendLine('| Attachments | `Storage.Attachment.ListForRecord` | Lists the document attachments of a record with kind, size and capture metadata, newest first. |');
        Guide.AppendLine('| Attachments | `Storage.Attachment.CreateFromStaging` | Creates an offloaded attachment from one Foundation staging row and consumes the row. |');
        Guide.AppendLine('| Uploads | `Storage.Upload.Begin` | Opens a chunked upload session. |');
        Guide.AppendLine('| Uploads | `Storage.Upload.Append` | Adds the next chunk to an open session. |');
        Guide.AppendLine('| Uploads | `Storage.Upload.Status` | Returns the state of a session. |');
        Guide.AppendLine('| Uploads | `Storage.Upload.Commit` | Assembles the chunks and writes the file to storage. |');
        Guide.AppendLine('| Uploads | `Storage.Upload.CommitToRecord` | Assembles the chunks and attaches the file to a record or incoming document. IncomingDocument accepts `dataExchangeType`, `process` and `vendorNo`. |');
        Guide.AppendLine('| Uploads | `Storage.Upload.CommitToDataExchange` | Assembles the chunks into a parsed Data Exch. entry of an import definition; optional `process` and `keepFileInStorage`. See `Help.DataExchange.Get`. |');
        Guide.AppendLine('| Uploads | `Storage.Upload.CommitToStaging` | Assembles chunks into one Foundation staging row and returns stagingId for a consuming message type. No storage connection is needed. |');
        Guide.AppendLine('| Uploads | `Storage.Upload.Abort` | Discards an open session and its chunks. |');
        Guide.AppendLine();
        Guide.AppendLine('## Chunked uploads');
        Guide.AppendLine();
        Guide.AppendLine('Use an upload session when a file is larger than one request can carry: `Storage.Upload.Begin`, then `Storage.Upload.Append` once per chunk in order, then `Storage.Upload.Commit`, `Storage.Upload.CommitToRecord`, `Storage.Upload.CommitToDataExchange` or `Storage.Upload.CommitToStaging`. `Storage.Upload.Begin` returns `chunkSizeHint` and `maxChunkBytes`. Files are written under the `bifrost-uploads/` root unless the request names a folder. A session belongs to the user who opened it.');
        Guide.AppendLine();
        Guide.AppendLine('Send at most 251,658,240 bytes (240 MiB) per chunk and 2,147,483,647 bytes per file. A larger declaredSize or an append that would put the file over the total limit is refused with LimitExceeded before anything is stored. Replacing a sequence counts only its replacement content. Split larger files into separate uploads; Storage.Upload.Abort discards an open session.');
        Guide.AppendLine('These are documented size limits, not measured capacity. Data Exchange imports have no row limit; acceptance of the file size does not guarantee that an import will complete.');
        Guide.AppendLine();
        Guide.AppendLine('For a staging handoff, begin without storageCode and end with Storage.Upload.CommitToStaging. Pass its stagingId to the consuming message type as the same user in the same company. Foundation Take consumes the row; otherwise its retention policy removes it. Data.Records cannot read or write staging rows.');
        Guide.AppendLine('To feed an incoming document: `Storage.Upload.Begin` → `Storage.Upload.Append` → `Storage.Upload.CommitToRecord` with `target` IncomingDocument and optional `dataExchangeType`, `process` and `vendorNo`. Wire the type first with `DataExchange.Type.Set`. Processing errors stay on the incoming document as `processErrors`; the commit still returns Success. A file already in storage uses `Storage.Attachment.CreateLinked` with the same parameters.');
        Guide.AppendLine();
        Guide.AppendLine('## Linked files');
        Guide.AppendLine();
        Guide.AppendLine('A stored file that backs a document attachment is protected. Deleting it and writing a create, copy, move or upload commit onto its path are refused with `PreconditionFailed`; use `Storage.Attachment.Restore` to bring the content back first. When the storage connection of the attachment no longer exists, a file on another external connection that may hold its content is protected in the same way; create the connection again or use another path. A connection that attachments keep their content in cannot be deleted or given another code.');
        Guide.AppendLine();
        Guide.AppendLine('When Business Central copies an offloaded document attachment during posting, document conversion or rename, each copy keeps its own storage link, content and size. The copies share the file. Restore and attachment deletion remove only their own link; a file created by Bifrost is deleted only after the last document or incoming-document attachment link is removed. Files that already existed before linking or offload are preserved. CreateLinked and CreateForRecord still refuse an already linked file.');
        Guide.AppendLine();
        Guide.AppendLine('## Errors');
        Guide.AppendLine();
        Guide.AppendLine('A refused call answers `status = Error` with `code`, `parameter`, `received`, `expected` and `nextStep` for every problem found, so all problems can be fixed in one retry.');
        Guide.AppendLine();
        Guide.AppendLine('`Storage.Directory.Delete` refuses the connection root path with `InvalidParameter` before the connector is called; name a folder below the root to delete.');
        Guide.AppendLine();
        Guide.AppendLine(SetupModeHeadingLbl);
        Guide.AppendLine();
        Guide.AppendLine(SetupModeGuidanceLbl);
        Guide.AppendLine();
        Guide.AppendLine('## Permissions');
        Guide.AppendLine();
        Guide.AppendLine('Assign the `BIFROST Attach ori` permission set. The Data Exchange message types are described by `Help.DataExchange.Get` and need `BIFROST DataExch ori`.');
        exit(Guide.ToText());
    end;
}
