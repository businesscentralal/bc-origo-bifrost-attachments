namespace Origo.Bifrost.Attachments;

using Origo.Bifrost;

/// <summary>Builds the shared contract chapters for Bifröst Attachments message types.</summary>
codeunit 10035183 "Storage Contract Parts ori"
{
    Access = Internal;

    var
        FileListFilterLbl: Label 'Optional Business Central filter on the leaf name, case-insensitive in every | alternative (for example *.csv or *.csv|*.txt). Omitted or blank means no filter. No matches is Success with empty entries.', Locked = true;
        FileListCapLbl: Label 'Optional integer from 1 to 10000; no cap when omitted. Applied after filtering and sorting by case-insensitive leaf name, then exact relative path.', Locked = true;
        FileListTruncatedLbl: Label 'True if maxEntries cut the sorted matches or the connector page guard stopped before the listing ended. False means the matching set is complete.', Locked = true;
        ExternalLastLbl: Label 'External, not rolled back; run it as the last step after every Business Central write. A delete refusal answers status Error without raising and leaves the file present.', Locked = true;
        ImportMemoryLbl: Label 'The storage-path read loads the whole file into memory. A failed read raises or returns an error before a Data Exch. entry exists; reader failures roll back the entry. Nothing is silently truncated. 2 GiB is the product ceiling, not a measured size on this path. Single-call content and CopyToStaging retain their 251658240-byte cap.', Locked = true;
        ProcessTransactionLbl: Label 'process true with Omit Commit is refused with PreconditionFailed before any write; call Orchestrator.CopyMapping.Run or run without Omit Commit. A refused upload stays Open with its chunks for retry. Without Omit Commit, isolated processing commits the imported entry as before.', Locked = true;
        CaptureKindParamLbl: Label 'photo, signature, document or voiceNote.', Locked = true;
        DataExchangeExportIrreversibleLbl: Label 'With storageCode, the export file is written to external storage outside the Business Central transaction and cannot be rolled back with it.', Locked = true;
        DataExchangeUploadIrreversibleLbl: Label 'With keepFileInStorage, the uploaded file is written to external storage outside the Business Central transaction and cannot be rolled back with it.', Locked = true;
        StagingUploadIdLbl: Label 'The open upload session id returned by Storage.Upload.Begin. Only its creator can commit it.', Locked = true;
        StagingFileNameLbl: Label 'Optional replacement leaf file name; defaults to the session file name.', Locked = true;
        StagingContentTypeLbl: Label 'Optional MIME type; empty when not supplied.', Locked = true;
        StagingIdLbl: Label 'Foundation staging row id without braces. Pass it to a consuming message type as the same user in the same company.', Locked = true;
        StagingHandoffDescriptionLbl: Label 'How to hand the stagingId to a consuming message type.', Locked = true;
        StagingEffectLbl: Label 'Creates exactly one Foundation staging row, commits the upload session and releases its chunks within the caller transaction. No external storage write. A failure rolls back all writes.', Locked = true;
        StagingPreconditionsLbl: Label 'The upload session belongs to the caller, is open and contains all chunks with the declared size. No storage connection is needed.', Locked = true;
        EntityTypeLbl: Label 'Invoice or Credit Memo. Omission preserves the existing value; a new type defaults to Invoice.', Locked = true;
        EntityResponseLbl: Label 'The stable name Invoice or Credit Memo.', Locked = true;
        SourcePathLbl: Label 'The original file path.', Locked = true;
        TargetPathLbl: Label 'The destination file path.', Locked = true;
        CreatedPathLbl: Label 'The created file path.', Locked = true;
        RecordUploadPreconditionsLbl: Label 'Upload.Begin needs a file name; Append, Status, Abort and CommitToRecord need an existing upload session. A storage connection is only required when writing a file to storage, not for record-only uploads.', Locked = true;
        LinkedMoveRefusalLbl: Label 'The file is linked to an attachment and cannot be moved directly.', Locked = true;
        LinkedMoveNextLbl: Label 'Restore the attachment first, then move the file.', Locked = true;
        DefinitionDeleteDisabledLbl: Label 'DataExchange.Definition.Delete is disabled and refuses every call with PreconditionFailed on parameter code (the value sent) or type; nothing is deleted.', Locked = true;
        DefinitionDeleteDisabledNextLbl: Label 'Delete the Data Exchange definition in Business Central (page Data Exchange Definitions). Use DataExchange.Entry.Delete to delete entries.', Locked = true;
        MappingTableLbl: Label 'A processing codeunit requires a record other than Data Exch. (table 1220).', Locked = true;
        MappingTableNextLbl: Label 'Run table-typed journal mappings from their Business Central page, or select a mapping that accepts Data Exchange entries.', Locked = true;
        SuccessEnvelopeLbl: Label 'Every success answers status Success. The fields below belong to the data object, not to the top level.', Locked = true;
        ProcessWarningsLbl: Label 'Objects with a stable code and a localized message: NoMappingCodeunit or RecordIdsCapped.', Locked = true;
        DocumentTypeNameLbl: Label 'The language-independent document type enum name, never its numeric ordinal.', Locked = true;
        DataExchangeFailureLbl: Label 'Business Central cannot complete the Data Exchange operation.', Locked = true;
        DataExchangeFailureFixLbl: Label 'Check the supplied definition or entry and the Business Central error details.', Locked = true;
        PagingSkipLbl: Label 'Number of rows or fields skipped.', Locked = true;
        PagingTakeLbl: Label 'Effective page size.', Locked = true;
        SkipDescriptionLbl: Label 'Rows or fields to skip; a nonnegative integer.', Locked = true;
        TakeDescriptionLbl: Label 'Page size from 0 to 1000. Omitted or 0 uses 100; larger values are refused.', Locked = true;
        AttachmentStorageLbl: Label 'Required with path when attaching a stored file. Omit for inline content or a source attachment.', Locked = true;
        SourceTargetLbl: Label 'Required with sourceSystemId: IncomingDocument or DocumentAttachment. Choose exactly one source: contentBase64 (or content), storageCode with path, or sourceTarget with sourceSystemId.', Locked = true;
        SourceSystemIdLbl: Label 'The source attachment SystemId; required with sourceTarget.', Locked = true;
        UploadStorageLbl: Label 'Required for Storage.Upload.Commit to storage. Omit when the session will use Storage.Upload.CommitToRecord.', Locked = true;
        UploadTableIdLbl: Label 'The host record table id; use tableId or tableName for DocumentAttachment. Not used for IncomingDocument.', Locked = true;
        UploadTableNameLbl: Label 'Accepted table name instead of tableId for DocumentAttachment.', Locked = true;
        IncomingDescriptionLbl: Label 'Description for a new IncomingDocument; ignored for DocumentAttachment.', Locked = true;
        UploadRecordIdLbl: Label 'For DocumentAttachment, identify the host by recordSystemId or no; required for tables without no addressing.', Locked = true;
        TypeCodeLbl: Label 'The Data Exchange Type code, at most 20 characters.', Locked = true;
        ImportDefinitionLbl: Label 'The existing import definition code, at most 20 characters.', Locked = true;
        ExportDefinitionLbl: Label 'The existing export definition code, at most 20 characters.', Locked = true;
        TypeDescriptionLbl: Label 'Optional description within the Data Exchange Type Description field length.', Locked = true;
        ImportStorageLbl: Label 'The storage connection of the file. Required with path unless contentBase64 is sent. Resolve it with Storage.Account.List.', Locked = true;
        ImportPathLbl: Label 'The file path in storage. Required with storageCode unless contentBase64 is sent. The file is read and stays unchanged.', Locked = true;
        ExportFileNameLbl: Label 'Optional output file name within the Data Exch. File Name field length. Default: the definition code, a timestamp and the extension of the file type.', Locked = true;
        InlineContentLbl: Label 'The file content encoded as base64, at most 1 MB. Send instead of storageCode and path.', Locked = true;
        ProcessImportLbl: Label 'When true, the import is committed and the definition mappings run at once, as DataExchange.Entry.Process does. Default false.', Locked = true;
        KeepFileLbl: Label 'When true, the assembled file is also written to the storage path of the upload session. Default false.', Locked = true;
        DeliveryStorageLbl: Label 'The storage connection the file is written to. Send it, or inline true, or both.', Locked = true;
        DefinitionDeliveryStorageLbl: Label 'Optional storage connection for writing the definition XML. Omit all delivery parameters for the header only; use inline true for XML without storage, or combine both destinations.', Locked = true;
        DefinitionDeliveredStorageLbl: Label 'The storage connection used when the definition XML was written; omitted for header-only or inline-only requests.', Locked = true;
        DefinitionExportEffectLbl: Label 'Header-only and inline-only requests read the definition without changing it. With storageCode, writes the XML to external storage and refuses an existing file unless overwrite is true. This write happens outside the Business Central transaction and is not rolled back with it.', Locked = true;
        DeliveryPathLbl: Label 'The destination file path in storage. Default: folderPath (or the connection root) with the file name.', Locked = true;
        DeliveryFolderLbl: Label 'The destination folder in storage; the file name is appended. Do not send with path.', Locked = true;
        DeliveryInlineLbl: Label 'When true, the file is returned as contentBase64; refused when it is larger than 1 MB.', Locked = true;
        ExportTableLbl: Label 'The source table id; it must be the table of the definition mapping. Send it (or tableName), or recordIds.', Locked = true;
        ExportTableViewLbl: Label 'Optional Business Central table view on the source table, for example WHERE(No.=FILTER(10000..30000)). Validated like Data.Records.Get.', Locked = true;
        ExportRecordIdsLbl: Label 'SystemIds of the source records to export, 1 to 1000. Do not send with tableView.', Locked = true;
        ExportLineFiltersLbl: Label 'Optional filters for the other line definitions of the file: an array of {"lineDef": "...", "tableView": "..."}, one item per line definition that is not run. Only for definitions with writing codeunit 1283 Export Generic XML, 10035207 DataExch Json Writer, 10035208 DataExch Csv Writer or 10035209 DataExch Xml Writer. A header or footer line on another table must select exactly one record; with 10035209 the header of linked lines may select several.', Locked = true;
        ExportLineDefLbl: Label 'Optional line definition whose mapping is used. Default: the first mapping of the definition.', Locked = true;
        EntryNoLbl: Label 'The Data Exchange entry number.', Locked = true;
        MappingLineDefLbl: Label 'Optional line definition whose mappings run alone, once per entry. Omitted or blank: every mapping of the definition, refused after a line has completed.', Locked = true;
        RequiredColumnLbl: Label 'A column of the definition XML lacks a value that Business Central requires: Data Formatting Culture (Date, Decimal, DateTime and Boolean columns of Variable Text and Fixed Text definitions, except Payment Export), Data Format (Date columns, or non-Text columns other than Date in Payment Export, of those definitions) or Length (every column of a Fixed Text definition). parameter is the source that was sent, received is definition code/line definition code/column number, one error per column. Nothing was installed and an uploadId is not consumed.', Locked = true;
        RequiredColumnNextLbl: Label 'Set the named attribute (DataFormattingCulture, DataFormat or Length) on that DataExchColumnDef element and send the file again.', Locked = true;
        DefinitionUploadLbl: Label 'The uploadId of a complete chunked upload that holds the XML. The upload is consumed.', Locked = true;
        StorageOverwriteLbl: Label 'Default false. An existing destination is refused with PreconditionFailed on path. Set overwrite true to replace it explicitly. Files backing attachments remain protected.', Locked = true;
        StorageOverwriteNextLbl: Label 'Choose a new path or send overwrite true. Restore or remove any linked attachment before replacing its file.', Locked = true;
        RestoreOwnedFileLbl: Label 'Writes the content back into the Business Central attachment and removes its link. Deletes the external file only when Bifrost created it and no attachment links remain. Pre-existing files, explicitly overwritten files and legacy links with unknown ownership are preserved.', Locked = true;
        LinkedSourceEffectLbl: Label 'Storage input links the existing file and takes responsibility for serving attachment content from it, without copying or taking deletion ownership. Restore copies the content into Business Central and preserves the source file; deleting the attachment also preserves that file.', Locked = true;
        OverwriteLbl: Label 'When true, an existing definition with the same code is deleted and installed again. Default false.', Locked = true;
        NewCodeLbl: Label 'Optional code to install a file with one definition under, for example to copy a definition.', Locked = true;
        JournalTemplateLbl: Label 'The payment journal template name, exactly as stored.', Locked = true;
        JournalBatchLbl: Label 'The payment journal batch name, exactly as stored.', Locked = true;
        PaymentReExportLbl: Label 'Optional, default false. Send true to export a batch whose lines are already exported to a payment file; a new file is created. Without it such a batch is refused with PreconditionFailed naming the line numbers.', Locked = true;
        PaymentFileNameLbl: Label 'Optional file name. Default: the name the payment export chooses, for example the credit transfer identifier.', Locked = true;
        ImportResultLbl: Label 'Parsed result: lines and fields read by the definition reader.', Locked = true;
        ProcessResultLbl: Label 'When process is true: processed, targets, warnings and errors of the mapping run. Each warning is an object with code and message.', Locked = true;
        TargetsLbl: Label 'One object per target table: tableId, tableName, recordsInserted, recordsModified and up to 100 recordIds (SystemIds).', Locked = true;
        DeliveredLengthLbl: Label 'The file size in bytes.', Locked = true;
        DeliveredContentLbl: Label 'The file content as base64, when inline is true.', Locked = true;
        DeliveredPathLbl: Label 'The storage path the file was written to, when storageCode was sent.', Locked = true;
        DefinitionCodeLbl: Label 'The complete Data Exchange definition code, at most 20 characters.', Locked = true;
        UploadResponseStorageLbl: Label 'The session storage connection code; empty for a record-only upload.', Locked = true;
        ChunkSizeLbl: Label 'The recommended raw chunk size in bytes.', Locked = true;
        UploadFileNameLbl: Label 'The session file name.', Locked = true;
        UploadPathLbl: Label 'The session storage path.', Locked = true;
        DeclaredSizeLbl: Label 'The declared file size in bytes.', Locked = true;
        DefinitionNameLbl: Label 'The definition name.', Locked = true;
        DefinitionTypeLbl: Label 'The definition type name.', Locked = true;
        CreatedEntryLbl: Label 'The created Data Exchange entry number.', Locked = true;
        MatchingCountLbl: Label 'Number of matching rows.', Locked = true;
        MatchingTypesLbl: Label 'The Data Exchange Types and their linked definitions.', Locked = true;
        MissingInputLbl: Label 'A required request parameter is missing.', Locked = true;
        SupplyInputLbl: Label 'Provide the named parameter and retry.', Locked = true;
        InvalidFormatLbl: Label 'A parameter has the wrong JSON type or format.', Locked = true;
        CorrectInputLbl: Label 'Correct every reported parameter using expected and nextStep, then retry.', Locked = true;
        InvalidInputLbl: Label 'A parameter is outside the allowed values or length.', Locked = true;
        MultipleInputLbl: Label 'Several parameters are invalid; errors lists every problem.', Locked = true;
        MissingRecordLbl: Label 'The supplied definition code does not exist.', Locked = true;
        ChooseRecordLbl: Label 'Choose an existing compatible definition using DataExchange.Definition.List.', Locked = true;
        UnusableDefinitionLbl: Label 'The definition is referenced or incompatible with this operation.', Locked = true;
        InlineLimitLbl: Label 'The requested inline file content exceeds 1 MiB.', Locked = true;
        OmitInlineLbl: Label 'Omit includeFileContent or send false and retrieve the file through storage.', Locked = true;
        DataExchangeChangesLbl: Label 'Writes Data Exchange definitions, types, entries and parsed fields, and the business records of processed mappings, within the transaction of the call. A file written to storage is the last step; a later failure rolls the call back. With process true the import is committed before the mappings run.', Locked = true;
        DataExchangePreconditionsLbl: Label 'The caller holds BIFROST DataExch ori and the Business Central permissions of the tables the operation writes; supplied definitions and entries must exist and support the operation. A storageCode must name an enabled storage connection.', Locked = true;
        PaymentChangesLbl: Label 'Runs the base-app payment export, which commits its own steps, also under Omit Commit: the journal lines are marked Exported to Payment File and a credit transfer register keeps the file. The file is then written to storage; that write is not rolled back.', Locked = true;
        DefinitionCommitLbl: Label 'A codeunit on the definition that commits by itself cannot be rolled back.', Locked = true;
        RunCodeunitCommitLbl: Label 'A codeunit on the definition that commits, such as the Business Central currency exchange rate mapping, commits here, also under Omit Commit; what it committed cannot be rolled back.', Locked = true;
        LinkedCommitLbl: Label 'Commits, also under Omit Commit: with process true before the processing, and when an XML file becomes the default attachment of an incoming document.', Locked = true;
        RecordCommitEffectLbl: Label 'Writes Business Central records only (upload session, chunks or document attachments); the external storage is not changed. Commits, also under Omit Commit, with process true before the processing, and when an XML file becomes the default attachment of an incoming document; otherwise it writes inside the caller''s transaction.', Locked = true;
        DataExchangeTypeParamLbl: Label 'Optional Data Exchange Type code for IncomingDocument. The type must already exist.', Locked = true;
        ProcessParamLbl: Label 'When true, run CreateDocumentWithDataExchange after the incoming document is created. Default false. The upload still succeeds when processing reports errors.', Locked = true;
        VendorNoParamLbl: Label 'Optional existing vendor number for IncomingDocument, including when incomingDocumentEntryNo is supplied. Requires read permission on Vendor. Omitted or empty leaves the vendor unchanged; ignored for DocumentAttachment.', Locked = true;
        DataExchangeTypeResponseLbl: Label 'The Data Exchange Type the incoming document has after processing. Same value as appliedDataExchangeType.', Locked = true;
        ProcessedResponseLbl: Label 'True when CreateDocumentWithDataExchange created a document. This is not the Processed field of the incoming document, which Business Central sets only when the document is posted.', Locked = true;
        CreatedDocumentResponseLbl: Label 'The created document type, number and systemId when processing succeeded.', Locked = true;
        IncomingStatusResponseLbl: Label 'Stable incoming document status name after processing, for example Failed or Created.', Locked = true;
        ProcessErrorsResponseLbl: Label 'Processing errors as objects containing code, message and nextStep; an empty array means no processing errors were reported.', Locked = true;


    /// <summary>Returns recorded request and answer pairs for a public message type.</summary>
    /// <param name="MessageType">The public message type name.</param>
    /// <returns>The recorded examples; empty for an unknown type.</returns>
    procedure GetExamples(MessageType: Text) Examples: JsonArray
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        // Recorded from the owned COSMO W1 runtime. Exact source/version and
        // per-example bc28-w1 verification status are retained with the PR evidence.
        case MessageType of
            'Storage.Upload.CommitToStaging':
                Examples.Add(ContractMgt.Example('Missing uploadId is refused before any write',
                    '{"type":"Storage.Upload.CommitToStaging","data":{},"lcid":1033}',
                    '{"status":"Error","code":"MissingParameter","parameter":"uploadId","error":"Required parameter \"uploadId\" is missing.","nextStep":"Provide \"uploadId\" and send the request again."}'));
            'Help.Storage.Get':
                Examples.Add(ContractMgt.Example('Inspect the response with no configured prerequisites',
                        '{"type":"Help.Storage.Get","data":{},"lcid":1033}',
                        '{"status":"Success","data":{"format":"markdown","markdown":"# Bifrost Attachments - storage message types\r\n\r\nRead and write files in external storage (Azure Blob Storage, Azure File Share or SharePoint) through the Business Central external file storage connectors or the credential-free company-local Mock connector, stage large files in chunks and keep document attachments in storage instead of the database.\r\n\r\nStorage file writes refuse an existing destination by default. Send overwrite: true only to intentionally replace an unlinked file. Copy and Move always refuse an existing destination. CreateForRecord and CreateLinked link pre-existing storage files without acquiring deletion ownership: Restore and attachment deletion preserve those files.\r\n\r\n## Getting started\r\n\r\n1. Call `Storage.Account.List` to see the storage connections set up on the Attachments Setup page. Each row has a `storageCode`.\r\n2. Send that `storageCode` with every other storage call. Paths are relative to the base folder of the connection and use forward slashes; `.` and `..` segments, backslashes and double slashes are refused.\r\n3. Read the full contract of one type with `Help.Implementation.Get` (subject = the message type).\r\nStorage operations use the registered Business Central Exte'
                    + 'rnal File Storage connector interface. Attachments does not select behavior from connector IDs or inspect connector-owned account tables, and it requires no minimum connector version or build: any connector registered with External File Storage works. The registered connector owns credentials, provider-specific path rules and backend errors. Attachments validates its own request syntax and storage field lengths before calling the connector.\r\nAttachment protection spans setups using the same registered account and canonical logical path. Reuse that registration for shared attachment storage and keep path spelling consistent. Separate account registrations are separate scopes, even if they reach the same physical files; the interface exposes no physical identity or case-comparison contract.\r\nStorage.File.Copy and Storage.File.Move require a destination that the connector reports as abs'
                    + 'ent. An existing destination returns PreconditionFailed before a write. Linked moves require the storage implementation to guarantee source preservation on failure; the platform facade cannot provide that guarantee.\r\n\r\n## Message types\r\n\r\n| Area | Message type | Purpose |\r\n|---|---|---|\r\n| Accounts | `Storage.Account.List` | Lists the configured storage connections. |\r\n| Files | `Storage.File.List` | Lists the files in a folder. |\r\n| Files | `Storage.File.Get` | Returns the content of one file as base64. |\r\n| Files | `Storage.File.Exists` | Tells whether a file exists. |\r\n| Files | `Storage.File.Create` | Writes a file from base64 content. |\r\n| Files | `Storage.File.Copy` | Copies a file to a new path. |\r\n| Files | `Storage.File.Move` | Moves or renames a file; a linked file keeps its attachment link. |\r\n| Files | `Storage.File.Delete` | Deletes a file that no a'
                    + 'ttachment uses. |\r\n| Directories | `Storage.Directory.List` | Lists the subfolders of a folder. |\r\n| Directories | `Storage.Directory.Exists` | Tells whether a folder exists. |\r\n| Directories | `Storage.Directory.Create` | Creates a folder. |\r\n| Directories | `Storage.Directory.Delete` | Deletes a folder that holds no linked file. |\r\n| Attachments | `Storage.Attachment.Offload` | Moves the content of a document attachment to storage and links it. |\r\n| Attachments | `Storage.Attachment.Restore` | Writes linked content back into the attachment. Deletes a file created by Bifrost only after its last attachment link is removed; pre-existing files and legacy links are preserved. |\r\n| Attachments | `Storage.Attachment.CreateLinked` | Attaches a stored file to a new or existing incoming document. Optional `dataExchangeType`, `process` and `vendorNo`. |\r\n| Attachments | `Storage.Attachment.CreateForRecord` | Creates an attachment on a record from base64 content. |\r\n| Uploads | `Sto'
                    + 'rage.Upload.Begin` | Opens a chunked upload session. |\r\n| Uploads | `Storage.Upload.Append` | Adds the next chunk to an open session. |\r\n| Uploads | `Storage.Upload.Status` | Returns the state of a session. |\r\n| Uploads | `Storage.Upload.Commit` | Assembles the chunks and writes the file to storage. |\r\n| Uploads | `Storage.Upload.CommitToRecord` | Assembles the chunks and attaches the file to a record or incoming document. IncomingDocument accepts `dataExchangeType`, `process` and `vendorNo`. |\r\n| Uploads | `Storage.Upload.CommitToDataExchange` | Assembles the chunks into a parsed Data Exch. entry of an import definition; optional `process` and `keepFileInStorage`. See `Help.DataExchange.Get`. |\r\n| Uploads | `Storage.Upload.Abort` | Discards an open session and its chunks. |\r\n\r\n## Chunked uploads\r\n\r\nUse an upload session when a file is larger than one request can carr'
                    + 'y: `Storage.Upload.Begin`, then `Storage.Upload.Append` once per chunk in order, then `Storage.Upload.Commit`, `Storage.Upload.CommitToRecord` or `Storage.Upload.CommitToDataExchange`. `Storage.Upload.Begin` returns `chunkSizeHint` and `maxChunkBytes`. Files are written under the `bifrost-uploads/` root unless the request names a folder. A session belongs to the user who opened it.\r\n\r\nTo feed an incoming document: `Storage.Upload.Begin` → `Storage.Upload.Append` → `Storage.Upload.CommitToRecord` with `target` IncomingDocument and optional `dataExchangeType`, `process` and `vendorNo`. Wire the type first with `DataExchange.Type.Set`. Processing errors stay on the incoming document as `processErrors`; the commit still returns Success. A file already in storage uses `Storage.Attachment.CreateLinked` with the same parameters.\r\n\r\n## Linked files\r\n\r\nA stored file that backs a docum'
                    + 'ent attachment is protected. Deleting it and writing a create, copy, move or upload commit onto its path are refused with `PreconditionFailed`; use `Storage.Attachment.Restore` to bring the content back first. When the storage connection of the attachment no longer exists, a file on another external connection that may hold its content is protected in the same way; create the connection again or use another path. A connection that attachments keep their content in cannot be deleted or given another code.\r\n\r\n## Errors\r\n\r\nA refused call answers `status = Error` with `code`, `parameter`, `received`, `expected` and `nextStep` for every problem found, so all problems can be fixed in one retry.\r\n\r\n`Storage.Directory.Delete` refuses the connection root path with `InvalidParameter` before the connector is called; name a folder below the root to delete.\r\n\r\n## Permissions\r\n\r\nAssign the `BIFROST Attach ori` permission set. The Data Exchange message types are described by `Help.DataExchange.Get` and need `BIFROST DataExch ori`.\r\n"}}'));
            'Storage.Account.List':
                Examples.Add(ContractMgt.Example('Inspect the response with no configured prerequisites',
                        '{"type":"Storage.Account.List","data":{},"lcid":1033}',
                        '{"status":"Success","data":{"accounts":[]}}'));
            'Storage.File.List':
                begin
                    Examples.Add(ContractMgt.Example('List the connection base path without a cap',
                        '{"type":"Storage.File.List","data":{"storageCode":"FILES"},"lcid":1033}',
                        '{"status":"Success","data":{"path":"","entries":[{"name":"a.csv","type":"File","parentDirectory":"","path":"a.csv"}],"truncated":false}}'));
                    Examples.Add(ContractMgt.Example('List one relative directory',
                        '{"type":"Storage.File.List","data":{"storageCode":"FILES","path":"inbox"},"lcid":1033}',
                        '{"status":"Success","data":{"path":"inbox","entries":[{"name":"a.csv","type":"File","parentDirectory":"inbox","path":"inbox/a.csv"}],"truncated":false}}'));
                    Examples.Add(ContractMgt.Example('Filter the base path case-insensitively',
                        '{"type":"Storage.File.List","data":{"storageCode":"FILES","nameFilter":"*.CSV"},"lcid":1033}',
                        '{"status":"Success","data":{"path":"","entries":[{"name":"a.csv","type":"File","parentDirectory":"","path":"a.csv"}],"truncated":false}}'));
                    Examples.Add(ContractMgt.Example('Filter a directory and cap the sorted results',
                        '{"type":"Storage.File.List","data":{"storageCode":"FILES","path":"inbox","nameFilter":"*.csv|*.txt","maxEntries":1},"lcid":1033}',
                        '{"status":"Success","data":{"path":"inbox","entries":[{"name":"a.csv","type":"File","parentDirectory":"inbox","path":"inbox/a.csv"}],"truncated":true}}'));
                end;
            'Storage.File.Get':
                Examples.Add(ContractMgt.Example('Inspect the response with no configured prerequisites',
                        '{"type":"Storage.File.Get","data":{"storageCode":"X160-NOT-CONFIGURED","path":"X160-help/example.txt"},"lcid":1033}',
                        '{"status":"Error","code":"RecordNotFound","error":"No storage connection is configured for storageCode \"X160-NOT-CONFIGURED\".","parameter":"storageCode","received":"X160-NOT-CONFIGURED","nextStep":"Call Storage.Account.List to see the configured storage codes.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.File.Get\". Always read the help before calling a message type."}'));
            'Storage.File.Create':
                begin
                    Examples.Add(ContractMgt.Example('A request refused before any change',
                        '{"type":"Storage.File.Create","data":{"storageCode":"X160-NOT-CONFIGURED","path":"X160-help/example.txt","contentBase64":"SGVsbG8="},"lcid":1033}',
                        '{"status":"Error","code":"RecordNotFound","error":"No storage connection is configured for storageCode \"X160-NOT-CONFIGURED\".","parameter":"storageCode","received":"X160-NOT-CONFIGURED","nextStep":"Call Storage.Account.List to see the configured storage codes.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.File.Create\". Always read the help before calling a message type."}'));
                    Examples.Add(ContractMgt.Example('Refusal: required request data is missing',
                        '{"type":"Storage.File.Create","data":{},"lcid":1033}',
                        '{"status":"Error","code":"MultipleErrors","error":"3 problems in the request. Nothing was changed.","errors":[{"code":"MissingParameter","error":"Required parameter \"storageCode\" is missing.","parameter":"storageCode","received":"(missing)","expected":"a value for \"storageCode\"","nextStep":"Provide \"storageCode\" and send the request again."},{"code":"MissingParameter","error":"Required parameter \"path\" is missing.","parameter":"path","received":"(missing)","expected":"a value for \"path\"","nextStep":"Provide \"path\" and send the request again."},{"code":"MissingParameter","error":"Required parameter \"contentBase64\" is missing.","parameter":"contentBase64","received":"(missing)","expected":"a value for \"contentBase64\"","nextStep":"Provide \"contentBase64\" and send the request again."}],"hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject'
                    + ' \"Storage.File.Create\". Always read the help before calling a message type."}'));
                end;
            'Storage.File.Delete':
                begin
                    Examples.Add(ContractMgt.Example('A request refused before any change',
                        '{"type":"Storage.File.Delete","data":{"storageCode":"X160-NOT-CONFIGURED","path":"X160-help/example.txt"},"lcid":1033}',
                        '{"status":"Error","code":"RecordNotFound","error":"No storage connection is configured for storageCode \"X160-NOT-CONFIGURED\".","parameter":"storageCode","received":"X160-NOT-CONFIGURED","nextStep":"Call Storage.Account.List to see the configured storage codes.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.File.Delete\". Always read the help before calling a message type."}'));
                    Examples.Add(ContractMgt.Example('Refusal: required request data is missing',
                        '{"type":"Storage.File.Delete","data":{},"lcid":1033}',
                        '{"status":"Error","code":"MultipleErrors","error":"2 problems in the request. Nothing was changed.","errors":[{"code":"MissingParameter","error":"Required parameter \"storageCode\" is missing.","parameter":"storageCode","received":"(missing)","expected":"a value for \"storageCode\"","nextStep":"Provide \"storageCode\" and send the request again."},{"code":"MissingParameter","error":"Required parameter \"path\" is missing.","parameter":"path","received":"(missing)","expected":"a value for \"path\"","nextStep":"Provide \"path\" and send the request again."}],"hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.File.Delete\". Always read the help before calling a message type."}'));
                end;
            'Storage.Attachment.CreateFromStaging':
                Examples.Add(ContractMgt.Example('A request refused before any change',
                        '{"type":"Storage.Attachment.CreateFromStaging","data":{"storageCode":"X160-NOT-CONFIGURED","stagingId":"6f1c0d5e-2a3b-4c4d-8e9f-0a1b2c3d4e5f","target":"IncomingDocument"},"lcid":1033}',
                        '{"status":"Error","code":"RecordNotFound","error":"No storage connection is configured for storageCode \"X160-NOT-CONFIGURED\".","parameter":"storageCode","received":"X160-NOT-CONFIGURED","nextStep":"Call Storage.Account.List to see the configured storage codes.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.Attachment.CreateFromStaging\". Always read the help before calling a message type."}'));
            'Storage.File.CreateFromStaging':
                Examples.Add(ContractMgt.Example('A request refused before any change',
                        '{"type":"Storage.File.CreateFromStaging","data":{"storageCode":"X160-NOT-CONFIGURED","path":"X160-help/example.txt","stagingId":"6f1c0d5e-2a3b-4c4d-8e9f-0a1b2c3d4e5f"},"lcid":1033}',
                        '{"status":"Error","code":"RecordNotFound","error":"No storage connection is configured for storageCode \"X160-NOT-CONFIGURED\".","parameter":"storageCode","received":"X160-NOT-CONFIGURED","nextStep":"Call Storage.Account.List to see the configured storage codes.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.File.CreateFromStaging\". Always read the help before calling a message type."}'));
            'Storage.File.CopyToStaging':
                begin
                    Examples.Add(ContractMgt.Example('A request refused before any change',
                        '{"type":"Storage.File.CopyToStaging","data":{"storageCode":"X160-NOT-CONFIGURED","path":"X160-help/example.txt"},"lcid":1033}',
                        '{"status":"Error","code":"RecordNotFound","error":"No storage connection is configured for storageCode \"X160-NOT-CONFIGURED\".","parameter":"storageCode","received":"X160-NOT-CONFIGURED","nextStep":"Call Storage.Account.List to see the configured storage codes.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.File.CopyToStaging\". Always read the help before calling a message type."}'));
                    Examples.Add(ContractMgt.Example('Refusal: required request data is missing',
                        '{"type":"Storage.File.CopyToStaging","data":{},"lcid":1033}',
                        '{"status":"Error","code":"MultipleErrors","error":"2 problems in the request. Nothing was changed.","errors":[{"code":"MissingParameter","error":"Required parameter \"storageCode\" is missing.","parameter":"storageCode","received":"(missing)","expected":"a value for \"storageCode\"","nextStep":"Provide \"storageCode\" and send the request again."},{"code":"MissingParameter","error":"Required parameter \"path\" is missing.","parameter":"path","received":"(missing)","expected":"a value for \"path\"","nextStep":"Provide \"path\" and send the request again."}],"hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.File.CopyToStaging\". Always read the help before calling a message type."}'));
                end;
            'Storage.File.Copy':
                begin
                    Examples.Add(ContractMgt.Example('A request refused before any change',
                        '{"type":"Storage.File.Copy","data":{"storageCode":"X160-NOT-CONFIGURED","sourcePath":"X160-help/example.txt","targetPath":"X160-help/copy.txt"},"lcid":1033}',
                        '{"status":"Error","code":"RecordNotFound","error":"No storage connection is configured for storageCode \"X160-NOT-CONFIGURED\".","parameter":"storageCode","received":"X160-NOT-CONFIGURED","nextStep":"Call Storage.Account.List to see the configured storage codes.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.File.Copy\". Always read the help before calling a message type."}'));
                    Examples.Add(ContractMgt.Example('Refusal: required request data is missing',
                        '{"type":"Storage.File.Copy","data":{},"lcid":1033}',
                        '{"status":"Error","code":"MultipleErrors","error":"3 problems in the request. Nothing was changed.","errors":[{"code":"MissingParameter","error":"Required parameter \"storageCode\" is missing.","parameter":"storageCode","received":"(missing)","expected":"a value for \"storageCode\"","nextStep":"Provide \"storageCode\" and send the request again."},{"code":"MissingParameter","error":"Required parameter \"sourcePath\" is missing.","parameter":"sourcePath","received":"(missing)","expected":"a value for \"sourcePath\"","nextStep":"Provide \"sourcePath\" and send the request again."},{"code":"MissingParameter","error":"Required parameter \"targetPath\" is missing.","parameter":"targetPath","received":"(missing)","expected":"a value for \"targetPath\"","nextStep":"Provide \"targetPath\" and send the request again."}],"hint":"For usage details, call the \"Help.Implementation.Get\" message type '
                    + 'with subject \"Storage.File.Copy\". Always read the help before calling a message type."}'));
                end;
            'Storage.File.Move':
                begin
                    Examples.Add(ContractMgt.Example('A request refused before any change',
                        '{"type":"Storage.File.Move","data":{"storageCode":"X160-NOT-CONFIGURED","sourcePath":"X160-help/example.txt","targetPath":"X160-help/moved.txt"},"lcid":1033}',
                        '{"status":"Error","code":"RecordNotFound","error":"No storage connection is configured for storageCode \"X160-NOT-CONFIGURED\".","parameter":"storageCode","received":"X160-NOT-CONFIGURED","nextStep":"Call Storage.Account.List to see the configured storage codes.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.File.Move\". Always read the help before calling a message type."}'));
                    Examples.Add(ContractMgt.Example('Refusal: required request data is missing',
                        '{"type":"Storage.File.Move","data":{},"lcid":1033}',
                        '{"status":"Error","code":"MultipleErrors","error":"3 problems in the request. Nothing was changed.","errors":[{"code":"MissingParameter","error":"Required parameter \"storageCode\" is missing.","parameter":"storageCode","received":"(missing)","expected":"a value for \"storageCode\"","nextStep":"Provide \"storageCode\" and send the request again."},{"code":"MissingParameter","error":"Required parameter \"sourcePath\" is missing.","parameter":"sourcePath","received":"(missing)","expected":"a value for \"sourcePath\"","nextStep":"Provide \"sourcePath\" and send the request again."},{"code":"MissingParameter","error":"Required parameter \"targetPath\" is missing.","parameter":"targetPath","received":"(missing)","expected":"a value for \"targetPath\"","nextStep":"Provide \"targetPath\" and send the request again."}],"hint":"For usage details, call the \"Help.Implementation.Get\" message type '
                    + 'with subject \"Storage.File.Move\". Always read the help before calling a message type."}'));
                end;
            'Storage.File.Exists':
                Examples.Add(ContractMgt.Example('Inspect the response with no configured prerequisites',
                        '{"type":"Storage.File.Exists","data":{"storageCode":"X160-NOT-CONFIGURED","path":"X160-help/example.txt"},"lcid":1033}',
                        '{"status":"Error","code":"RecordNotFound","error":"No storage connection is configured for storageCode \"X160-NOT-CONFIGURED\".","parameter":"storageCode","received":"X160-NOT-CONFIGURED","nextStep":"Call Storage.Account.List to see the configured storage codes.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.File.Exists\". Always read the help before calling a message type."}'));
            'Storage.Directory.List':
                Examples.Add(ContractMgt.Example('Inspect the response with no configured prerequisites',
                        '{"type":"Storage.Directory.List","data":{"storageCode":"X160-NOT-CONFIGURED","path":"X160-help"},"lcid":1033}',
                        '{"status":"Error","code":"RecordNotFound","error":"No storage connection is configured for storageCode \"X160-NOT-CONFIGURED\".","parameter":"storageCode","received":"X160-NOT-CONFIGURED","nextStep":"Call Storage.Account.List to see the configured storage codes.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.Directory.List\". Always read the help before calling a message type."}'));
            'Storage.Directory.Create':
                begin
                    Examples.Add(ContractMgt.Example('A request refused before any change',
                        '{"type":"Storage.Directory.Create","data":{"storageCode":"X160-NOT-CONFIGURED","path":"X160-help"},"lcid":1033}',
                        '{"status":"Error","code":"RecordNotFound","error":"No storage connection is configured for storageCode \"X160-NOT-CONFIGURED\".","parameter":"storageCode","received":"X160-NOT-CONFIGURED","nextStep":"Call Storage.Account.List to see the configured storage codes.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.Directory.Create\". Always read the help before calling a message type."}'));
                    Examples.Add(ContractMgt.Example('Refusal: required request data is missing',
                        '{"type":"Storage.Directory.Create","data":{},"lcid":1033}',
                        '{"status":"Error","code":"MultipleErrors","error":"2 problems in the request. Nothing was changed.","errors":[{"code":"MissingParameter","error":"Required parameter \"storageCode\" is missing.","parameter":"storageCode","received":"(missing)","expected":"a value for \"storageCode\"","nextStep":"Provide \"storageCode\" and send the request again."},{"code":"MissingParameter","error":"Required parameter \"path\" is missing.","parameter":"path","received":"(missing)","expected":"a value for \"path\"","nextStep":"Provide \"path\" and send the request again."}],"hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.Directory.Create\". Always read the help before calling a message type."}'));
                end;
            'Storage.Directory.Delete':
                begin
                    Examples.Add(ContractMgt.Example('A request refused before any change',
                        '{"type":"Storage.Directory.Delete","data":{"storageCode":"X160-NOT-CONFIGURED","path":"X160-help"},"lcid":1033}',
                        '{"status":"Error","code":"RecordNotFound","error":"No storage connection is configured for storageCode \"X160-NOT-CONFIGURED\".","parameter":"storageCode","received":"X160-NOT-CONFIGURED","nextStep":"Call Storage.Account.List to see the configured storage codes.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.Directory.Delete\". Always read the help before calling a message type."}'));
                    Examples.Add(ContractMgt.Example('Refusal: required request data is missing',
                        '{"type":"Storage.Directory.Delete","data":{},"lcid":1033}',
                        '{"status":"Error","code":"MultipleErrors","error":"2 problems in the request. Nothing was changed.","errors":[{"code":"MissingParameter","error":"Required parameter \"storageCode\" is missing.","parameter":"storageCode","received":"(missing)","expected":"a value for \"storageCode\"","nextStep":"Provide \"storageCode\" and send the request again."},{"code":"MissingParameter","error":"Required parameter \"path\" is missing.","parameter":"path","received":"(missing)","expected":"a value for \"path\"","nextStep":"Provide \"path\" and send the request again."}],"hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.Directory.Delete\". Always read the help before calling a message type."}'));
                end;
            'Storage.Directory.Exists':
                Examples.Add(ContractMgt.Example('Inspect the response with no configured prerequisites',
                        '{"type":"Storage.Directory.Exists","data":{"storageCode":"X160-NOT-CONFIGURED","path":"X160-help"},"lcid":1033}',
                        '{"status":"Error","code":"RecordNotFound","error":"No storage connection is configured for storageCode \"X160-NOT-CONFIGURED\".","parameter":"storageCode","received":"X160-NOT-CONFIGURED","nextStep":"Call Storage.Account.List to see the configured storage codes.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.Directory.Exists\". Always read the help before calling a message type."}'));
            'Storage.Attachment.Offload':
                begin
                    Examples.Add(ContractMgt.Example('A request refused before any change',
                        '{"type":"Storage.Attachment.Offload","data":{"storageCode":"X160-NOT-CONFIGURED","target":"DocumentAttachment","systemId":"not-a-guid","folderPath":"X160-help"},"lcid":1033}',
                        '{"status":"Error","code":"MultipleErrors","error":"2 problems in the request. Nothing was changed.","errors":[{"code":"InvalidParameterFormat","error":"Parameter \"systemId\" has value \"not-a-guid\", which is not a valid GUID. Expected a GUID, e.g. 3f2504e0-4f89-11d3-9a0c-0305e82c3301.","parameter":"systemId","received":"not-a-guid","expected":"a GUID, e.g. 3f2504e0-4f89-11d3-9a0c-0305e82c3301","nextStep":"Send the value as a GUID, as returned by the call that created it."},{"code":"RecordNotFound","error":"No storage connection is configured for storageCode \"X160-NOT-CONFIGURED\".","parameter":"storageCode","received":"X160-NOT-CONFIGURED","nextStep":"Call Storage.Account.List to see the configured storage codes."}],"hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.Attachment.Offload\". Always read the help before calling a message typ'
                    + 'e."}'));
                    Examples.Add(ContractMgt.Example('Refusal: required request data is missing',
                        '{"type":"Storage.Attachment.Offload","data":{},"lcid":1033}',
                        '{"status":"Error","code":"MultipleErrors","error":"3 problems in the request. Nothing was changed.","errors":[{"code":"MissingParameter","error":"Required parameter \"target\" is missing.","parameter":"target","received":"(missing)","expected":"a value for \"target\"","nextStep":"Provide \"target\" and send the request again."},{"code":"MissingParameter","error":"Required parameter \"systemId\" is missing.","parameter":"systemId","received":"(missing)","expected":"a value for \"systemId\"","nextStep":"Provide \"systemId\" and send the request again."},{"code":"MissingParameter","error":"Required parameter \"storageCode\" is missing.","parameter":"storageCode","received":"(missing)","expected":"a value for \"storageCode\"","nextStep":"Provide \"storageCode\" and send the request again."}],"hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.A'
                    + 'ttachment.Offload\". Always read the help before calling a message type."}'));
                end;
            'Storage.Attachment.Restore':
                begin
                    Examples.Add(ContractMgt.Example('A request refused before any change',
                        '{"type":"Storage.Attachment.Restore","data":{"target":"DocumentAttachment","systemId":"not-a-guid"},"lcid":1033}',
                        '{"status":"Error","code":"InvalidParameterFormat","error":"Parameter \"systemId\" has value \"not-a-guid\", which is not a valid GUID. Expected a GUID, e.g. 3f2504e0-4f89-11d3-9a0c-0305e82c3301.","parameter":"systemId","received":"not-a-guid","expected":"a GUID, e.g. 3f2504e0-4f89-11d3-9a0c-0305e82c3301","nextStep":"Send the value as a GUID, as returned by the call that created it.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.Attachment.Restore\". Always read the help before calling a message type."}'));
                    Examples.Add(ContractMgt.Example('Refusal: required request data is missing',
                        '{"type":"Storage.Attachment.Restore","data":{},"lcid":1033}',
                        '{"status":"Error","code":"MultipleErrors","error":"2 problems in the request. Nothing was changed.","errors":[{"code":"MissingParameter","error":"Required parameter \"target\" is missing.","parameter":"target","received":"(missing)","expected":"a value for \"target\"","nextStep":"Provide \"target\" and send the request again."},{"code":"MissingParameter","error":"Required parameter \"systemId\" is missing.","parameter":"systemId","received":"(missing)","expected":"a value for \"systemId\"","nextStep":"Provide \"systemId\" and send the request again."}],"hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.Attachment.Restore\". Always read the help before calling a message type."}'));
                end;
            'Storage.Upload.Begin':
                begin
                    Examples.Add(ContractMgt.Example('A request refused before any change',
                        '{"type":"Storage.Upload.Begin","data":{"fileName":"X160-help/example.txt","declaredSize":5},"lcid":1033}',
                        '{"status":"Error","code":"InvalidParameter","error":"Parameter \"fileName\" must be a file name without folders or relative segments.","parameter":"fileName","received":"X160-help/example.txt","expected":"a nonempty file name without slash or backslash","nextStep":"Send only the file name, for example INV-001.pdf, without a folder path.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.Upload.Begin\". Always read the help before calling a message type."}'));
                    Examples.Add(ContractMgt.Example('Refusal: required request data is missing',
                        '{"type":"Storage.Upload.Begin","data":{},"lcid":1033}',
                        '{"status":"Error","code":"MissingParameter","error":"Required parameter \"fileName\" is missing.","parameter":"fileName","received":"(missing)","expected":"a value for \"fileName\"","nextStep":"Provide \"fileName\" and send the request again.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.Upload.Begin\". Always read the help before calling a message type."}'));
                end;
            'Storage.Upload.Append':
                begin
                    Examples.Add(ContractMgt.Example('A request refused before any change',
                        '{"type":"Storage.Upload.Append","data":{"uploadId":"not-a-guid","sequence":1,"contentBase64":"SGVsbG8="},"lcid":1033}',
                        '{"status":"Error","code":"InvalidParameterFormat","error":"Parameter \"uploadId\" has value \"not-a-guid\", which is not a valid GUID. Expected a GUID, e.g. 3f2504e0-4f89-11d3-9a0c-0305e82c3301.","parameter":"uploadId","received":"not-a-guid","expected":"a GUID, e.g. 3f2504e0-4f89-11d3-9a0c-0305e82c3301","nextStep":"Send the value as a GUID, as returned by the call that created it.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.Upload.Append\". Always read the help before calling a message type."}'));
                    Examples.Add(ContractMgt.Example('Refusal: required request data is missing',
                        '{"type":"Storage.Upload.Append","data":{},"lcid":1033}',
                        '{"status":"Error","code":"MultipleErrors","error":"3 problems in the request. Nothing was changed.","errors":[{"code":"MissingParameter","error":"Required parameter \"uploadId\" is missing.","parameter":"uploadId","received":"(missing)","expected":"a value for \"uploadId\"","nextStep":"Provide \"uploadId\" and send the request again."},{"code":"MissingParameter","error":"Required parameter \"sequence\" is missing.","parameter":"sequence","received":"(missing)","expected":"a value for \"sequence\"","nextStep":"Provide \"sequence\" and send the request again."},{"code":"MissingParameter","error":"Required parameter \"contentBase64\" is missing.","parameter":"contentBase64","received":"(missing)","expected":"a value for \"contentBase64\"","nextStep":"Provide \"contentBase64\" and send the request again."}],"hint":"For usage details, call the \"Help.Implementation.Get\" message type with sub'
                    + 'ject \"Storage.Upload.Append\". Always read the help before calling a message type."}'));
                end;
            'Storage.Upload.Commit':
                begin
                    Examples.Add(ContractMgt.Example('A request refused before any change',
                        '{"type":"Storage.Upload.Commit","data":{"uploadId":"not-a-guid"},"lcid":1033}',
                        '{"status":"Error","code":"InvalidParameterFormat","error":"Parameter \"uploadId\" has value \"not-a-guid\", which is not a valid GUID. Expected a GUID, e.g. 3f2504e0-4f89-11d3-9a0c-0305e82c3301.","parameter":"uploadId","received":"not-a-guid","expected":"a GUID, e.g. 3f2504e0-4f89-11d3-9a0c-0305e82c3301","nextStep":"Send the value as a GUID, as returned by the call that created it.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.Upload.Commit\". Always read the help before calling a message type."}'));
                    Examples.Add(ContractMgt.Example('Refusal: required request data is missing',
                        '{"type":"Storage.Upload.Commit","data":{},"lcid":1033}',
                        '{"status":"Error","code":"MissingParameter","error":"Required parameter \"uploadId\" is missing.","parameter":"uploadId","received":"(missing)","expected":"a value for \"uploadId\"","nextStep":"Provide \"uploadId\" and send the request again.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.Upload.Commit\". Always read the help before calling a message type."}'));
                end;
            'Storage.Upload.Abort':
                begin
                    Examples.Add(ContractMgt.Example('A request refused before any change',
                        '{"type":"Storage.Upload.Abort","data":{"uploadId":"not-a-guid"},"lcid":1033}',
                        '{"status":"Error","code":"InvalidParameterFormat","error":"Parameter \"uploadId\" has value \"not-a-guid\", which is not a valid GUID. Expected a GUID, e.g. 3f2504e0-4f89-11d3-9a0c-0305e82c3301.","parameter":"uploadId","received":"not-a-guid","expected":"a GUID, e.g. 3f2504e0-4f89-11d3-9a0c-0305e82c3301","nextStep":"Send the value as a GUID, as returned by the call that created it.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.Upload.Abort\". Always read the help before calling a message type."}'));
                    Examples.Add(ContractMgt.Example('Refusal: required request data is missing',
                        '{"type":"Storage.Upload.Abort","data":{},"lcid":1033}',
                        '{"status":"Error","code":"MissingParameter","error":"Required parameter \"uploadId\" is missing.","parameter":"uploadId","received":"(missing)","expected":"a value for \"uploadId\"","nextStep":"Provide \"uploadId\" and send the request again.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.Upload.Abort\". Always read the help before calling a message type."}'));
                end;
            'Storage.Upload.Status':
                Examples.Add(ContractMgt.Example('Inspect the response with no configured prerequisites',
                        '{"type":"Storage.Upload.Status","data":{"uploadId":"not-a-guid"},"lcid":1033}',
                        '{"status":"Error","code":"InvalidParameterFormat","error":"Parameter \"uploadId\" has value \"not-a-guid\", which is not a valid GUID. Expected a GUID, e.g. 3f2504e0-4f89-11d3-9a0c-0305e82c3301.","parameter":"uploadId","received":"not-a-guid","expected":"a GUID, e.g. 3f2504e0-4f89-11d3-9a0c-0305e82c3301","nextStep":"Send the value as a GUID, as returned by the call that created it.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.Upload.Status\". Always read the help before calling a message type."}'));
            'Storage.Attachment.CreateLinked':
                begin
                    Examples.Add(ContractMgt.Example('A request refused before any change',
                        '{"type":"Storage.Attachment.CreateLinked","data":{"storageCode":"X160-NOT-CONFIGURED","path":"X160-help/example.txt","fileName":"example.txt"},"lcid":1033}',
                        '{"status":"Error","code":"RecordNotFound","error":"No storage connection is configured for storageCode \"X160-NOT-CONFIGURED\".","parameter":"storageCode","received":"X160-NOT-CONFIGURED","nextStep":"Call Storage.Account.List to see the configured storage codes.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.Attachment.CreateLinked\". Always read the help before calling a message type."}'));
                    Examples.Add(ContractMgt.Example('Refusal: required request data is missing',
                        '{"type":"Storage.Attachment.CreateLinked","data":{},"lcid":1033}',
                        '{"status":"Error","code":"MultipleErrors","error":"4 problems in the request. Nothing was changed.","errors":[{"code":"MissingParameter","error":"Required parameter \"storageCode\" is missing.","parameter":"storageCode","received":"(missing)","expected":"a value for \"storageCode\"","nextStep":"Provide \"storageCode\" and send the request again."},{"code":"MissingParameter","error":"Required parameter \"path\" is missing.","parameter":"path","received":"(missing)","expected":"a value for \"path\"","nextStep":"Provide \"path\" and send the request again."},{"code":"InvalidParameter","error":"Parameter \"fileName\" must be a file name without folders or relative segments.","parameter":"path","expected":"a nonempty file name without slash or backslash","nextStep":"Send a path inside the connection, e.g. invoices/2026/INV-001.pdf."},{"code":"MissingParameter","error":"Required parameter \"fileName\" is missing.","parameter":"fileName","received":"(missing)","expected":"a value for \"fileName\"","nextStep":"Provide \"fileName\" and send the request again."}],"hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.Attachment.CreateLinked\". Always read the help before calling a message type."}'));
                end;
            'Storage.Attachment.ListForRecord':
                Examples.Add(ContractMgt.Example('A request refused before anything is read',
                    '{"type":"Storage.Attachment.ListForRecord","data":{"recordSystemId":"6f1c0d5e-2a3b-4c4d-8e9f-0a1b2c3d4e5f"},"lcid":1033}',
                    '{"status":"Error","code":"MissingParameter","error":"Send tableId or tableName to say which table the record is in.","parameter":"tableId","expected":"tableId or tableName","received":"(missing)","nextStep":"Send tableId or tableName, then retry the request.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.Attachment.ListForRecord\". Always read the help before calling a message type."}'));
            'Storage.Attachment.CreateForRecord':
                begin
                    Examples.Add(ContractMgt.Example('A request refused before any change',
                        '{"type":"Storage.Attachment.CreateForRecord","data":{"fileName":"example.txt","contentBase64":"not-base64!"},"lcid":1033}',
                        '{"status":"Error","code":"MultipleErrors","error":"2 problems in the request. Nothing was changed.","errors":[{"code":"MissingParameter","error":"Send tableId or tableName to say which table the record is in.","parameter":"tableId","expected":"tableId or tableName","received":"(missing)","nextStep":"Send tableId or tableName, then retry the request."},{"code":"InvalidParameterFormat","error":"Parameter \"contentBase64\" is not valid base64 content.","parameter":"contentBase64","expected":"base64 content","nextStep":"Encode the file bytes as standard base64 and send them again."}],"hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.Attachment.CreateForRecord\". Always read the help before calling a message type."}'));
                    Examples.Add(ContractMgt.Example('Refusal: required request data is missing',
                        '{"type":"Storage.Attachment.CreateForRecord","data":{},"lcid":1033}',
                        '{"status":"Error","code":"MultipleErrors","error":"2 problems in the request. Nothing was changed.","errors":[{"code":"MissingParameter","error":"Send tableId or tableName to say which table the record is in.","parameter":"tableId","expected":"tableId or tableName","received":"(missing)","nextStep":"Send tableId or tableName, then retry the request."},{"code":"InvalidParameter","error":"Send exactly one content source: contentBase64 (or the alias content), storageCode with path, or sourceTarget with sourceSystemId.","parameter":"contentBase64, storageCode, sourceSystemId","expected":"exactly one of contentBase64 (or the alias content), storageCode with path, sourceTarget with sourceSystemId","nextStep":"Choose one source: contentBase64 (or content), storageCode with path, or sourceTarget with sourceSystemId."}],"hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.Attachment.CreateForRecord\". Always read the help before calling a message type."}'));
                end;
            'Storage.Upload.CommitToRecord':
                begin
                    Examples.Add(ContractMgt.Example('A request refused before any change',
                        '{"type":"Storage.Upload.CommitToRecord","data":{"uploadId":"not-a-guid","target":"IncomingDocument"},"lcid":1033}',
                        '{"status":"Error","code":"InvalidParameterFormat","error":"Parameter \"uploadId\" has value \"not-a-guid\", which is not a valid GUID. Expected a GUID, e.g. 3f2504e0-4f89-11d3-9a0c-0305e82c3301.","parameter":"uploadId","received":"not-a-guid","expected":"a GUID, e.g. 3f2504e0-4f89-11d3-9a0c-0305e82c3301","nextStep":"Send the value as a GUID, as returned by the call that created it.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.Upload.CommitToRecord\". Always read the help before calling a message type."}'));
                    Examples.Add(ContractMgt.Example('Refusal: required request data is missing',
                        '{"type":"Storage.Upload.CommitToRecord","data":{},"lcid":1033}',
                        '{"status":"Error","code":"MissingParameter","error":"Required parameter \"uploadId\" is missing.","parameter":"uploadId","received":"(missing)","expected":"a value for \"uploadId\"","nextStep":"Provide \"uploadId\" and send the request again.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.Upload.CommitToRecord\". Always read the help before calling a message type."}'));
                end;
            'DataExchange.Definition.Delete':
                Examples.Add(ContractMgt.Example('Refusal: the message type is disabled',
                    '{"type":"DataExchange.Definition.Delete","data":{"code":"INVOICES"},"lcid":1033}',
                    '{"status":"Error","code":"PreconditionFailed","error":"DataExchange.Definition.Delete is disabled. Delete Data Exchange Definitions in Business Central.","parameter":"code","received":"INVOICES","expected":"a message type that is enabled; DataExchange.Definition.Delete is disabled","nextStep":"Delete the Data Exchange definition in Business Central (page Data Exchange Definitions). Use DataExchange.Entry.Delete to delete entries.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"DataExchange.Definition.Delete\". Always read the help before calling a message type."}'));
            'DataExchange.Definition.Export':
                begin
                    Examples.Add(ContractMgt.Example('A request refused before any change',
                        '{"type":"DataExchange.Definition.Export","data":{"code":"X160-MISSING","inline":true},"lcid":1033}',
                        '{"status":"Error","code":"RecordNotFound","error":"No Data Exch. Def exists for code ''X160-MISSING''.","parameter":"code","received":"X160-MISSING","expected":"Use a code returned by DataExchange.Definition.List.","nextStep":"Use a code returned by DataExchange.Definition.List.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"DataExchange.Definition.Export\". Always read the help before calling a message type."}'));
                    Examples.Add(ContractMgt.Example('Refusal: required request data is missing',
                        '{"type":"DataExchange.Definition.Export","data":{},"lcid":1033}',
                        '{"status":"Error","code":"MissingParameter","error":"Missing required ''code'' in the request.","parameter":"code","received":"(missing)","expected":"a JSON string","nextStep":"Provide \"code\" and send the request again.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"DataExchange.Definition.Export\". Always read the help before calling a message type."}'));
                end;
            'DataExchange.Export.Run':
                begin
                    Examples.Add(ContractMgt.Example('A request refused before any change',
                        '{"type":"DataExchange.Export.Run","data":{"dataExchDefCode":"X160-MISSING","tableId":18,"inline":true},"lcid":1033}',
                        '{"status":"Error","code":"RecordNotFound","error":"Data Exchange definition X160-MISSING was not found.","parameter":"dataExchDefCode","received":"X160-MISSING","expected":"an existing Generic Export definition","nextStep":"Call DataExchange.Definition.List with direction Export and use the exact code of a Generic Export definition.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"DataExchange.Export.Run\". Always read the help before calling a message type."}'));
                    Examples.Add(ContractMgt.Example('Refusal: required request data is missing',
                        '{"type":"DataExchange.Export.Run","data":{},"lcid":1033}',
                        '{"status":"Error","code":"MultipleErrors","error":"3 problems in the request. Nothing was changed.","errors":[{"code":"MissingParameter","error":"Parameter \"dataExchDefCode\" is required.","parameter":"dataExchDefCode","received":"not supplied","expected":"a JSON string of at most 20 characters","nextStep":"Send \"dataExchDefCode\" as a JSON string of at most 20 characters and retry."},{"code":"MissingParameter","error":"Name the records to export with tableId or tableName (and an optional tableView), or with recordIds.","parameter":"tableId","received":"(missing)","expected":"tableId or tableName, or recordIds","nextStep":"Send tableId 18 with tableView WHERE(No.=FILTER(10000..30000)), for example, or a recordIds array of SystemIds."},{"code":"MissingParameter","error":"Choose where the file goes: storageCode with path or folderPath, or inline true.","parameter":"storageCode","received'
                    + '":"(missing)","expected":"storageCode, or inline true","nextStep":"Send storageCode (find it with Storage.Account.List), or inline true for a file of at most 1 MB."}],"hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"DataExchange.Export.Run\". Always read the help before calling a message type."}'));
                end;
            'DataExchange.Import.Run':
                begin
                    Examples.Add(ContractMgt.Example('Import a Foundation staging blob',
                        '{"type":"DataExchange.Import.Run","data":{"dataExchDefCode":"INVOICES","stagingId":"3f2504e0-4f89-11d3-9a0c-0305e82c3301"},"lcid":1033}',
                        '{"status":"Success","data":{"entryNo":12,"dataExchDefCode":"INVOICES","fileName":"invoices.csv","lineCount":2,"fieldCount":8,"stagingId":"3f2504e0-4f89-11d3-9a0c-0305e82c3301","stagingConsumed":true,"processed":false}}'));

                    Examples.Add(ContractMgt.Example('A request refused before any change',
                        '{"type":"DataExchange.Import.Run","data":{"dataExchDefCode":"X160-MISSING","contentBase64":"SGVsbG8="},"lcid":1033}',
                        '{"status":"Error","code":"RecordNotFound","error":"Data Exchange definition X160-MISSING was not found.","parameter":"dataExchDefCode","received":"X160-MISSING","expected":"an existing Generic Import or Payroll Import definition","nextStep":"Call DataExchange.Definition.List with direction Import and use the exact code of a Generic Import or Payroll Import definition.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"DataExchange.Import.Run\". Always read the help before calling a message type."}'));
                    Examples.Add(ContractMgt.Example('Refusal: required request data is missing',
                        '{"type":"DataExchange.Import.Run","data":{},"lcid":1033}',
                        '{"status":"Error","code":"MultipleErrors","error":"2 problems in the request. Nothing was changed.","errors":[{"code":"MissingParameter","error":"Parameter \"dataExchDefCode\" is required.","parameter":"dataExchDefCode","received":"not supplied","expected":"a JSON string of at most 20 characters","nextStep":"Send \"dataExchDefCode\" as a JSON string of at most 20 characters and retry."},{"code":"MissingParameter","error":"Send contentBase64, stagingId, or storageCode with path to select the file to import.","parameter":"contentBase64","received":"(missing)","expected":"exactly one source: contentBase64, stagingId, or storageCode with path","nextStep":"Send contentBase64, stagingId, or storageCode with path to select the file to import."}],"hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"DataExchange.Import.Run\". Always read the help before calling a message type."}'));
                end;
            'Help.DataExchange.Get':
                Examples.Add(ContractMgt.Example('Inspect the response with no configured prerequisites',
                        '{"type":"Help.DataExchange.Get","data":{},"lcid":1033}',
                        '{"status":"Success","data":{"format":"markdown","markdown":"# Bifrost Attachments - Data Exchange message types\r\n\r\nRun the Business Central Data Exchange Framework (Data Exch. Def, Data Exchange Type and Data Exch. entries) without the user interface: install definitions, import files into parsed entries, apply the mappings, and export records or payment journals to files in storage.\r\n\r\n## Pipeline\r\n\r\n1. **Install or discover** a definition: `DataExchange.Definition.Import` installs the standard definition XML (`storageCode` + `path`, `contentBase64` up to 1 MB, or a chunked `uploadId`; `overwrite`, `newCode`). `DataExchange.Definition.List` and `DataExchange.Definition.Get` show what exists; `DataExchange.Definition.Export` returns the header by default; `inline: true` adds the XML, and `storageCode` + `path`/`folderPath` writes the XML to storage. Both XML destinations may '
                    + 'be requested. Storage writes refuse an existing file by default; overwrite: true explicitly allows replacement. Linked attachment files remain protected. External writes cannot be rolled back.\r\n2. **Import** a file with a Generic Import or Payroll Import definition: `DataExchange.Import.Run` (`storageCode` + `path` of a stored file, which stays unchanged, or `contentBase64` up to 1 MB, or Foundation `stagingId`, consumed on successful import and kept on import failure) or, for a large file, `Storage.Upload.Begin` -> `Storage.Upload.Append` -> `Storage.Upload.CommitToDataExchange` (`uploadId`, `dataExchDefCode`, optional `keepFileInStorage`). Both create a Data Exch. entry, run the definition reader and return `entryNo`, `lineCount` and `fieldCount`. A file the reader cannot read is refused and leaves no entry. Parsing a Payroll Import file does not imply its journal mapping can be processed here; mappings requiring journal records must run from the payroll journal page.\r\n3. **Inspect** the parsed fields: `DataExchange.Entry.Get` (`entryNo`, paged `fields`), `DataExchange.Entry.List` for older entries.\r\n4. **Process** the entry: `DataExchange.Entry.Process` runs the definition mappings and returns `targets[]` (table, inserted and modified '
                    + 'counts, record SystemIds). Or send `process: true` on the import to do both in one call; the import is then committed first, and a processing error is returned in `processResult.errors` while the entry stays.\r\n5. **Export**: `DataExchange.Export.Run` runs a Generic Export definition over `tableId`/`tableName` with `tableView`, or over `recordIds`, and delivers the file to storage (`storageCode` + `path` or `folderPath`) and/or `inline` (up to 1 MB). `DataExchange.PaymentExport.Run` exports a payment journal batch (`journalTemplate`, `journalBatch`) with the payment export format of its bank account, marks the lines as exported and delivers the bank file.\r\n6. **Clean up**: `DataExchange.Entry.Delete` deletes an entry and its fields. `DataExchange.Definition.Delete` is disabled and refuses every call with PreconditionFailed; delete Data Exchange definitions in Business Central. Entries created by these types are also removed by the retention policy on Bifrost Data Exchange Entry (30 days by default).\r\n\r\nIncoming documents are'
                    + ' the other import path: wire a Generic Import definition that maps to the intermediate table with `DataExchange.Type.Set` (optional `entityType`: Invoice or Credit Memo; omission preserves an existing value), then send the file with `Storage.Upload.CommitToRecord` or `Storage.Attachment.CreateLinked` (`target` IncomingDocument, `dataExchangeType`, `process`). `DataExchange.Entry.Process` refuses intermediate-table mappings and points there. Load a bank statement file on the bank account reconciliation in the Web Client, or through a bank connection.\r\n\r\n## Which type do I need?\r\n\r\n| I want to | Message type |\r\n|---|---|\r\n| Find a definition code | `DataExchange.Definition.List` |\r\n| See how a definition maps columns to fields | `DataExchange.Definition.Get` |\r\n| Install a definition from its XML | `DataExchange.Definition.Import` |\r\n| Get a definition as XML, or only its header | `DataExchange.Definition.Export` |\r\n| Remove a definition | Not available: `DataExchange.Definition.Delete` is disabled; delete it in Business Central |\r\n| S'
                    + 'ee which Data Exchange Types exist | `DataExchange.Type.List` |\r\n| Bind a Data Exchange Type to an import definition | `DataExchange.Type.Set` |\r\n| Import a stored file, staged blob or small inline content | `DataExchange.Import.Run` |\r\n| Import a large file sent in chunks | `Storage.Upload.CommitToDataExchange` |\r\n| Write the parsed lines to the business tables | `DataExchange.Entry.Process` |\r\n| Export records to a file | `DataExchange.Export.Run` |\r\n| Create the bank payment file of a payment journal | `DataExchange.PaymentExport.Run` |\r\n| List, read or delete entries | `DataExchange.Entry.List`, `DataExchange.Entry.Get`, `DataExchange.Entry.Delete` |\r\n\r\n## Chaining\r\n\r\nEvery code a list returns is the exact value the next call expects: `code` from `DataExchange.Definition.List` or `codes[]` from `DataExchange.Definition.Import` goes into `code` of `DataExchange.Definition.Get'
                    + '` and `DataExchange.Definition.Export`, and into `dataExchDefCode` of `DataExchange.Type.Set`, `DataExchange.Import.Run`, `Storage.Upload.CommitToDataExchange`, `DataExchange.Export.Run` and `DataExchange.Entry.List`. `entryNo` from an import, an export or `DataExchange.Entry.List` goes into `DataExchange.Entry.Get`, `DataExchange.Entry.Process` and `DataExchange.Entry.Delete`. `storageCode` and `path` of an export go into `Storage.File.Get`. Codes are never trimmed, upper-cased or shortened; send them exactly as returned.\r\n\r\n## Errors\r\n\r\nA refused call answers `status = Error` with `code`, `parameter`, `received`, `expected` and `nextStep` for every problem found. A failure after a write (a reader or mapping error, a file over 1 MB with `inline`, a failed storage write) rolls the call back. Read `Help.Implementation.Get` (subject = the message t'
                    + 'ype) for the full contract of one type.\r\n\r\n## Permissions\r\n\r\nAssign `BIFROST DataExch ori` with the Foundation API baseline. This role grants table read access, including the definition read by `DataExchange.Definition.Export`; it does not grant table writes. Definition.Export is registered Inbound because its optional storage output writes an external file; the storage connector also requires its own permissions.\r\nThe write types additionally require the standard Business Central permissions of the tables they write: Data Exch. and Data Exch. Field for imports and exports, the definition tables for `DataExchange.Definition.Import`, the target tables of the mappings for processing, and Gen. Journal Line and Credit Transfer Register for payment exports. Types with `storageCode` also use the storage connection. `BIFROST Attach ori` does not gr'
                    + 'ant these Data Exchange table permissions.\r\n"}}'));
            'DataExchange.Definition.List':
                Examples.Add(ContractMgt.Example('Inspect the response with no configured prerequisites',
                        '{"type":"DataExchange.Definition.List","data":{},"lcid":1033}',
                        '{"status":"Success","data":{"count":13,"definitions":[{"code":"ECB-EXCHANGE-RATES","name":"European Central Bank Currency Exchange Rates","type":"Generic Import","fileType":"Xml","readingWritingCodeunit":"Import XML File to Data Exch.","readingWritingXmlPort":"","extDataHandlingCodeunit":"","lineDefCount":1,"mappingCount":1,"usedByDataExchangeTypes":["ECB-EXCHANGE-RATES"]},{"code":"EDOCPEPPOLCRMEMOIMP","name":"e-Doc PEPPOL - Credit Memo Import","type":"Generic Import","fileType":"Xml","readingWritingCodeunit":"Import XML File to Data Exch.","readingWritingXmlPort":"","extDataHandlingCodeunit":"","lineDefCount":3,"mappingCount":3,"usedByDataExchangeTypes":[]},{"code":"EDOCPEPPOLINVIMP","name":"e-Doc PEPPOL - Invoice Import","type":"Generic Import","fileType":"Xml","readingWritingCodeunit":"Import XML File to Data Exch.","readingWritingXmlPort":"","extDataHandlingCodeunit":"","lineDefCount'
                    + '":3,"mappingCount":3,"usedByDataExchangeTypes":[]},{"code":"EDOCPEPPOLSALCRMEXP","name":"e-Doc PEPPOL - Sales Credit Memo Export","type":"Generic Export","fileType":"Xml","readingWritingCodeunit":"Export Generic XML","readingWritingXmlPort":"","extDataHandlingCodeunit":"E-Doc. DED PEPPOL External","lineDefCount":18,"mappingCount":18,"usedByDataExchangeTypes":[]},{"code":"EDOCPEPPOLSALINVEXP","name":"e-Doc PEPPOL - Sales Invoice Export","type":"Generic Export","fileType":"Xml","readingWritingCodeunit":"Export Generic XML","readingWritingXmlPort":"","extDataHandlingCodeunit":"E-Doc. DED PEPPOL External","lineDefCount":17,"mappingCount":17,"usedByDataExchangeTypes":[]},{"code":"EDOCPEPPOLSRVCRMEXP","name":"e-Doc PEPPOL - Service Credit Memo Export","type":"Generic Export","fileType":"Xml","readingWritingCodeunit":"Export Generic XML","readingWritingXmlPort":"","extDataHandlingCodeunit":"E-D'
                    + 'oc. DED PEPPOL External","lineDefCount":18,"mappingCount":18,"usedByDataExchangeTypes":[]},{"code":"EDOCPEPPOLSRVINVEXP","name":"e-Doc PEPPOL - Service Invoice Export","type":"Generic Export","fileType":"Xml","readingWritingCodeunit":"Export Generic XML","readingWritingXmlPort":"","extDataHandlingCodeunit":"E-Doc. DED PEPPOL External","lineDefCount":17,"mappingCount":17,"usedByDataExchangeTypes":[]},{"code":"OCRCREDITMEMO","name":"OCR - Credit Memo","type":"Generic Import","fileType":"Xml","readingWritingCodeunit":"Import XML File to Data Exch.","readingWritingXmlPort":"","extDataHandlingCodeunit":"","lineDefCount":1,"mappingCount":1,"usedByDataExchangeTypes":["OCRCREDITMEMO"]},{"code":"OCRINVOICE","name":"OCR - Invoice","type":"Generic Import","fileType":"Xml","readingWritingCodeunit":"Import XML File to Data Exch.","readingWritingXmlPort":"","extDataHandlingCodeunit":"","lineDefCount":'
                    + '2,"mappingCount":2,"usedByDataExchangeTypes":["OCRINVOICE"]},{"code":"PEPPOLCREDITMEMO","name":"PEPPOL - Credit Memo","type":"Generic Import","fileType":"Xml","readingWritingCodeunit":"Import XML File to Data Exch.","readingWritingXmlPort":"","extDataHandlingCodeunit":"","lineDefCount":2,"mappingCount":2,"usedByDataExchangeTypes":["PEPPOLCREDITMEMO"]},{"code":"PEPPOLINVOICE","name":"PEPPOL - Invoice","type":"Generic Import","fileType":"Xml","readingWritingCodeunit":"Import XML File to Data Exch.","readingWritingXmlPort":"","extDataHandlingCodeunit":"","lineDefCount":2,"mappingCount":2,"usedByDataExchangeTypes":["PEPPOLINVOICE"]},{"code":"SEPA CAMT","name":"SEPA CAMT","type":"Bank Statement Import","fileType":"Xml","readingWritingCodeunit":"Import Bank Statement","readingWritingXmlPort":"","extDataHandlingCodeunit":"Read Data Exch. from File","lineDefCount":1,"mappingCount":2,"usedByDataE'
                    + 'xchangeTypes":["SEPA CAMT"]},{"code":"SEPA CAMT 053-08","name":"SEPA CAMT 053.001.08","type":"Bank Statement Import","fileType":"Xml","readingWritingCodeunit":"Import Bank Statement","readingWritingXmlPort":"","extDataHandlingCodeunit":"Read Data Exch. from File","lineDefCount":1,"mappingCount":2,"usedByDataExchangeTypes":["SEPA CAMT 053-08"]}]}}'));
            'DataExchange.Definition.Get':
                Examples.Add(ContractMgt.Example('Inspect the response with no configured prerequisites',
                        '{"type":"DataExchange.Definition.Get","data":{"code":"X160-MISSING"},"lcid":1033}',
                        '{"status":"Error","code":"RecordNotFound","error":"No Data Exch. Def exists for code ''X160-MISSING''.","parameter":"code","received":"X160-MISSING","expected":"Use a code returned by DataExchange.Definition.List.","nextStep":"Use a code returned by DataExchange.Definition.List.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"DataExchange.Definition.Get\". Always read the help before calling a message type."}'));
            'DataExchange.Type.List':
                Examples.Add(ContractMgt.Example('Inspect the response with no configured prerequisites',
                        '{"type":"DataExchange.Type.List","data":{},"lcid":1033}',
                        '{"status":"Success","data":{"count":7,"types":[{"code":"ECB-EXCHANGE-RATES","description":"European Central Bank Currency Exchange Rates","dataExchDefCode":"ECB-EXCHANGE-RATES","userFeedbackCodeunit":"","validationCodeunit":"","dataHandlingCodeunit":"","type":"Generic Import"},{"code":"OCRCREDITMEMO","description":"OCR - Credit Memo","dataExchDefCode":"OCRCREDITMEMO","userFeedbackCodeunit":"","validationCodeunit":"","dataHandlingCodeunit":"Map DataExch To Intermediate","type":"Generic Import"},{"code":"OCRINVOICE","description":"OCR - Invoice","dataExchDefCode":"OCRINVOICE","userFeedbackCodeunit":"","validationCodeunit":"","dataHandlingCodeunit":"Map DataExch To Intermediate","type":"Generic Import"},{"code":"PEPPOLCREDITMEMO","description":"PEPPOL - Credit Memo","dataExchDefCode":"PEPPOLCREDITMEMO","userFeedbackCodeunit":"","validationCodeunit":"","dataHandlingCodeunit":"Map DataExch To'
                    + ' Intermediate","type":"Generic Import"},{"code":"PEPPOLINVOICE","description":"PEPPOL - Invoice","dataExchDefCode":"PEPPOLINVOICE","userFeedbackCodeunit":"","validationCodeunit":"","dataHandlingCodeunit":"Map DataExch To Intermediate","type":"Generic Import"},{"code":"SEPA CAMT","description":"SEPA CAMT","dataExchDefCode":"SEPA CAMT","userFeedbackCodeunit":"","validationCodeunit":"","dataHandlingCodeunit":"","type":"Bank Statement Import"},{"code":"SEPA CAMT 053-08","description":"SEPA CAMT 053.001.08","dataExchDefCode":"SEPA CAMT 053-08","userFeedbackCodeunit":"","validationCodeunit":"","dataHandlingCodeunit":"","type":"Bank Statement Import"}]}}'));
            'DataExchange.Entry.List':
                Examples.Add(ContractMgt.Example('Inspect the response with no configured prerequisites',
                        '{"type":"DataExchange.Entry.List","data":{"dataExchDefCode":"X160-MISSING","take":1},"lcid":1033}',
                        '{"status":"Success","data":{"count":0,"skip":0,"take":1,"entries":[]}}'));
            'DataExchange.Entry.Get':
                Examples.Add(ContractMgt.Example('Inspect the response with no configured prerequisites',
                        '{"type":"DataExchange.Entry.Get","data":{"entryNo":-1},"lcid":1033}',
                        '{"status":"Error","code":"InvalidParameter","error":"''entryNo'' must be an integer.","parameter":"entryNo","received":"-1","expected":"an integer greater than 0","nextStep":"Send \"entryNo\" as an integer within the allowed range.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"DataExchange.Entry.Get\". Always read the help before calling a message type."}'));
            'Storage.Upload.CommitToDataExchange':
                begin
                    Examples.Add(ContractMgt.Example('A request refused before any change',
                        '{"type":"Storage.Upload.CommitToDataExchange","data":{"uploadId":"not-a-guid","dataExchDefCode":"X160-MISSING"},"lcid":1033}',
                        '{"status":"Error","code":"InvalidParameterFormat","error":"Parameter \"uploadId\" has value \"not-a-guid\", which is not a valid GUID. Expected a GUID, e.g. 3f2504e0-4f89-11d3-9a0c-0305e82c3301.","parameter":"uploadId","received":"not-a-guid","expected":"a GUID, e.g. 3f2504e0-4f89-11d3-9a0c-0305e82c3301","nextStep":"Send the value as a GUID, as returned by the call that created it.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.Upload.CommitToDataExchange\". Always read the help before calling a message type."}'));
                    Examples.Add(ContractMgt.Example('Refusal: required request data is missing',
                        '{"type":"Storage.Upload.CommitToDataExchange","data":{},"lcid":1033}',
                        '{"status":"Error","code":"MultipleErrors","error":"2 problems in the request. Nothing was changed.","errors":[{"code":"MissingParameter","error":"Required parameter \"uploadId\" is missing.","parameter":"uploadId","received":"(missing)","expected":"a value for \"uploadId\"","nextStep":"Provide \"uploadId\" and send the request again."},{"code":"MissingParameter","error":"Parameter \"dataExchDefCode\" is required.","parameter":"dataExchDefCode","received":"not supplied","expected":"a JSON string of at most 20 characters","nextStep":"Send \"dataExchDefCode\" as a JSON string of at most 20 characters and retry."}],"hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"Storage.Upload.CommitToDataExchange\". Always read the help before calling a message type."}'));
                end;
            'DataExchange.Entry.Process':
                begin
                    Examples.Add(ContractMgt.Example('A request refused before any change',
                        '{"type":"DataExchange.Entry.Process","data":{"entryNo":-1},"lcid":1033}',
                        '{"status":"Error","code":"InvalidParameter","error":"Parameter \"entryNo\" must be greater than 0.","parameter":"entryNo","received":"-1","expected":"an existing entry number","nextStep":"Use an entryNo returned by DataExchange.Import.Run or DataExchange.Entry.List.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"DataExchange.Entry.Process\". Always read the help before calling a message type."}'));
                    Examples.Add(ContractMgt.Example('Refusal: required request data is missing',
                        '{"type":"DataExchange.Entry.Process","data":{},"lcid":1033}',
                        '{"status":"Error","code":"MissingParameter","error":"Required parameter \"entryNo\" is missing.","parameter":"entryNo","received":"(missing)","expected":"a value for \"entryNo\"","nextStep":"Provide \"entryNo\" and send the request again.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"DataExchange.Entry.Process\". Always read the help before calling a message type."}'));
                end;
            'DataExchange.Entry.Delete':
                begin
                    Examples.Add(ContractMgt.Example('A request refused before any change',
                        '{"type":"DataExchange.Entry.Delete","data":{"entryNo":-1},"lcid":1033}',
                        '{"status":"Error","code":"InvalidParameter","error":"Parameter \"entryNo\" must be greater than 0.","parameter":"entryNo","received":"-1","expected":"an existing entry number","nextStep":"Use an entryNo returned by DataExchange.Entry.List.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"DataExchange.Entry.Delete\". Always read the help before calling a message type."}'));
                    Examples.Add(ContractMgt.Example('Refusal: required request data is missing',
                        '{"type":"DataExchange.Entry.Delete","data":{},"lcid":1033}',
                        '{"status":"Error","code":"MissingParameter","error":"Required parameter \"entryNo\" is missing.","parameter":"entryNo","received":"(missing)","expected":"a value for \"entryNo\"","nextStep":"Provide \"entryNo\" and send the request again.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"DataExchange.Entry.Delete\". Always read the help before calling a message type."}'));
                end;
            'DataExchange.Definition.Import':
                begin
                    Examples.Add(ContractMgt.Example('A request refused before any change',
                        '{"type":"DataExchange.Definition.Import","data":{"contentBase64":"not-base64!"},"lcid":1033}',
                        '{"status":"Error","code":"InvalidParameterFormat","error":"Parameter \"contentBase64\" is not valid base64 content.","parameter":"contentBase64","expected":"base64 content","nextStep":"Encode the file bytes as standard base64 and send them again.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"DataExchange.Definition.Import\". Always read the help before calling a message type."}'));
                    Examples.Add(ContractMgt.Example('Refusal: required request data is missing',
                        '{"type":"DataExchange.Definition.Import","data":{},"lcid":1033}',
                        '{"status":"Error","code":"MultipleErrors","error":"2 problems in the request. Nothing was changed.","errors":[{"code":"MissingParameter","error":"Parameter \"storageCode\" is required.","parameter":"storageCode","received":"not supplied","expected":"a JSON string of at most 20 characters","nextStep":"Send \"storageCode\" as a JSON string of at most 20 characters and retry."},{"code":"MissingParameter","error":"Parameter \"path\" is required.","parameter":"path","received":"not supplied","expected":"a JSON string of at most 2048 characters","nextStep":"Send \"path\" as a JSON string of at most 2048 characters and retry."}],"hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"DataExchange.Definition.Import\". Always read the help before calling a message type."}'));
                end;
            'DataExchange.PaymentExport.Run':
                begin
                    Examples.Add(ContractMgt.Example('A request refused before any change',
                        '{"type":"DataExchange.PaymentExport.Run","data":{"journalTemplate":"X160-MISSING","journalBatch":"X160-MISSING","inline":true},"lcid":1033}',
                        '{"status":"Error","code":"MultipleErrors","error":"2 problems in the request. Nothing was changed.","errors":[{"code":"InvalidParameterFormat","error":"Parameter \"journalTemplate\" exceeds the maximum of 10 characters.","parameter":"journalTemplate","received":"X160-MISSING","expected":"a JSON string of at most 10 characters","nextStep":"Send \"journalTemplate\" as a JSON string of at most 10 characters and retry."},{"code":"InvalidParameterFormat","error":"Parameter \"journalBatch\" exceeds the maximum of 10 characters.","parameter":"journalBatch","received":"X160-MISSING","expected":"a JSON string of at most 10 characters","nextStep":"Send \"journalBatch\" as a JSON string of at most 10 characters and retry."}],"hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"DataExchange.PaymentExport.Run\". Always read the help before calling a message type'
                    + '."}'));
                    Examples.Add(ContractMgt.Example('Refusal: a line is already exported and reExport is not true',
                        '{"type":"DataExchange.PaymentExport.Run","data":{"journalTemplate":"ZZMCP251","journalBatch":"RE251","inline":true},"lcid":1033}',
                        '{"status":"Error","code":"PreconditionFailed","error":"Journal batch ZZMCP251 RE251 is already exported to a payment file: line no. 20000. Nothing was exported.","parameter":"reExport","received":"false","expected":"reExport true to export lines that are already exported","nextStep":"Set reExport=true to export again; a new payment file is created. Check first that the bank has not received the earlier file.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"DataExchange.PaymentExport.Run\". Always read the help before calling a message type."}'));
                    Examples.Add(ContractMgt.Example('Export the same batch again with reExport true',
                        '{"type":"DataExchange.PaymentExport.Run","data":{"journalTemplate":"ZZMCP251","journalBatch":"RE251","inline":true,"reExport":true},"lcid":1033}',
                        '{"status":"Success","data":{"journalTemplate":"ZZMCP251","journalBatch":"RE251","bankAccountNo":"ZZMCP251","paymentExportFormat":"ZZMCP251","lineCount":2,"exportedLineCount":2,"entryNo":202,"fileName":"ZZPAY251 .txt","contentLength":60,"contentBase64":"UEFZMjUxO1paTUNQMjUxO1JFMjUxO3swNDI2MTg3MC1DN0M1LTQ0NzAtQkZDMS0zQUM2RDg0MjYxRjJ9"}}'));
                    Examples.Add(ContractMgt.Example('Refusal: required request data is missing',
                        '{"type":"DataExchange.PaymentExport.Run","data":{},"lcid":1033}',
                        '{"status":"Error","code":"MultipleErrors","error":"3 problems in the request. Nothing was changed.","errors":[{"code":"MissingParameter","error":"Parameter \"journalTemplate\" is required.","parameter":"journalTemplate","received":"not supplied","expected":"a JSON string of at most 10 characters","nextStep":"Send \"journalTemplate\" as a JSON string of at most 10 characters and retry."},{"code":"MissingParameter","error":"Parameter \"journalBatch\" is required.","parameter":"journalBatch","received":"not supplied","expected":"a JSON string of at most 10 characters","nextStep":"Send \"journalBatch\" as a JSON string of at most 10 characters and retry."},{"code":"MissingParameter","error":"Choose where the file goes: storageCode with path or folderPath, or inline true.","parameter":"storageCode","received":"(missing)","expected":"storageCode, or inline true","nextStep":"Send storageCode (f'
                    + 'ind it with Storage.Account.List), or inline true for a file of at most 1 MB."}],"hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"DataExchange.PaymentExport.Run\". Always read the help before calling a message type."}'));
                end;
            'DataExchange.Type.Set':
                begin
                    Examples.Add(ContractMgt.Example('A request refused before any change',
                        '{"type":"DataExchange.Type.Set","data":{"code":"X160-TYPE","dataExchDefCode":"X160-MISSING"},"lcid":1033}',
                        '{"status":"Error","code":"RecordNotFound","error":"Data Exchange definition X160-MISSING was not found.","parameter":"dataExchDefCode","received":"X160-MISSING","expected":"an existing Generic Import definition","nextStep":"Call DataExchange.Definition.List and select a definition of an accepted kind using its exact code.","hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"DataExchange.Type.Set\". Always read the help before calling a message type."}'));
                    Examples.Add(ContractMgt.Example('Refusal: required request data is missing',
                        '{"type":"DataExchange.Type.Set","data":{},"lcid":1033}',
                        '{"status":"Error","code":"MultipleErrors","error":"2 problems in the request. Nothing was changed.","errors":[{"code":"MissingParameter","error":"Parameter \"code\" is required.","parameter":"code","received":"not supplied","expected":"a JSON string of at most 20 characters","nextStep":"Send \"code\" as a JSON string of at most 20 characters and retry."},{"code":"MissingParameter","error":"Parameter \"dataExchDefCode\" is required.","parameter":"dataExchDefCode","received":"not supplied","expected":"a JSON string of at most 20 characters","nextStep":"Send \"dataExchDefCode\" as a JSON string of at most 20 characters and retry."}],"hint":"For usage details, call the \"Help.Implementation.Get\" message type with subject \"DataExchange.Type.Set\". Always read the help before calling a message type."}'));
                end;
        end;
    end;

    /// <summary>Builds the English overview for a storage or Data Exchange message type.</summary>
    /// <param name="MessageType">The public message type name.</param>
    /// <returns>The overview chapter; empty for an unknown type.</returns>
    procedure GetOverview(MessageType: Text): Text
    begin
        case MessageType of
            'Storage.Account.List':
                exit('Lists configured storage connections with their codes, descriptions, connectors, base paths and enabled status. Choose an enabled connection code for storageCode; no connector credentials are returned.');
            'Storage.File.List':
                exit('Lists files below a directory relative to the selected connection. Use the returned relative paths with Storage.File.Get; this call does not download file content.');
            'Storage.File.Get':
                exit('Downloads one file from the selected connection and returns its content as base64. The path is relative to the connection; the file stays in storage.');
            'Storage.Attachment.CreateFromStaging':
                exit('Creates a document attachment on a record, or an incoming document attachment, from one Foundation staging row, stores its content in the selected connection (offloaded) and consumes the row (Take). On any failure the row is kept.');
            'Storage.File.CreateFromStaging':
                exit('Writes the content of one Foundation staging row to a file path in the selected connection and consumes the row (Take). The row must belong to the caller in the same company; on any failure it is kept.');
            'Storage.File.CopyToStaging':
                exit('Copies one file from the selected storage connection into one Foundation staging row and returns its stagingId. The storage file stays unchanged; pass the stagingId to a consuming message type.');
            'Storage.File.Create':
                exit('Decodes contentBase64 and writes a file to the selected connection at a relative path. This external write is outside the Business Central transaction.');
            'Storage.File.Delete':
                exit('Deletes one file at a relative path in the selected connection. The external deletion cannot be rolled back with the Business Central transaction.');
            'Storage.File.Copy':
                exit('Copies a file between two relative paths in the selected connection. The source remains available; the external write is outside the Business Central transaction.');
            'Storage.File.Move':
                exit('Moves a file between two relative paths in the selected connection. The external change cannot be rolled back with the Business Central transaction.');
            'Storage.File.Exists':
                exit('Checks whether a file exists at a relative path in the selected connection. It returns the existence result without downloading or changing the file.');
            'Storage.Directory.List':
                exit('Lists directories below a relative path in the selected connection. It does not list file content or change the storage.');
            'Storage.Directory.Create':
                exit('Creates a directory at a relative path in the selected connection. The external write is outside the Business Central transaction.');
            'Storage.Directory.Delete':
                exit('Deletes a directory at a relative path in the selected connection. The external deletion cannot be rolled back with the Business Central transaction.');
            'Storage.Directory.Exists':
                exit('Checks whether a directory exists at a relative path in the selected connection. It does not create the directory.');
            'Storage.Attachment.Offload':
                exit('Moves the content of an existing IncomingDocument or DocumentAttachment into storage and keeps a link so Business Central can still open it. The external file write is outside the Business Central transaction.');
            'Storage.Attachment.Restore':
                exit('Restores an offloaded IncomingDocument or DocumentAttachment to Business Central. Deletes a file created by Bifrost only after the last attachment link is removed; pre-existing files and legacy links are preserved. Any external deletion cannot be rolled back with the Business Central transaction.');
            'Storage.Upload.Begin':
                exit('Opens a chunked upload and returns its uploadId. Append numbered base64 chunks, then choose Commit, CommitToRecord, CommitToDataExchange or CommitToStaging; use Abort to discard an open session.');
            'Storage.Upload.Append':
                exit('Stores one numbered base64 chunk in an open upload session. Repeating the same sequence number replaces that chunk; use Storage.Upload.Status to inspect progress.');
            'Storage.Upload.Commit':
                exit('Assembles the chunks of an upload session and writes the file to its storage connection. The external write is outside the Business Central transaction; use CommitToRecord for a record-only upload.');
            'Storage.Upload.Abort':
                exit('Discards an open upload session and its chunks without writing a file to external storage. Use this to cancel an upload that will not be committed.');
            'Storage.Upload.Status':
                exit('Returns the state, declared size and received chunks of an upload session. It does not append content or commit the upload.');
            'Storage.Attachment.CreateLinked':
                exit('Links a file already in storage to a new or existing Incoming Document. It uses the storage connection and relative path instead of uploading another copy.');
            'Storage.Attachment.ListForRecord':
                exit('Lists the document attachments of one Business Central record (tableId or tableName with recordSystemId or no), newest first, with attachmentId, fileName, kind, sizeBytes, capturedAt, capturedBy and caption. Filter by kind and page with skip and take. Reads only; offloaded content is not fetched.');
            'Storage.Attachment.CreateForRecord':
                exit('Creates a DocumentAttachment on a Business Central record from exactly one source: inline base64, a file in storage, or another IncomingDocument or DocumentAttachment (sourceTarget with sourceSystemId). It never creates an IncomingDocument; use Storage.Attachment.CreateLinked for that.');
            'Storage.Upload.CommitToRecord':
                exit('Assembles an upload session and creates an IncomingDocument or a DocumentAttachment (target; DocumentAttachment is the default). The content is stored in Business Central and nothing is written to external storage.');
            'DataExchange.Definition.List':
                exit('Lists Data Exchange definitions available to the caller, including their codes and types. Select a compatible code before importing or exporting data.');
            'DataExchange.Definition.Get':
                exit('Returns the structure of one Data Exchange definition, including its line, column and mapping metadata. It does not run the definition or import a file.');
            'DataExchange.Type.List':
                exit('Lists Data Exchange Types and their linked import and export definitions. Use the returned codes to choose or configure the definition used by a workflow.');
            'DataExchange.Entry.List':
                exit('Lists the Bifröst Data Exchange entries created by the caller. Use an entry number with Entry.Get to inspect it or Entry.Process to run its mappings.');
            'DataExchange.Entry.Get':
                exit('Returns one Data Exchange entry and its parsed data. File content is included only when requested and within the inline limit; no mappings are run.');
        end;
        exit('');
    end;

    /// <summary>Returns the additional file-import and listing transaction notes.</summary>
    /// <param name="MessageType">The contract message type.</param>
    /// <returns>The story #282 notes for the selected contract.</returns>
    procedure GetTransactionNotes(MessageType: Text): Text
    begin
        case MessageType of
            'Storage.File.List':
                exit(FileListFilterLbl + ' ' + FileListCapLbl + ' ' + FileListTruncatedLbl);
            'DataExchange.Import.Run':
                exit(ImportMemoryLbl + ' ' + ProcessTransactionLbl);
            'Storage.Upload.CommitToDataExchange':
                exit(ProcessTransactionLbl);
        end;
        exit('');
    end;

    /// <summary>Builds the envelope shared by storage requests.</summary>
    procedure GetEnvelope(DataRequired: Boolean) Envelope: JsonObject
    var
        Subject: JsonObject;
        Forms: JsonArray;
    begin
        Subject.Add('use', 'notUsed');
        Subject.Add('forms', Forms);
        Subject.Add('description', 'The storage message is identified by its message type; it has no subject record.');
        Envelope.Add('subject', Subject);
        Envelope.Add('dataRequired', DataRequired);
        Envelope.Add('version', '1.0');
        Envelope.Add('contentType', 'text/json');
    end;

    /// <summary>Builds the envelope shared by Data Exchange requests.</summary>
    /// <param name="DataRequired">Whether the request must carry data.</param>
    /// <returns>The envelope chapter.</returns>
    procedure GetDataExchangeEnvelope(DataRequired: Boolean) Envelope: JsonObject
    var
        Subject: JsonObject;
        Forms: JsonArray;
    begin
        Subject.Add('use', 'notUsed');
        Subject.Add('forms', Forms);
        Subject.Add('description', 'The Data Exchange message is identified by its message type; it has no subject record.');
        Envelope.Add('subject', Subject);
        Envelope.Add('dataRequired', DataRequired);
        Envelope.Add('version', '1.0');
        Envelope.Add('contentType', 'text/json');
    end;

    /// <summary>Tells whether a message type belongs to the Data Exchange family, including its help type.</summary>
    /// <param name="MessageType">The message type name.</param>
    /// <returns>True for DataExchange.* and Help.DataExchange.Get.</returns>
    procedure IsDataExchangeType(MessageType: Text): Boolean
    begin
        exit(MessageType.StartsWith('DataExchange.') or (MessageType = 'Help.DataExchange.Get'));
    end;

    /// <summary>Builds the request parameters read by one message type.</summary>
    procedure GetParameters(MessageType: Text) Parameters: JsonArray
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        if MessageType = 'Storage.Upload.CommitToStaging' then begin
            Parameters.Add(ContractMgt.Parameter('uploadId', 'string', true, StagingUploadIdLbl));
            Parameters.Add(ContractMgt.Parameter('fileName', 'string', false, StagingFileNameLbl));
            Parameters.Add(ContractMgt.Parameter('contentType', 'string', false, StagingContentTypeLbl));
            exit;
        end;
        if MessageType in ['Storage.Account.List', 'Help.Storage.Get', 'Help.DataExchange.Get', 'DataExchange.Type.List'] then
            exit;

        if MessageType = 'Storage.Attachment.ListForRecord' then begin
            Parameters.Add(ContractMgt.Parameter('tableId', 'integer', false, 'The table of the record, or send tableName.'));
            Parameters.Add(ContractMgt.Parameter('tableName', 'string', false, 'The table name, instead of tableId.'));
            Parameters.Add(ContractMgt.Parameter('recordSystemId', 'string', false, 'The SystemId of the record, or send no.'));
            Parameters.Add(ContractMgt.Parameter('no', 'string', false, 'The No. of a master record with a single code key.'));
            Parameters.Add(ContractMgt.Parameter('kind', 'string', false, CaptureKindParamLbl));
            Parameters.Add(ContractMgt.Parameter('skip', 'integer', false, 'Rows to skip before the page starts. Default 0.'));
            Parameters.Add(ContractMgt.Parameter('take', 'integer', false, 'Rows in the page, 1 to 1000. Default 100.'));
            exit;
        end;

        if MessageType = 'Storage.Attachment.CreateFromStaging' then begin
            Parameters.Add(ContractMgt.Parameter('storageCode', 'string', true, 'The configured storage connection code. Resolve it with Storage.Account.List.'));
            Parameters.Add(ContractMgt.Parameter('stagingId', 'string', true, 'The Foundation staging row id from Storage.Upload.CommitToStaging or Storage.File.CopyToStaging, created by the same user in the same company.'));
            Parameters.Add(ContractMgt.Parameter('target', 'string', false, 'DocumentAttachment (default) or IncomingDocument.'));
            Parameters.Add(ContractMgt.Parameter('tableId', 'integer', false, 'DocumentAttachment target: the table of the record, or send tableName.'));
            Parameters.Add(ContractMgt.Parameter('tableName', 'string', false, 'DocumentAttachment target: the table name, instead of tableId.'));
            Parameters.Add(ContractMgt.Parameter('recordSystemId', 'string', false, 'DocumentAttachment target: the SystemId of the record, or send no.'));
            Parameters.Add(ContractMgt.Parameter('no', 'string', false, 'DocumentAttachment target: the No. of a master record with a single code key.'));
            Parameters.Add(ContractMgt.Parameter('incomingDocumentEntryNo', 'integer', false, 'IncomingDocument target: an existing incoming document; omitted, a new one is created.'));
            Parameters.Add(ContractMgt.Parameter('description', 'string', false, 'IncomingDocument target: description of a new incoming document; defaults to the file name.'));
            Parameters.Add(ContractMgt.Parameter('fileName', 'string', false, 'Optional file name override; defaults to the sanitised file name recorded on the staging row.'));
            Parameters.Add(ContractMgt.Parameter('folderPath', 'string', false, 'Optional storage folder for the file; defaults to the generated attachment path.'));
            Parameters.Add(ContractMgt.Parameter('overwrite', 'boolean', false, StorageOverwriteLbl));
            Parameters.Add(ContractMgt.Parameter('expectedCount', 'integer', false, 'Optional write confirmation. When sent it must be 1, the number of attachments created.'));
            exit;
        end;

        if MessageType = 'Storage.File.CreateFromStaging' then begin
            Parameters.Add(ContractMgt.Parameter('storageCode', 'string', true, 'The configured storage connection code. Resolve it with Storage.Account.List.'));
            Parameters.Add(ContractMgt.Parameter('path', 'string', true, 'The destination file path relative to the connection base path.'));
            Parameters.Add(ContractMgt.Parameter('stagingId', 'string', true, 'The Foundation staging row id from Storage.Upload.CommitToStaging or Storage.File.CopyToStaging, created by the same user in the same company.'));
            Parameters.Add(ContractMgt.Parameter('overwrite', 'boolean', false, StorageOverwriteLbl));
            Parameters.Add(ContractMgt.Parameter('expectedCount', 'integer', false, 'Optional write confirmation. When sent it must be 1, the number of files written.'));
            exit;
        end;

        if MessageType = 'Storage.File.CopyToStaging' then begin
            Parameters.Add(ContractMgt.Parameter('storageCode', 'string', true, 'The configured storage connection code. Resolve it with Storage.Account.List.'));
            Parameters.Add(ContractMgt.Parameter('path', 'string', true, 'The file path relative to the connection base path.'));
            Parameters.Add(ContractMgt.Parameter('contentType', 'string', false, 'Optional MIME type recorded on the staging row; empty when not supplied.'));
            exit;
        end;

        if MessageType in ['Storage.File.Create', 'Storage.Attachment.Offload', 'Storage.Upload.Commit',
            'DataExchange.Definition.Export', 'DataExchange.Export.Run', 'DataExchange.PaymentExport.Run', 'Storage.Upload.CommitToDataExchange'] then
            Parameters.Add(ContractMgt.Parameter('overwrite', 'boolean', false, StorageOverwriteLbl));
        if not (MessageType in ['Storage.Attachment.Restore', 'Storage.Attachment.CreateForRecord', 'Storage.Upload.Append', 'Storage.Upload.Commit', 'Storage.Upload.Abort', 'Storage.Upload.Status', 'DataExchange.Definition.Get', 'DataExchange.Entry.Get', 'DataExchange.Definition.List', 'DataExchange.Entry.List', 'DataExchange.Type.Set', 'DataExchange.Definition.Export', 'DataExchange.Import.Run', 'DataExchange.Export.Run', 'Storage.Upload.Begin', 'Storage.Upload.CommitToRecord',
            'Storage.Upload.CommitToDataExchange', 'DataExchange.Entry.Process', 'DataExchange.Entry.Delete', 'DataExchange.Definition.Delete', 'DataExchange.Definition.Import', 'DataExchange.PaymentExport.Run']) then
            Parameters.Add(ContractMgt.Parameter('storageCode', 'string', true, 'The configured storage connection code. Resolve it with Storage.Account.List.'));
        case MessageType of
            'Storage.File.List':
                begin
                    Parameters.Add(ContractMgt.Parameter('path', 'string', false, 'The directory path relative to the connection base path. Omit for the base path; one level only.'));
                    Parameters.Add(ContractMgt.Parameter('nameFilter', 'string', false, FileListFilterLbl));
                    Parameters.Add(ContractMgt.Parameter('maxEntries', 'integer', false, FileListCapLbl));
                end;
            'Storage.Directory.List':
                Parameters.Add(ContractMgt.Parameter('path', 'string', false, 'The directory path relative to the connection base path.'));
            'Storage.File.Get', 'Storage.File.Delete', 'Storage.File.Exists', 'Storage.Directory.Create', 'Storage.Directory.Delete', 'Storage.Directory.Exists':
                Parameters.Add(ContractMgt.Parameter('path', 'string', true, 'The file or directory path relative to the connection base path.'));
            'Storage.File.Create':
                begin
                    Parameters.Add(ContractMgt.Parameter('path', 'string', true, 'The destination file path relative to the connection base path.'));
                    Parameters.Add(ContractMgt.Parameter('contentBase64', 'string', true, 'The complete file content encoded as base64.'));
                end;
            'Storage.File.Copy', 'Storage.File.Move':
                begin
                    Parameters.Add(ContractMgt.Parameter('sourcePath', 'string', true, 'The source file path relative to the connection base path.'));
                    Parameters.Add(ContractMgt.Parameter('targetPath', 'string', true, 'The destination file path relative to the connection base path.'));
                end;
            'Storage.Attachment.Offload':
                begin
                    Parameters.Add(ContractMgt.Parameter('target', 'string', true, 'The attachment table: IncomingDocument or DocumentAttachment.'));
                    Parameters.Add(ContractMgt.Parameter('systemId', 'string', true, 'The attachment SystemId.'));
                    Parameters.Add(ContractMgt.Parameter('folderPath', 'string', false, 'Optional destination folder.'));
                end;
            'Storage.Attachment.Restore':
                begin
                    Parameters.Add(ContractMgt.Parameter('target', 'string', true, 'The attachment table: IncomingDocument or DocumentAttachment.'));
                    Parameters.Add(ContractMgt.Parameter('systemId', 'string', true, 'The attachment SystemId.'));
                end;
            'Storage.Attachment.CreateLinked':
                begin
                    Parameters.Add(ContractMgt.Parameter('path', 'string', true, 'The file path in storage.'));
                    Parameters.Add(ContractMgt.Parameter('fileName', 'string', true, 'The attachment file name.'));
                    Parameters.Add(ContractMgt.Parameter('incomingDocumentEntryNo', 'integer', false, 'An existing incoming document entry number.'));
                    Parameters.Add(ContractMgt.Parameter('description', 'string', false, 'Description for a new incoming document.'));
                    Parameters.Add(ContractMgt.Parameter('dataExchangeType', 'string', false, DataExchangeTypeParamLbl));
                    Parameters.Add(ContractMgt.Parameter('process', 'boolean', false, ProcessParamLbl));
                    Parameters.Add(ContractMgt.Parameter('vendorNo', 'string', false, VendorNoParamLbl));
                end;
            'Storage.Attachment.CreateForRecord':
                begin
                    Parameters.Add(ContractMgt.Parameter('storageCode', 'string', false, AttachmentStorageLbl));
                    Parameters.Add(ContractMgt.Parameter('sourceTarget', 'string', false, SourceTargetLbl));
                    Parameters.Add(ContractMgt.Parameter('sourceSystemId', 'string', false, SourceSystemIdLbl));
                    Parameters.Add(ContractMgt.Parameter('tableId', 'integer', false, 'The host record table id.'));
                    Parameters.Add(ContractMgt.Parameter('tableName', 'string', false, 'The host record table name.'));
                    Parameters.Add(ContractMgt.Parameter('recordSystemId', 'string', false, 'The host record SystemId.'));
                    Parameters.Add(ContractMgt.Parameter('no', 'string', false, 'The host record primary key.'));
                    Parameters.Add(ContractMgt.Parameter('fileName', 'string', false, 'The attachment file name.'));
                    Parameters.Add(ContractMgt.Parameter('contentBase64', 'string', false, 'Inline file content encoded as base64.'));
                    Parameters.Add(ContractMgt.Parameter('content', 'string', false, 'Accepted alias of contentBase64. Do not send both.'));
                    Parameters.Add(ContractMgt.Parameter('path', 'string', false, 'The source file path in storage.'));
                    AddCaptureParameters(Parameters);
                end;
            'Storage.Upload.Begin':
                begin
                    Parameters.Add(ContractMgt.Parameter('storageCode', 'string', false, UploadStorageLbl));
                    Parameters.Add(ContractMgt.Parameter('fileName', 'string', true, 'The leaf file name.'));
                    Parameters.Add(ContractMgt.Parameter('path', 'string', false, 'The full destination path.'));
                    Parameters.Add(ContractMgt.Parameter('folderPath', 'string', false, 'The destination folder.'));
                    Parameters.Add(ContractMgt.Parameter('declaredSize', 'integer', false, 'The expected total size in bytes, from 0 to 2,147,483,647. A larger value is refused with LimitExceeded.'));
                end;
            'Storage.Upload.Append':
                begin
                    Parameters.Add(ContractMgt.Parameter('uploadId', 'string', true, 'The upload session id.'));
                    Parameters.Add(ContractMgt.Parameter('sequence', 'integer', true, 'The one-based chunk sequence.'));
                    Parameters.Add(ContractMgt.Parameter('contentBase64', 'string', true, 'The chunk content encoded as base64.'));
                end;
            'Storage.Upload.Commit', 'Storage.Upload.Abort', 'Storage.Upload.Status':
                Parameters.Add(ContractMgt.Parameter('uploadId', 'string', true, 'The upload session id.'));
            'Storage.Upload.CommitToRecord':
                begin
                    Parameters.Add(ContractMgt.Parameter('uploadId', 'string', true, 'The upload session id.'));
                    Parameters.Add(ContractMgt.Parameter('target', 'string', false, 'DocumentAttachment or IncomingDocument.'));
                    Parameters.Add(ContractMgt.Parameter('tableId', 'integer', false, UploadTableIdLbl));
                    Parameters.Add(ContractMgt.Parameter('tableName', 'string', false, UploadTableNameLbl));
                    Parameters.Add(ContractMgt.Parameter('description', 'string', false, IncomingDescriptionLbl));
                    Parameters.Add(ContractMgt.Parameter('recordSystemId', 'string', false, UploadRecordIdLbl));
                    Parameters.Add(ContractMgt.Parameter('no', 'string', false, 'The host record primary key.'));
                    Parameters.Add(ContractMgt.Parameter('incomingDocumentEntryNo', 'integer', false, 'An existing incoming document entry number.'));
                    Parameters.Add(ContractMgt.Parameter('fileName', 'string', false, 'An optional replacement file name.'));
                    Parameters.Add(ContractMgt.Parameter('dataExchangeType', 'string', false, DataExchangeTypeParamLbl));
                    Parameters.Add(ContractMgt.Parameter('process', 'boolean', false, ProcessParamLbl));
                    Parameters.Add(ContractMgt.Parameter('vendorNo', 'string', false, VendorNoParamLbl));
                    AddCaptureParameters(Parameters);
                end;
            'DataExchange.Definition.List':
                begin
                    Parameters.Add(ContractMgt.Parameter('type', 'string', false, 'Optional definition type filter.'));
                    Parameters.Add(ContractMgt.Parameter('direction', 'string', false, 'Import or Export.'));
                end;
            'DataExchange.Definition.Delete':
                Parameters.Add(ContractMgt.Parameter('code', 'string', false, 'Ignored: the message type is disabled and deletes nothing. Delete Data Exchange definitions in Business Central.'));
            'DataExchange.Definition.Get':
                Parameters.Add(ContractMgt.Parameter('code', 'string', true, DefinitionCodeLbl));
            'DataExchange.Definition.Export':
                begin
                    Parameters.Add(ContractMgt.Parameter('code', 'string', true, DefinitionCodeLbl));
                    AddDeliveryParameters(Parameters, MessageType = 'DataExchange.Definition.Export');
                end;
            'Storage.Upload.CommitToDataExchange':
                begin
                    Parameters.Add(ContractMgt.Parameter('uploadId', 'string', true, 'The upload session id.'));
                    Parameters.Add(ContractMgt.Parameter('dataExchDefCode', 'string', true, ImportDefinitionLbl));
                    Parameters.Add(ContractMgt.Parameter('process', 'boolean', false, ProcessImportLbl));
                    Parameters.Add(ContractMgt.Parameter('keepFileInStorage', 'boolean', false, KeepFileLbl));
                end;
            'DataExchange.Entry.Process':
                begin
                    Parameters.Add(ContractMgt.Parameter('entryNo', 'integer', true, EntryNoLbl));
                    Parameters.Add(ContractMgt.Parameter('mappingLineDef', 'string', false, MappingLineDefLbl));
                end;
            'DataExchange.Entry.Delete':
                Parameters.Add(ContractMgt.Parameter('entryNo', 'integer', true, EntryNoLbl));
            'DataExchange.Definition.Import':
                begin
                    Parameters.Add(ContractMgt.Parameter('storageCode', 'string', false, ImportStorageLbl));
                    Parameters.Add(ContractMgt.Parameter('path', 'string', false, ImportPathLbl));
                    Parameters.Add(ContractMgt.Parameter('contentBase64', 'string', false, InlineContentLbl));
                    Parameters.Add(ContractMgt.Parameter('uploadId', 'string', false, DefinitionUploadLbl));
                    Parameters.Add(ContractMgt.Parameter('overwrite', 'boolean', false, OverwriteLbl));
                    Parameters.Add(ContractMgt.Parameter('newCode', 'string', false, NewCodeLbl));
                end;
            'DataExchange.PaymentExport.Run':
                begin
                    Parameters.Add(ContractMgt.Parameter('journalTemplate', 'string', true, JournalTemplateLbl));
                    Parameters.Add(ContractMgt.Parameter('journalBatch', 'string', true, JournalBatchLbl));
                    Parameters.Add(ContractMgt.Parameter('fileName', 'string', false, PaymentFileNameLbl));
                    Parameters.Add(ContractMgt.Parameter('reExport', 'boolean', false, PaymentReExportLbl));
                    AddDeliveryParameters(Parameters, MessageType = 'DataExchange.Definition.Export');
                end;
            'DataExchange.Entry.List':
                begin
                    Parameters.Add(ContractMgt.Parameter('dataExchDefCode', 'string', false, 'Optional definition code filter.'));
                    Parameters.Add(ContractMgt.Parameter('dateFrom', 'string', false, 'Inclusive start date or datetime.'));
                    Parameters.Add(ContractMgt.Parameter('dateTo', 'string', false, 'Inclusive end date or datetime.'));
                    Parameters.Add(ContractMgt.Parameter('skip', 'integer', false, SkipDescriptionLbl));
                    Parameters.Add(ContractMgt.Parameter('take', 'integer', false, TakeDescriptionLbl));
                end;
            'DataExchange.Entry.Get':
                begin
                    Parameters.Add(ContractMgt.Parameter('entryNo', 'integer', true, 'The Data Exchange entry number.'));
                    Parameters.Add(ContractMgt.Parameter('includeFields', 'boolean', false, 'Whether to include fields.'));
                    Parameters.Add(ContractMgt.Parameter('includeFileContent', 'boolean', false, 'Whether to include file content.'));
                    Parameters.Add(ContractMgt.Parameter('skip', 'integer', false, SkipDescriptionLbl));
                    Parameters.Add(ContractMgt.Parameter('take', 'integer', false, TakeDescriptionLbl));
                end;
            'DataExchange.Type.Set':
                begin
                    Parameters.Add(ContractMgt.Parameter('code', 'string', true, TypeCodeLbl));
                    Parameters.Add(ContractMgt.Parameter('dataExchDefCode', 'string', true, ImportDefinitionLbl));
                    Parameters.Add(ContractMgt.Parameter('entityType', 'string', false, EntityTypeLbl));
                    Parameters.Add(ContractMgt.Parameter('description', 'string', false, TypeDescriptionLbl));
                end;
            'DataExchange.Import.Run':
                begin
                    Parameters.Add(ContractMgt.Parameter('dataExchDefCode', 'string', true, ImportDefinitionLbl));
                    Parameters.Add(ContractMgt.Parameter('storageCode', 'string', false, 'The storage connection. Required with path; omit for contentBase64 or stagingId. Resolve it with Storage.Account.List.'));
                    Parameters.Add(ContractMgt.Parameter('path', 'string', false, 'The storage path, required with storageCode. The file stays unchanged; omit for contentBase64 or stagingId.'));
                    Parameters.Add(ContractMgt.Parameter('contentBase64', 'string', false, 'Base64 file content, at most 1 MB. Send exactly one source: contentBase64, stagingId, or storageCode with path.'));
                    Parameters.Add(ContractMgt.Parameter('stagingId', 'string', false, 'Foundation Blob Staging id owned by the caller in this company. The definition chooses the parser, regardless of content type. Consumed on successful import, including a processing error; retained on import failure. Omit other sources.'));
                    Parameters.Add(ContractMgt.Parameter('fileName', 'string', false, 'Optional file name stored on the entry. Default: the staging file name, the file name of the path, or the definition code.'));
                    Parameters.Add(ContractMgt.Parameter('process', 'boolean', false, ProcessImportLbl));
                end;
            'DataExchange.Export.Run':
                begin
                    Parameters.Add(ContractMgt.Parameter('dataExchDefCode', 'string', true, ExportDefinitionLbl));
                    Parameters.Add(ContractMgt.Parameter('fileName', 'string', false, ExportFileNameLbl));
                    Parameters.Add(ContractMgt.Parameter('tableId', 'integer', false, ExportTableLbl));
                    Parameters.Add(ContractMgt.Parameter('tableName', 'string', false, 'Accepted table name instead of tableId.'));
                    Parameters.Add(ContractMgt.Parameter('tableView', 'string', false, ExportTableViewLbl));
                    Parameters.Add(ContractMgt.Parameter('recordIds', 'array', false, ExportRecordIdsLbl));
                    Parameters.Add(ContractMgt.Parameter('lineDef', 'string', false, ExportLineDefLbl));
                    Parameters.Add(ContractMgt.Parameter('lineFilters', 'array', false, ExportLineFiltersLbl));
                    AddDeliveryParameters(Parameters, MessageType = 'DataExchange.Definition.Export');
                    Parameters.Add(ContractMgt.Parameter('output', 'string', false, 'Only value: staged (not case-sensitive). The file goes to your own Foundation staging instead of storage or inline, with no size cap of its own; never combined with storageCode, path, folderPath or inline true.'));
                    Parameters.Add(ContractMgt.Parameter('contentType', 'string', false, 'With output staged: the content type of the staged file, at most 100 characters. Default from the file type of the definition: application/xml, application/json, text/csv for Variable Text, otherwise application/octet-stream. Ignored without output.'));
                end;

        end;
        if AcceptsIgnoredExpectedCount(MessageType) then
            Parameters.Add(ContractMgt.Parameter('expectedCount', 'integer', false, CountParameterText(MessageType)));
        AddParameterFacts(Parameters);
    end;

    // Defaults and allowed values the code applies, added to the parameters declared above by name.
    local procedure AddCaptureParameters(var Parameters: JsonArray)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Parameters.Add(ContractMgt.Parameter('kind', 'string', false, 'DocumentAttachment only, optional capture metadata: ' + CaptureKindParamLbl));
        Parameters.Add(ContractMgt.Parameter('capturedAt', 'string', false, 'DocumentAttachment only, optional: when the client captured the file, ISO 8601 (e.g. 2026-12-11T08:30:00Z).'));
        Parameters.Add(ContractMgt.Parameter('caption', 'string', false, 'DocumentAttachment only, optional: a short caption, at most 250 characters.'));
    end;

    local procedure AddCaptureResponseFields(var Fields: JsonArray)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Fields.Add(ContractMgt.ResponseField('kind', 'string', 'The stored kind, empty when not sent. Only when kind, capturedAt or caption was sent.'));
        Fields.Add(ContractMgt.ResponseField('capturedAt', 'string', 'The stored capture time (ISO 8601), null when not sent. Only when kind, capturedAt or caption was sent.'));
        Fields.Add(ContractMgt.ResponseField('caption', 'string', 'The stored caption. Only when kind, capturedAt or caption was sent.'));
    end;

    local procedure AddParameterFacts(var Parameters: JsonArray)
    var
        ParameterToken: JsonToken;
        NameToken: JsonToken;
        RequiredToken: JsonToken;
        NameValue: JsonValue;
        RequiredValue: JsonValue;
        Parameter: JsonObject;
        ParameterName: Text;
        IsRequired: Boolean;
    begin
        foreach ParameterToken in Parameters do begin
            Parameter := ParameterToken.AsObject();
            Parameter.Get('name', NameToken);
            NameValue := NameToken.AsValue();
            ParameterName := NameValue.AsText();
            Parameter.Get('required', RequiredToken);
            RequiredValue := RequiredToken.AsValue();
            IsRequired := RequiredValue.AsBoolean();
            case ParameterName of
                'overwrite', 'process', 'keepFileInStorage', 'includeFileContent', 'inline':
                    Parameter.Add('default', false);
                'includeFields':
                    Parameter.Add('default', true);
                'skip':
                    Parameter.Add('default', 0);
                'take':
                    Parameter.Add('default', 100);
                'target', 'sourceTarget':
                    begin
                        Parameter.Add('allowed', AllowedValues('IncomingDocument', 'DocumentAttachment'));
                        if (ParameterName = 'target') and not IsRequired then
                            Parameter.Add('default', 'DocumentAttachment');
                    end;
                'direction':
                    Parameter.Add('allowed', AllowedValues('Import', 'Export'));
            end;
        end;
    end;

    local procedure AllowedValues(First: Text; Second: Text) Values: JsonArray
    begin
        Values.Add(First);
        Values.Add(Second);
    end;

    local procedure SupportsStorageOverwrite(MessageType: Text): Boolean
    begin
        exit(MessageType in ['Storage.File.Create', 'Storage.Attachment.Offload', 'Storage.Upload.Commit',
            'DataExchange.Definition.Export', 'DataExchange.Export.Run', 'DataExchange.PaymentExport.Run', 'Storage.Upload.CommitToDataExchange']);
    end;

    local procedure AddDeliveryParameters(var Parameters: JsonArray; HeaderOnlyAllowed: Boolean)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        if HeaderOnlyAllowed then
            Parameters.Add(ContractMgt.Parameter('storageCode', 'string', false, DefinitionDeliveryStorageLbl))
        else
            Parameters.Add(ContractMgt.Parameter('storageCode', 'string', false, DeliveryStorageLbl));
        Parameters.Add(ContractMgt.Parameter('path', 'string', false, DeliveryPathLbl));
        Parameters.Add(ContractMgt.Parameter('folderPath', 'string', false, DeliveryFolderLbl));
        Parameters.Add(ContractMgt.Parameter('inline', 'boolean', false, DeliveryInlineLbl));
    end;

    /// <summary>Builds the target chapter for attachment records.</summary>
    procedure GetAttachmentTarget() Target: JsonArray
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Target.Add(ContractMgt.TargetEntry('data.systemId', 'attachment record', 'The attachment table and SystemId identify the attachment.'));
    end;

    /// <summary>Describes the existing record addressed by a shipped Data Exchange operation.</summary>
    /// <param name="MessageType">The registered message type.</param>
    /// <returns>The record address expressed through Foundation target entries.</returns>
    procedure GetDataExchangeTarget(MessageType: Text) Target: JsonArray
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        case MessageType of
            'DataExchange.Type.Set':
                Target.Add(ContractMgt.TargetEntry('data.code', 'Data Exchange Type', TypeCodeLbl));
            'DataExchange.Definition.Export':
                Target.Add(ContractMgt.TargetEntry('data.code', 'Data Exch. Def', DefinitionCodeLbl));
            'DataExchange.Import.Run', 'DataExchange.Export.Run':
                Target.Add(ContractMgt.TargetEntry('data.dataExchDefCode', 'Data Exch. Def', DefinitionCodeLbl));
            'DataExchange.Entry.Process', 'DataExchange.Entry.Delete':
                Target.Add(ContractMgt.TargetEntry('data.entryNo', 'Data Exch.', EntryNoLbl));
            'DataExchange.PaymentExport.Run':
                Target.Add(ContractMgt.TargetEntry('data.journalTemplate + data.journalBatch', 'Gen. Journal Batch', JournalBatchLbl));
        end;
    end;

    /// <summary>Builds the success response fields for one message type.</summary>
    procedure GetResponse(MessageType: Text) Response: JsonObject
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Fields: JsonArray;
    begin
        Response.Add('contentType', 'text/json');
        Response.Add('description', SuccessEnvelopeLbl);
        Response.Add('status', 'Success');
        Response.Add('payloadPath', 'data');
        case MessageType of
            'Storage.Upload.CommitToStaging':
                begin
                    Fields.Add(ContractMgt.ResponseField('stagingId', 'string', StagingIdLbl));
                    Fields.Add(ContractMgt.ResponseField('size', 'integer', DeliveredLengthLbl));
                    Fields.Add(ContractMgt.ResponseField('fileName', 'string', UploadFileNameLbl));
                    Fields.Add(ContractMgt.ResponseField('nextStep', 'string', StagingHandoffDescriptionLbl));
                end;
            'Help.Storage.Get':
                begin
                    Fields.Add(ContractMgt.ResponseField('format', 'string', 'Always markdown.'));
                    Fields.Add(ContractMgt.ResponseField('markdown', 'string', 'The storage connector overview and message type guidance.'));
                end;
            'Help.DataExchange.Get':
                begin
                    Fields.Add(ContractMgt.ResponseField('format', 'string', 'Always markdown.'));
                    Fields.Add(ContractMgt.ResponseField('markdown', 'string', 'The Data Exchange discovery overview and workflow guidance.'));
                end;
            'Storage.Account.List':
                Fields.Add(WithChildren(ContractMgt.ResponseField('accounts', 'array', 'Configured storage connections without secrets. Each description is the text stored on the connection, returned unchanged in every language, including app-seeded values; it is not translated.'),
                    'code:string:The storageCode to send with the other storage calls.|description:string:The stored description of the connection.|connector:string:The name of the Business Central external file storage connector.|basePath:string:The folder every relative path starts in.|enabled:boolean:Whether calls may use the connection.'));
            'Storage.File.List':
                begin
                    Fields.Add(ContractMgt.ResponseField('path', 'string', 'The requested directory relative to the base path; empty at the root.'));
                    Fields.Add(WithChildren(ContractMgt.ResponseField('entries', 'array', FileListCapLbl),
                        'name:string:The leaf file name.|type:string:File.|parentDirectory:string:The relative parent directory.|path:string:The relative path usable unchanged with Get, Import, CopyToStaging and Delete.'));
                    Fields.Add(ContractMgt.ResponseField('truncated', 'boolean', FileListTruncatedLbl));
                end;
            'Storage.Directory.List':
                begin
                    Fields.Add(ContractMgt.ResponseField('path', 'string', 'The requested directory path.'));
                    Fields.Add(WithChildren(ContractMgt.ResponseField('entries', 'array', 'The files or directories found at the path.'),
                        'name:string:The file or directory name.|type:string:File or Directory.|parentDirectory:string:The directory relative to the storage connection base path; empty for the connection root. Provider account paths are never returned.'));
                end;
            'Storage.File.Get':
                begin
                    Fields.Add(ContractMgt.ResponseField('path', 'string', 'The downloaded file path.'));
                    Fields.Add(ContractMgt.ResponseField('contentLength', 'integer', DeliveredLengthLbl));
                    Fields.Add(ContractMgt.ResponseField('contentBase64', 'string', 'The file content encoded as base64.'));
                end;
            'Storage.Attachment.CreateFromStaging':
                begin
                    Fields.Add(ContractMgt.ResponseField('target', 'string', 'DocumentAttachment or IncomingDocument.'));
                    Fields.Add(ContractMgt.ResponseField('incomingDocumentEntryNo', 'integer', 'The Incoming Document the attachment belongs to. Only for IncomingDocument.'));
                    Fields.Add(ContractMgt.ResponseField('tableId', 'integer', 'The host record table ID. Only for DocumentAttachment.'));
                    Fields.Add(ContractMgt.ResponseField('no', 'string', 'The host record number. Only for DocumentAttachment.'));
                    Fields.Add(ContractMgt.ResponseField('documentType', 'string', 'The Document Attachment document type name. Only for DocumentAttachment.'));
                    Fields.Add(ContractMgt.ResponseField('lineNo', 'integer', 'The host record line number for DocumentAttachment; the Incoming Document attachment line number for IncomingDocument.'));
                    Fields.Add(ContractMgt.ResponseField('attachmentId', 'integer', 'The Document Attachment ID. Only for DocumentAttachment.'));
                    Fields.Add(ContractMgt.ResponseField('systemId', 'string', 'SystemId of the new attachment row.'));
                    Fields.Add(ContractMgt.ResponseField('fileName', 'string', 'The attachment file name.'));
                    Fields.Add(ContractMgt.ResponseField('contentLength', 'integer', 'The stored content size in bytes.'));
                    Fields.Add(ContractMgt.ResponseField('offloaded', 'boolean', 'Always true: the content is in external storage.'));
                    Fields.Add(ContractMgt.ResponseField('storageCode', 'string', 'The storage connection holding the content.'));
                    Fields.Add(ContractMgt.ResponseField('path', 'string', 'The storage path of the content.'));
                    Fields.Add(ContractMgt.ResponseField('stagingId', 'string', 'The consumed staging row id; it no longer exists.'));
                end;
            'Storage.File.CreateFromStaging':
                begin
                    Fields.Add(ContractMgt.ResponseField('path', 'string', 'The written file path.'));
                    Fields.Add(ContractMgt.ResponseField('contentLength', 'integer', 'The written content size in bytes.'));
                    Fields.Add(ContractMgt.ResponseField('stagingId', 'string', 'The consumed staging row id; it no longer exists.'));
                    Fields.Add(ContractMgt.ResponseField('overwritten', 'boolean', 'True when an existing unlinked file was replaced because overwrite was true.'));
                end;
            'Storage.File.CopyToStaging':
                begin
                    Fields.Add(ContractMgt.ResponseField('stagingId', 'string', 'Foundation staging row id without braces. Pass it to a consuming message type as the same user in the same company.'));
                    Fields.Add(ContractMgt.ResponseField('size', 'integer', 'The staged content size in bytes.'));
                    Fields.Add(ContractMgt.ResponseField('contentType', 'string', 'The MIME type recorded on the staging row; empty when none was supplied.'));
                    Fields.Add(ContractMgt.ResponseField('fileName', 'string', 'The leaf file name of the storage file.'));
                    Fields.Add(ContractMgt.ResponseField('nextStep', 'string', 'Names the message types that consume the stagingId.'));
                end;
            'Storage.File.Exists', 'Storage.Directory.Exists':
                begin
                    Fields.Add(ContractMgt.ResponseField('path', 'string', 'The checked path.'));
                    Fields.Add(ContractMgt.ResponseField('exists', 'boolean', 'Whether the path exists.'));
                end;
            'Storage.File.Copy', 'Storage.File.Move':
                begin
                    Fields.Add(ContractMgt.ResponseField('sourcePath', 'string', SourcePathLbl));
                    Fields.Add(ContractMgt.ResponseField('targetPath', 'string', TargetPathLbl));
                    if MessageType = 'Storage.File.Move' then
                        Fields.Add(ContractMgt.ResponseField('eventError', 'string', 'Optional: the error from a failed isolated File Arrived listener. The file move succeeded; listener writes were rolled back and the event is not reported again.'));
                end;
            'Storage.File.Create':
                begin
                    Fields.Add(ContractMgt.ResponseField('path', 'string', CreatedPathLbl));
                    Fields.Add(ContractMgt.ResponseField('contentLength', 'integer', DeliveredLengthLbl));
                end;
            'Storage.File.Delete', 'Storage.Directory.Create', 'Storage.Directory.Delete':
                Fields.Add(ContractMgt.ResponseField('path', 'string', 'The affected path.'));
            'Storage.Attachment.Offload':
                begin
                    Fields.Add(ContractMgt.ResponseField('target', 'string', 'The attachment table.'));
                    Fields.Add(ContractMgt.ResponseField('systemId', 'string', 'The attachment SystemId.'));
                    Fields.Add(ContractMgt.ResponseField('storageCode', 'string', 'The storage connection that now holds the file.'));
                    Fields.Add(ContractMgt.ResponseField('path', 'string', 'The storage path.'));
                    Fields.Add(ContractMgt.ResponseField('contentLength', 'integer', DeliveredLengthLbl));
                end;
            'Storage.Attachment.Restore':
                begin
                    Fields.Add(ContractMgt.ResponseField('target', 'string', 'The attachment table.'));
                    Fields.Add(ContractMgt.ResponseField('systemId', 'string', 'The attachment SystemId.'));
                    Fields.Add(ContractMgt.ResponseField('contentLength', 'integer', DeliveredLengthLbl));
                end;
            'Storage.Attachment.ListForRecord':
                begin
                    Fields.Add(WithChildren(ContractMgt.ResponseField('attachments', 'array', 'The page of document attachments of the record, newest first (capturedAt, else the time the attachment was created).'),
                        'attachmentId:integer:The Document Attachment ID.|systemId:string:The attachment SystemId.|fileName:string:The file name with extension.|kind:string:photo, signature, document or voiceNote; empty when no kind was stored.|sizeBytes:integer:The content length in bytes; null when it cannot be read.|capturedAt:string:The stored capture time (ISO 8601) or null.|capturedById:string:The user security id of the sender (or of the creator when no metadata was stored).|capturedBy:string:The user name; empty when User cannot be read or the user no longer exists.|caption:string:The stored caption.|offloaded:boolean:True when the content is kept in external storage.'));
                    Fields.Add(ContractMgt.ResponseField('noOfRecords', 'integer', 'The number of matching attachments before paging.'));
                    Fields.Add(ContractMgt.ResponseField('summary', 'string', 'One sentence describing the page.'));
                    Fields.Add(ContractMgt.ResponseField('nextSteps', 'array', 'Follow-up hints: Storage.File.Get for offloaded rows, and the next skip when more rows exist.'));
                end;
            'Storage.Attachment.CreateLinked', 'Storage.Attachment.CreateForRecord', 'Storage.Upload.CommitToRecord':
                begin
                    if MessageType = 'Storage.Attachment.CreateForRecord' then
                        Fields.Add(ContractMgt.ResponseField('target', 'string', 'Always DocumentAttachment.'))
                    else
                        Fields.Add(ContractMgt.ResponseField('target', 'string', 'IncomingDocument or DocumentAttachment, the table the attachment was created in.'));
                    if MessageType = 'Storage.Attachment.CreateLinked' then
                        Fields.Add(ContractMgt.ResponseField('incomingDocumentEntryNo', 'integer', 'The Incoming Document the attachment belongs to.'));
                    if MessageType = 'Storage.Upload.CommitToRecord' then
                        Fields.Add(ContractMgt.ResponseField('incomingDocumentEntryNo', 'integer', 'The Incoming Document the attachment belongs to. Only for target IncomingDocument.'));
                    if MessageType in ['Storage.Attachment.CreateForRecord', 'Storage.Upload.CommitToRecord'] then begin
                        Fields.Add(ContractMgt.ResponseField('tableId', 'integer', 'The table of the host record. Only for DocumentAttachment.'));
                        Fields.Add(ContractMgt.ResponseField('no', 'string', 'The primary key of the host record as the attachment stores it. Only for DocumentAttachment.'));
                        Fields.Add(ContractMgt.ResponseField('documentType', 'string', DocumentTypeNameLbl));
                        Fields.Add(ContractMgt.ResponseField('attachmentId', 'integer', 'The Document Attachment ID. Only for DocumentAttachment.'));
                    end;
                    Fields.Add(ContractMgt.ResponseField('lineNo', 'integer', 'The line number of the host record, or of the attachment line of the Incoming Document.'));
                    Fields.Add(ContractMgt.ResponseField('systemId', 'string', 'The new attachment SystemId.'));
                    if MessageType = 'Storage.Attachment.CreateLinked' then begin
                        Fields.Add(ContractMgt.ResponseField('storageCode', 'string', 'The storage connection that holds the linked file.'));
                        Fields.Add(ContractMgt.ResponseField('path', 'string', 'The storage path of the linked file.'));
                    end;
                    Fields.Add(ContractMgt.ResponseField('fileName', 'string', 'The final attachment file name.'));
                    Fields.Add(ContractMgt.ResponseField('contentLength', 'integer', DeliveredLengthLbl));
                    if MessageType in ['Storage.Attachment.CreateForRecord', 'Storage.Upload.CommitToRecord'] then
                        Fields.Add(ContractMgt.ResponseField('offloaded', 'boolean', 'True when the content stays in storage and the attachment only links to it.'));
                    if MessageType in ['Storage.Attachment.CreateForRecord', 'Storage.Upload.CommitToRecord'] then
                        AddCaptureResponseFields(Fields);
                    if MessageType = 'Storage.Attachment.CreateForRecord' then begin
                        Fields.Add(ContractMgt.ResponseField('storageCode', 'string', 'The storage connection of the source file. Only when the content came from a stored file.'));
                        Fields.Add(ContractMgt.ResponseField('path', 'string', 'The storage path of the source file. Only when the content came from a stored file.'));
                    end;
                    if MessageType in ['Storage.Attachment.CreateLinked', 'Storage.Upload.CommitToRecord'] then begin
                        Fields.Add(ContractMgt.ResponseField('requestedDataExchangeType', 'string', 'The Data Exchange Type code sent in the request. Omitted when the request had none.'));
                        Fields.Add(ContractMgt.ResponseField('appliedDataExchangeType', 'string', 'The Data Exchange Type the incoming document actually has and was processed with. Business Central can replace the requested type with a better match when the attachment is added.'));
                        Fields.Add(ContractMgt.ResponseField('dataExchangeType', 'string', DataExchangeTypeResponseLbl));
                        Fields.Add(ContractMgt.ResponseField('processed', 'boolean', ProcessedResponseLbl));
                        Fields.Add(WithChildren(ContractMgt.ResponseField('createdDocument', 'object', CreatedDocumentResponseLbl),
                            'type:string:The type of the created document.|no:string:The number of the created document.|systemId:string:The SystemId of the created document.'));
                        Fields.Add(WithChildren(ContractMgt.ResponseField('processErrors', 'array', ProcessErrorsResponseLbl),
                            'code:string:The error code.|message:string:The error text.|nextStep:string:What to do about it.'));
                        Fields.Add(ContractMgt.ResponseField('incomingDocumentStatus', 'string', IncomingStatusResponseLbl));
                    end;
                end;
            'Storage.Upload.Begin':
                begin
                    Fields.Add(ContractMgt.ResponseField('uploadId', 'string', 'The upload session id.'));
                    Fields.Add(ContractMgt.ResponseField('storageCode', 'string', UploadResponseStorageLbl));
                    Fields.Add(ContractMgt.ResponseField('chunkSizeHint', 'integer', ChunkSizeLbl));
                    Fields.Add(ContractMgt.ResponseField('path', 'string', 'The destination path.'));
                    Fields.Add(ContractMgt.ResponseField('maxChunkBytes', 'integer', 'The maximum raw chunk size.'));
                end;
            'Storage.Upload.Append':
                begin
                    Fields.Add(ContractMgt.ResponseField('uploadId', 'string', 'The upload session id.'));
                    Fields.Add(ContractMgt.ResponseField('sequence', 'integer', 'The accepted chunk sequence.'));
                    Fields.Add(ContractMgt.ResponseField('received', 'integer', 'Bytes accumulated so far.'));
                    Fields.Add(ContractMgt.ResponseField('chunkCount', 'integer', 'Chunks stored so far.'));
                end;
            'Storage.Upload.Commit':
                begin
                    Fields.Add(ContractMgt.ResponseField('uploadId', 'string', 'The committed upload session id.'));
                    Fields.Add(ContractMgt.ResponseField('storageCode', 'string', 'The storage connection.'));
                    Fields.Add(ContractMgt.ResponseField('path', 'string', 'The committed file path.'));
                    Fields.Add(ContractMgt.ResponseField('contentLength', 'integer', DeliveredLengthLbl));
                end;
            'Storage.Upload.Abort':
                begin
                    Fields.Add(ContractMgt.ResponseField('uploadId', 'string', 'The aborted upload session id.'));
                    Fields.Add(ContractMgt.ResponseField('status', 'string', 'The resulting status.'));
                end;
            'Storage.Upload.Status':
                begin
                    Fields.Add(ContractMgt.ResponseField('uploadId', 'string', 'The upload session id.'));
                    Fields.Add(ContractMgt.ResponseField('storageCode', 'string', UploadResponseStorageLbl));
                    Fields.Add(ContractMgt.ResponseField('fileName', 'string', UploadFileNameLbl));
                    Fields.Add(ContractMgt.ResponseField('path', 'string', UploadPathLbl));
                    Fields.Add(ContractMgt.ResponseField('declaredSize', 'integer', DeclaredSizeLbl));
                    Fields.Add(ContractMgt.ResponseField('status', 'string', 'The upload state.'));
                    Fields.Add(ContractMgt.ResponseField('received', 'integer', 'Bytes accumulated so far.'));
                    Fields.Add(ContractMgt.ResponseField('chunkCount', 'integer', 'Chunks stored so far.'));
                end;
            'DataExchange.Type.Set':
                begin
                    Fields.Add(ContractMgt.ResponseField('entityType', 'string', EntityResponseLbl));
                    Fields.Add(ContractMgt.ResponseField('code', 'string', TypeCodeLbl));
                    Fields.Add(ContractMgt.ResponseField('dataExchDefCode', 'string', ImportDefinitionLbl));
                end;
            'DataExchange.Definition.Export':
                begin
                    Fields.Add(ContractMgt.ResponseField('code', 'string', DefinitionCodeLbl));
                    Fields.Add(ContractMgt.ResponseField('name', 'string', DefinitionNameLbl));
                    Fields.Add(ContractMgt.ResponseField('type', 'string', DefinitionTypeLbl));
                    AddDeliveryFields(Fields, MessageType = 'DataExchange.Definition.Export');
                end;
            'DataExchange.Import.Run', 'DataExchange.Export.Run', 'Storage.Upload.CommitToDataExchange':
                begin
                    if MessageType = 'Storage.Upload.CommitToDataExchange' then
                        Fields.Add(ContractMgt.ResponseField('uploadId', 'string', 'The committed upload session id.'));
                    if MessageType = 'DataExchange.Import.Run' then begin
                        Fields.Add(ContractMgt.ResponseField('stagingId', 'string', 'The consumed staging id; present only for a successful staging import.'));
                        Fields.Add(ContractMgt.ResponseField('stagingConsumed', 'boolean', 'True after a successful staging import, including when processResult reports errors. Omitted for inline and storage imports.'));
                    end;
                    Fields.Add(ContractMgt.ResponseField('entryNo', 'integer', CreatedEntryLbl));
                    Fields.Add(ContractMgt.ResponseField('dataExchDefCode', 'string', DefinitionCodeLbl));
                    Fields.Add(ContractMgt.ResponseField('fileName', 'string', 'The file name stored on the entry.'));
                    if MessageType = 'DataExchange.Export.Run' then begin
                        Fields.Add(ContractMgt.ResponseField('recordCount', 'integer', 'Number of exported source records.'));
                        AddDeliveryFields(Fields, MessageType = 'DataExchange.Definition.Export');
                        Fields.Add(ContractMgt.ResponseField('staged', 'boolean', 'output staged: true.'));
                        Fields.Add(ContractMgt.ResponseField('stagingId', 'string', 'output staged: the staging row of the file, for the next call by the same user in the same company.'));
                        Fields.Add(ContractMgt.ResponseField('contentType', 'string', 'output staged: the stored content type.'));
                        Fields.Add(ContractMgt.ResponseField('byteSize', 'integer', 'output staged: the size of the staged file in bytes.'));
                    end else begin
                        Fields.Add(ContractMgt.ResponseField('lineCount', 'integer', ImportResultLbl));
                        Fields.Add(ContractMgt.ResponseField('fieldCount', 'integer', ImportResultLbl));
                        Fields.Add(ContractMgt.ResponseField('storageCode', 'string', 'The storage connection of the file, when it came from or went to storage.'));
                        Fields.Add(ContractMgt.ResponseField('path', 'string', 'The storage path of the file, when it came from or went to storage.'));
                        Fields.Add(ContractMgt.ResponseField('processed', 'boolean', 'True when the mappings ran without an error.'));
                        Fields.Add(WithChildren(ContractMgt.ResponseField('processResult', 'object', ProcessResultLbl),
                        'processed:boolean:True when the mappings ran without an error.|targets:array:' + TargetsLbl + '|warnings:array:' + ProcessWarningsLbl + '|errors:array:Entries with code, error and nextStep when the mappings failed; the entry stays.'));
                    end;
                end;
            'DataExchange.Entry.Process':
                begin
                    Fields.Add(ContractMgt.ResponseField('entryNo', 'integer', EntryNoLbl));
                    Fields.Add(ContractMgt.ResponseField('dataExchDefCode', 'string', DefinitionCodeLbl));
                    Fields.Add(ContractMgt.ResponseField('mappingLineDef', 'string', 'The line definition that was processed alone. Only when mappingLineDef was sent.'));
                    Fields.Add(ContractMgt.ResponseField('processed', 'boolean', 'True when the mappings ran.'));
                    Fields.Add(WithChildren(ContractMgt.ResponseField('targets', 'array', TargetsLbl),
                        'tableId:integer:The target table number.|tableName:string:The target table name.|recordsInserted:integer:Records the run inserted.|recordsModified:integer:Records the run modified.|recordIds:array:SystemIds of the touched records, at most 100.'));
                    Fields.Add(WithChildren(ContractMgt.ResponseField('warnings', 'array', ProcessWarningsLbl),
                        'code:string:NoMappingCodeunit or RecordIdsCapped.|message:string:The warning text.'));
                end;
            'DataExchange.Entry.Delete':
                begin
                    Fields.Add(ContractMgt.ResponseField('entryNo', 'integer', EntryNoLbl));
                    Fields.Add(ContractMgt.ResponseField('dataExchDefCode', 'string', DefinitionCodeLbl));
                    Fields.Add(ContractMgt.ResponseField('deletedFieldCount', 'integer', 'Number of parsed fields deleted with the entry.'));
                end;
            'DataExchange.Definition.Import':
                begin
                    Fields.Add(ContractMgt.ResponseField('codes', 'array', 'The installed definition codes.'));
                    Fields.Add(ContractMgt.ResponseField('lineDefs', 'integer', 'Number of line definitions installed.'));
                    Fields.Add(ContractMgt.ResponseField('mappings', 'integer', 'Number of mappings installed.'));
                    Fields.Add(ContractMgt.ResponseField('overwritten', 'array', 'Codes of existing definitions that were replaced.'));
                end;
            'DataExchange.PaymentExport.Run':
                begin
                    Fields.Add(ContractMgt.ResponseField('journalTemplate', 'string', JournalTemplateLbl));
                    Fields.Add(ContractMgt.ResponseField('journalBatch', 'string', JournalBatchLbl));
                    Fields.Add(ContractMgt.ResponseField('bankAccountNo', 'string', 'The balancing bank account whose export format was used.'));
                    Fields.Add(ContractMgt.ResponseField('paymentExportFormat', 'string', 'The Bank Export/Import Setup code used.'));
                    Fields.Add(ContractMgt.ResponseField('lineCount', 'integer', 'Number of lines in the batch.'));
                    Fields.Add(ContractMgt.ResponseField('exportedLineCount', 'integer', 'Number of lines marked Exported to Payment File.'));
                    Fields.Add(ContractMgt.ResponseField('creditTransferRegisterNo', 'integer', 'The credit transfer register that keeps the file.'));
                    Fields.Add(ContractMgt.ResponseField('entryNo', 'integer', 'The Data Exch. entry, for a Data Exchange payment export format.'));
                    Fields.Add(ContractMgt.ResponseField('fileName', 'string', 'The payment file name.'));
                    AddDeliveryFields(Fields, MessageType = 'DataExchange.Definition.Export');
                end;
            'DataExchange.Type.List':
                begin
                    Fields.Add(ContractMgt.ResponseField('count', 'integer', MatchingCountLbl));
                    Fields.Add(WithChildren(ContractMgt.ResponseField('types', 'array', MatchingTypesLbl),
                        'code:string:The Data Exchange Type code.|description:string:The type description.|dataExchDefCode:string:The linked definition code.|userFeedbackCodeunit:string:The definition user feedback codeunit name, empty when none.|validationCodeunit:string:The definition validation codeunit name, empty when none.|dataHandlingCodeunit:string:The definition data handling codeunit name, empty when none.|type:string:The definition type, empty when the definition does not exist.|entityType:string:The entity type the Data Exchange Type applies to, as the stable English name Invoice or Credit Memo accepted by DataExchange.Type.Set.'));
                end;
            'DataExchange.Definition.List':
                begin
                    Fields.Add(ContractMgt.ResponseField('count', 'integer', 'Number of matching definitions.'));
                    Fields.Add(WithChildren(ContractMgt.ResponseField('definitions', 'array', 'Matching definitions.'), DefinitionRowSpec()));
                end;
            'DataExchange.Definition.Get':
                begin
                    AddSpecFields(Fields, DefinitionRowSpec());
                    Fields.Add(WithChildren(ContractMgt.ResponseField('lineDefs', 'array', 'Line definitions.'),
                        'code:string:The line definition code.|name:string:The line definition name.|columnCount:integer:Number of columns.|dataLineTag:string:The data line tag.|namespace:string:The XML namespace.|parentCode:string:The line definition of the header that these lines are linked to, empty when none.'));
                    Fields.Add(WithChildren(ContractMgt.ResponseField('columnDefs', 'array', 'Column definitions.'),
                        'lineDef:string:The line definition code.|columnNo:integer:The column number.|name:string:The column name.|dataType:string:The data type name.|dataFormat:string:The data format.|dataFormattingCulture:string:The formatting culture.|path:string:The XML path.|negativeSign:string:The negative sign identifier.|constant:string:The constant value.'));
                    Fields.Add(WithChildren(ContractMgt.ResponseField('mappings', 'array', 'Field mappings.'),
                        'lineDef:string:The line definition code.|tableId:integer:The target table number.|tableName:string:The target table name.|mappingCodeunit:string:The mapping codeunit name, empty when none.|preMappingCodeunit:string:The pre-mapping codeunit name, empty when none.|postMappingCodeunit:string:The post-mapping codeunit name, empty when none.|dataExchNoFieldId:integer:The field that holds the entry number.|useAsIntermediateTable:boolean:Whether the table is an intermediate table.|fieldMappings:array:One object per mapped field with columnNo, fieldId, fieldName, optional, multiplier, overwriteValue, transformationRule, targetTableId and targetFieldId. The last two link an exported line to the key field of its header (parentCode); 0 when unset.'));
                end;
            'DataExchange.Entry.List':
                begin
                    Fields.Add(ContractMgt.ResponseField('skip', 'integer', PagingSkipLbl));
                    Fields.Add(ContractMgt.ResponseField('take', 'integer', PagingTakeLbl));
                    Fields.Add(ContractMgt.ResponseField('count', 'integer', 'Number of matching entries before paging.'));
                    Fields.Add(WithChildren(ContractMgt.ResponseField('entries', 'array', 'The requested page of matching entries.'), EntryRowSpec()));
                end;
            'DataExchange.Entry.Get':
                begin
                    Fields.Add(ContractMgt.ResponseField('skip', 'integer', PagingSkipLbl));
                    Fields.Add(ContractMgt.ResponseField('take', 'integer', PagingTakeLbl));
                    AddSpecFields(Fields, EntryRowSpec());
                    Fields.Add(WithChildren(ContractMgt.ResponseField('fields', 'array', 'Paged entry fields. Only when includeFields is true, which is the default.'),
                        'lineNo:integer:The parsed line number.|columnNo:integer:The column number.|columnName:string:The column name from the definition, empty when the column is not defined.|value:string:The parsed value.|dataExchLineDefCode:string:The line definition code.'));
                    Fields.Add(ContractMgt.ResponseField('contentLength', 'integer', 'The file size in bytes. Only when includeFileContent is true.'));
                    Fields.Add(ContractMgt.ResponseField('contentBase64', 'string', 'The file content as base64. Only when includeFileContent is true.'));
                end;
        end;
        Response.Add('fields', Fields);
    end;

    local procedure WithChildren(Field: JsonObject; Spec: Text) Result: JsonObject
    var
        Children: JsonArray;
    begin
        AddSpecFields(Children, Spec);
        Field.Add('children', Children);
        Result := Field;
    end;

    // A spec is name:type:description entries joined by a vertical bar; the description is the rest after the second colon.
    local procedure AddSpecFields(var Fields: JsonArray; Spec: Text)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Entry: Text;
        FirstColon: Integer;
        SecondColon: Integer;
    begin
        foreach Entry in Spec.Split('|') do begin
            FirstColon := StrPos(Entry, ':');
            SecondColon := StrPos(CopyStr(Entry, FirstColon + 1), ':') + FirstColon;
            Fields.Add(ContractMgt.ResponseField(CopyStr(Entry, 1, FirstColon - 1), CopyStr(Entry, FirstColon + 1, SecondColon - FirstColon - 1), CopyStr(Entry, SecondColon + 1)));
        end;
    end;

    local procedure DefinitionRowSpec(): Text
    begin
        exit('code:string:The definition code.|name:string:The definition name.|type:string:The definition type name.|fileType:string:The file type name.|readingWritingCodeunit:string:The reading and writing codeunit name, empty when none.|readingWritingXmlPort:string:The reading and writing XMLport name, empty when none.|extDataHandlingCodeunit:string:The external data handling codeunit name, empty when none.|lineDefCount:integer:Number of line definitions.|mappingCount:integer:Number of mappings.|usedByDataExchangeTypes:array:Codes of the Data Exchange Types that use the definition.');
    end;

    local procedure EntryRowSpec(): Text
    begin
        exit('entryNo:integer:The entry number.|dataExchDefCode:string:The definition code.|dataExchLineDefCode:string:The line definition code.|fileName:string:The file name stored on the entry.|createdAt:string:When the entry was created, ISO 8601 invariant, empty when unknown.|hasFileContent:boolean:Whether the entry holds its file.|fieldCount:integer:Number of parsed fields.|incomingEntryNo:integer:The Incoming Document entry number, 0 when none.|relatedRecord:string:The related record as Business Central formats it, empty when none.');
    end;

    local procedure AddDeliveryFields(var Fields: JsonArray; HeaderOnlyAllowed: Boolean)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        if HeaderOnlyAllowed then
            Fields.Add(ContractMgt.ResponseField('storageCode', 'string', DefinitionDeliveredStorageLbl))
        else
            Fields.Add(ContractMgt.ResponseField('storageCode', 'string', DeliveryStorageLbl));
        Fields.Add(ContractMgt.ResponseField('path', 'string', DeliveredPathLbl));
        Fields.Add(ContractMgt.ResponseField('contentLength', 'integer', DeliveredLengthLbl));
        Fields.Add(ContractMgt.ResponseField('contentBase64', 'string', DeliveredContentLbl));
    end;

    /// <summary>Builds the known errors returned by one message type.</summary>
    procedure GetErrors(MessageType: Text) Errors: JsonArray
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        MissingPathLbl: Label 'A missing storage file or folder returns RecordNotFound on path or sourcePath, using the path exactly as sent without account, container or base-path details.', Locked = true;
        MissingPathNextLbl: Label 'Use Storage.File.List or Storage.File.Exists to check the path, then retry.', Locked = true;
        ProviderFailureLbl: Label 'Other storage provider failures return BusinessCentralError with localized text and no provider URL.', Locked = true;
        ProviderNextLbl: Label 'Check the storage connection and provider permissions, then retry.', Locked = true;
        ProcessFailureLbl: Label 'With process true, a retained incoming document can report processed false. processErrors contains code, message and nextStep; incomingDocumentStatus reports its current status.', Locked = true;
        ProcessNextLbl: Label 'Inspect Incoming.Document.Get, correct the definition or source file, then retry Incoming.Document.Process.', Locked = true;
        ImportFormatLbl: Label 'The file cannot be read in the definition file type. The refusal identifies contentBase64, stagingId, path or uploadId and reports only the file name or size, never its content.', Locked = true;
        ImportFormatNextLbl: Label 'Supply the required XML, CSV or fixed width file and retry. Inspect the definition with DataExchange.Definition.Get; use DataExchange.Definition.Export for the definition XML format.', Locked = true;
        ImportBoundaryLbl: Label 'Business Central errors caught while reading the source before writes include parameter and nextStep. Unexpected reader or database errors after writes retain the Foundation BusinessCentralError response; the failed import is rolled back with no entry.', Locked = true;
        SetupPermissionLbl: Label 'The caller cannot read Storage Setup ori. Upload.Begin checks this only when storageCode is given.', Locked = true;
        RestorePermissionLbl: Label 'The caller cannot read Storage Setup ori or cannot write Storage Attachment Link ori.', Locked = true;
        ListPermissionLbl: Label 'The caller cannot read a table used by this list. Definition.List reads Data Exch. Def, Data Exch. Line Def, Data Exch. Mapping and Data Exchange Type; Type.List reads Data Exchange Type and Data Exch. Def; Entry.List reads Data Exch. and Data Exch. Field.', Locked = true;
        PermissionNextLbl: Label 'Ask an administrator for the missing read or write permission on the table named in the refusal.', Locked = true;
        ImportBoundaryNextLbl: Label 'Check the source and definition before retrying. Post-write errors may lack parameter and nextStep until Foundation supports rollback-safe error context.', Locked = true;
    begin
        if MessageType in ['Storage.Account.List', 'Storage.Attachment.CreateFromStaging',
            'Storage.Directory.Create', 'Storage.Directory.Delete', 'Storage.Directory.Exists', 'Storage.Directory.List',
            'Storage.File.Copy', 'Storage.File.CopyToStaging', 'Storage.File.Create', 'Storage.File.CreateFromStaging', 'Storage.File.Delete', 'Storage.File.Exists', 'Storage.File.Get', 'Storage.File.List',
            'Storage.Upload.Begin', 'Storage.Upload.Commit'] then
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, SetupPermissionLbl, PermissionNextLbl));
        if MessageType = 'Storage.Attachment.Restore' then
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, RestorePermissionLbl, PermissionNextLbl));
        if MessageType in ['DataExchange.Definition.List', 'DataExchange.Type.List', 'DataExchange.Entry.List'] then
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, ListPermissionLbl, PermissionNextLbl));
        if MessageType in ['DataExchange.Import.Run', 'Storage.Upload.CommitToDataExchange'] then
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, ProcessTransactionLbl, ProcessTransactionLbl));
        if MessageType = 'DataExchange.Definition.Delete' then begin
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, DefinitionDeleteDisabledLbl, DefinitionDeleteDisabledNextLbl));
            exit;
        end;
        if MessageType in ['Storage.File.Get', 'Storage.File.Copy', 'Storage.File.CopyToStaging', 'Storage.File.Delete', 'Storage.File.Move', 'Storage.Directory.Delete', 'Storage.Attachment.CreateLinked', 'Storage.Attachment.CreateForRecord', 'DataExchange.Definition.Import'] then
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, MissingPathLbl, MissingPathNextLbl));
        if MessageType in ['Storage.Attachment.CreateLinked', 'Storage.Upload.CommitToRecord'] then
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, ProcessFailureLbl, ProcessNextLbl));
        if not (MessageType in ['Storage.Account.List', 'Help.Storage.Get', 'Help.DataExchange.Get', 'DataExchange.Type.List']) then begin
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MissingParameter, MissingInputLbl, SupplyInputLbl));
            if MessageType in ['DataExchange.Import.Run', 'DataExchange.Definition.Import', 'Storage.Upload.CommitToDataExchange'] then
                Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, ImportFormatLbl, ImportFormatNextLbl))
            else
                Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, InvalidFormatLbl, CorrectInputLbl));
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, InvalidInputLbl, CorrectInputLbl));
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MultipleErrors, MultipleInputLbl, CorrectInputLbl));
            if MessageType in ['DataExchange.Type.Set', 'DataExchange.Definition.Export', 'DataExchange.Import.Run', 'DataExchange.Export.Run', 'Storage.Upload.CommitToDataExchange', 'DataExchange.Definition.Import'] then begin
                Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, MissingRecordLbl, ChooseRecordLbl));
                Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, UnusableDefinitionLbl, ChooseRecordLbl));
            end;
            if MessageType = 'DataExchange.Entry.Process' then begin
                Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'The entry number does not exist, the entry has no Bifröst marker, or another user created it; all three are answered alike.', 'Use DataExchange.Entry.List first.'));
                Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'The entry belongs to an incoming document or was already processed, its definition maps to the intermediate table or has no mapping, the line in mappingLineDef was already processed, mappingLineDef is omitted after a line was processed, or mappingLineDef is sent while another mapped line definition has no code.', 'Follow nextStep; incoming document entries are processed with Incoming.Document.Process.'));
            end;
            if MessageType = 'DataExchange.Entry.Delete' then begin
                Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'The entry number does not exist, the entry has no Bifröst marker, or another user created it; all three are answered alike.', 'Use DataExchange.Entry.List first.'));
                Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'The entry belongs to an incoming document, was already processed, or its definition maps to the intermediate table or has no mapping.', 'Follow nextStep; incoming document entries are processed with Incoming.Document.Process.'));
            end;
            if MessageType = 'DataExchange.Entry.Process' then
                Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, 'The caller cannot write a target table of the mapping.', 'Ask an administrator for permission on the target table.'));
            if MessageType = 'DataExchange.PaymentExport.Run' then begin
                Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'The journal template does not exist (parameter journalTemplate).', 'Send the exact template name.'));
                Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'The journal batch does not exist in the journal template (parameter journalBatch).', 'Send the exact template and batch names.'));
                Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'The batch has no lines, its balancing bank account has no payment export format, or the export file could not be captured.', 'Follow nextStep and retry.'));
                Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'A line of the batch is already exported to a payment file and reExport is not true (parameter reExport; the error names the line numbers). Nothing was exported.', 'Set reExport=true to export again; a new payment file is created.'));
            end;
            if MessageType = 'DataExchange.Entry.Get' then
                Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::LimitExceeded, InlineLimitLbl, OmitInlineLbl));
            if MessageType in ['DataExchange.Import.Run', 'DataExchange.Export.Run', 'DataExchange.Definition.Import', 'DataExchange.Definition.Export', 'DataExchange.PaymentExport.Run'] then
                Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::LimitExceeded, 'Inline content or an inline file is larger than 1 MB.', 'Use storageCode with path, or a chunked upload.'));
        end;
        if MessageType = 'DataExchange.Export.Run' then begin
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, 'output is not staged, output staged is combined with storageCode, path, folderPath or inline true. Nothing was written.', 'Follow nextStep.'));
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MissingParameter, 'output is sent empty or null.', 'Send output staged, or leave output out.'));
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, 'output or contentType is not a JSON string, or contentType is longer than 100 characters.', 'Send a string of at most 100 characters.'));
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, 'lineFilters is not an array of at least one object, or lineDef or tableView in an item is not a JSON string or lineDef is longer than 20 characters.', 'Send [{"lineDef":"...","tableView":"..."}], or leave lineFilters out.'));
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MissingParameter, 'An item of lineFilters has no lineDef or no tableView (parameter lineFilters).', 'Send both in every item.'));
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, 'lineFilters names the line definition that is run or the same line definition twice, or line definitions on the same table do not all have the same tableView.', 'Follow nextStep.'));
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidFilterField, 'The tableView of a lineFilters item names an unknown field (parameter lineFilters).', 'Correct the field name.'));
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'lineFilters is sent for a writer other than codeunit 1283, 10035207, 10035208 or 10035209, names a line definition without a mapping, or matches no record; or a header or footer line definition selects more than one record; or, with codeunit 10035209, the header of linked lines has no item and its table holds more than one record (parameter lineFilters). Nothing was written.', 'Send a lineFilters item that selects exactly one header record.'));
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, 'The caller cannot read the table of a line definition of the file, cannot read table 1233 Data Exch. Table Filter when writing codeunit 10035207, 10035208 or 10035209 writes more than one line definition or, with lineFilters, cannot write table 1233 (parameter tableId).', 'Ask an administrator for permission on the table.'));
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'The definition uses writing codeunit 10035207 DataExch Json Writer and its File Type is not Json, a column has neither Path nor Name, a Path contains [ or @, the columns of one list have different parent paths, one name is used twice in the same place, or another line definition has no mapping (parameter dataExchDefCode). Nothing was written.', 'Correct the definition as the error says.'));
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, 'Writing codeunit 10035207 cannot read the value of a Decimal or Boolean column in the language-neutral format 9 (parameter dataExchDefCode; the error names the line definition and the column). Everything was rolled back.', 'Correct the Constant, Data Format or transformation rule of the column.'));
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'The definition uses writing codeunit 10035208 DataExch Csv Writer and its File Type is not Variable Text, it has no Column Separator, the Custom Column Separator is blank or contains a double quote or a line break, a column number is outside the Column Count of its line definition, or another line definition has no mapping (parameter dataExchDefCode). Nothing was written.', 'Correct the definition as the error says.'));
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, 'Writing codeunit 10035208 finds a value or a Custom Column Separator with a letter that File Encoding WINDOWS or MS-DOS cannot hold (parameter dataExchDefCode; the error names the line definition and the column, or the separator). Everything was rolled back.', 'Set File Encoding of the definition to UTF-8, or correct the value.'));
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'The definition uses writing codeunit 10035209 DataExch Xml Writer and its File Type is not Xml, it has no root or more than one, the root is the line that is run, another line definition has no mapping, Parent Code is unknown, is the root or is itself linked, the key mapping is missing or does not fit the header, a Path does not stay in the first element, or a Data Line Tag does not fit the header (parameter dataExchDefCode). Nothing was written.', 'Correct the definition as the errors say.'));
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'With writing codeunit 10035209 a selected line has no selected header, two selected headers have the same key, or Data Exch. Field Grouping puts lines of different headers into one group (parameter lineFilters; the error names the line definition and the number of records). Nothing was written.', 'Select the same documents in lineFilters and tableView.'));
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, 'Writing codeunit 10035209 finds no element for the Data Line Tag of a line definition, or the mapped keys of headers and lines differ, for example because of a transformation rule (parameter dataExchDefCode). Everything was rolled back.', 'Check Export If Not Blank on the columns of the header, and use the same Data Format and transformation rule on both key columns.'));
        end;
        if MessageType = 'DataExchange.Import.Run' then begin
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'The stagingId is unknown, used, or belongs to another user or company. All use the same staging refusal.', 'Stage the file again and use the returned stagingId.'));
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'The staging row is empty. Every failed import retains the row.', 'Stage a file with content, then retry with its stagingId.'));
        end;
        if SupportsStorageOverwrite(MessageType) then
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, StorageOverwriteLbl, StorageOverwriteNextLbl));
        if UsesStorageCode(MessageType) then begin
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'The storageCode does not name a storage connection.', 'Use Storage.Account.List to find the storageCode.'));
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'The storage connection is disabled.', 'Enable it on the Bifrost Storage Connection card, or use another storageCode.'));
        end;
        AddAttachmentErrors(MessageType, Errors);
        if MessageType = 'Storage.Directory.Delete' then
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, 'The path names the connection root.', 'Name a directory below the root to delete.'));
        if MessageType in ['Storage.File.CreateFromStaging', 'Storage.Attachment.CreateFromStaging'] then begin
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'No staging row with this stagingId is available to the caller in this company (unknown, consumed, or owned by another user or company).', 'Stage the file again as the same user in the same company.'));
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'The staging row holds no content, or the destination exists without overwrite true, or it backs a Business Central attachment.', 'Stage a file with content, choose another path or send overwrite true; linked files are never overwritten.'));
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, 'expectedCount is not 1.', 'Send expectedCount 1 or omit it.'));
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, 'The storage provider could not write the file; the staging row is kept.', 'Check the storage connection, then retry with the same stagingId.'));
        end;
        if MessageType = 'Storage.Attachment.CreateFromStaging' then
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, 'The file name has an image extension and the content is not a readable image (target DocumentAttachment); the staging row is kept.', 'Send the bytes of a valid image, or use a fileName whose extension matches the content, for example .txt or .pdf.'));
        if MessageType = 'Storage.File.CopyToStaging' then
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::LimitExceeded, 'The file is larger than the 251,658,240 bytes (240 MiB) that one staging row accepts from this message type. Nothing was staged.', 'Choose a smaller file.'));
        if MessageType in ['Storage.Upload.Begin', 'Storage.Upload.Append'] then
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::LimitExceeded, 'The declared or resulting total upload size exceeds 2,147,483,647 bytes. No session or chunk is stored by the refused call.', 'Split the file into files within the limit and upload each in a separate session. Use Storage.Upload.Abort to discard an open session.'));
        if MessageType in ['Storage.File.Create', 'Storage.Upload.Append'] then
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, 'The contentBase64 value is not valid base64.', 'Send valid base64 content.'));
        if MessageType in ['Storage.File.Delete', 'Storage.Directory.Delete'] then
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'A linked Business Central attachment prevents the delete.', 'Restore or remove the attachment first.'));
        if MessageType in ['Storage.File.Copy', 'Storage.File.Move'] then
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'The connector reports that the destination file already exists.', 'Choose a new destination file name or folder.'));
        if MessageType in ['DataExchange.Entry.Process', 'DataExchange.Import.Run', 'Storage.Upload.CommitToDataExchange'] then
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, MappingTableLbl, MappingTableNextLbl));
        if MessageType = 'Storage.File.Move' then
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, LinkedMoveRefusalLbl, LinkedMoveNextLbl));
        if MessageType = 'Storage.Directory.Delete' then
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'The directory is not empty.', 'List its files and subdirectories, remove those entries, then retry.'));
        if MessageType in ['Storage.Upload.Append', 'Storage.Upload.Commit', 'Storage.Upload.Abort', 'Storage.Upload.Status', 'Storage.Upload.CommitToRecord', 'Storage.Upload.CommitToDataExchange', 'Storage.Upload.CommitToStaging', 'DataExchange.Definition.Import'] then
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'No upload session exists for the uploadId, or the session was begun by another user.', 'Send the uploadId that Storage.Upload.Begin returned, as the user who began the session, or begin a new session.'));
        if MessageType in ['Storage.Upload.Append', 'Storage.Upload.Commit', 'Storage.Upload.Abort', 'Storage.Upload.CommitToRecord', 'Storage.Upload.CommitToDataExchange', 'Storage.Upload.CommitToStaging', 'DataExchange.Definition.Import'] then
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'The upload session is no longer open (already committed or aborted).', 'Begin a new session and send the file again.'));
        if MessageType in ['Storage.Upload.Commit', 'Storage.Upload.CommitToRecord', 'Storage.Upload.CommitToDataExchange', 'Storage.Upload.CommitToStaging', 'DataExchange.Definition.Import'] then
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'The session has no chunks, its sequence numbers are not contiguous, or the received size differs from declaredSize.', 'Call Storage.Upload.Status, append the missing or wrong chunks, then commit again.'));
        if MessageType = 'DataExchange.Definition.Import' then
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, RequiredColumnLbl, RequiredColumnNextLbl));
        if MessageType in ['DataExchange.Definition.Get'] then
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'The definition code does not exist.', 'Use DataExchange.Definition.List first.'));
        if MessageType in ['DataExchange.Entry.Get'] then
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'The entry number does not exist, the entry has no Bifröst marker, or another user created it; all three are answered alike.', 'Use DataExchange.Entry.List first.'));
        if MessageType in ['Storage.File.Get', 'Storage.File.Copy', 'Storage.File.CopyToStaging', 'Storage.File.Delete', 'Storage.Directory.Delete', 'Storage.Attachment.CreateLinked', 'Storage.Attachment.CreateForRecord', 'DataExchange.Definition.Import'] then
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, ProviderFailureLbl, ProviderNextLbl))
        else
        if MessageType in ['DataExchange.Import.Run', 'DataExchange.Definition.Import', 'Storage.Upload.CommitToDataExchange'] then
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, ImportBoundaryLbl, ImportBoundaryNextLbl))
        else
            if MessageType.StartsWith('DataExchange.') then
                Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, DataExchangeFailureLbl, DataExchangeFailureFixLbl))
            else
                Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, 'The storage connector rejects or cannot complete the operation.', 'Check the path, connection and connector error details.'));
    end;

    local procedure AddAttachmentErrors(MessageType: Text; var Errors: JsonArray)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        LinkedPermissionLbl: Label 'The caller cannot read Storage Setup ori or Vendor (when vendorNo is non-empty), or cannot write Incoming Document.', Locked = true;
        MovePermissionLbl: Label 'The caller cannot read Storage Setup ori or cannot update the links of the attachments that the file backs.', Locked = true;
        MovePermissionNextLbl: Label 'Ask an administrator for read permission on Storage Setup ori, or for read and write permission on the attachments and their links.', Locked = true;
        PermissionNextLbl: Label 'Ask an administrator for permission on the table named in the refusal.', Locked = true;
    begin
        case MessageType of
            'Storage.Attachment.Offload':
                begin
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'No attachment with that systemId exists in the target table.', 'Check target and systemId. target is IncomingDocument or DocumentAttachment.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'The attachment is already offloaded, has no content to move, or the destination file already backs another attachment.', 'Restore it with Storage.Attachment.Restore first, add content to it in Business Central, or choose another folderPath.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, 'The caller cannot write the attachment link table.', 'Ask an administrator for the BIFROST Attach ori permission set.'));
                end;
            'Storage.Attachment.Restore':
                begin
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'No attachment with that systemId exists in the target table.', 'Check target and systemId. target is IncomingDocument or DocumentAttachment.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'The attachment is not offloaded, so there is nothing to restore.', 'Read the Offloaded ori field of the attachment to find the offloaded ones.'));
                end;
            'Storage.Attachment.CreateLinked':
                begin
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'The incomingDocumentEntryNo, dataExchangeType or vendorNo does not exist.', 'Omit incomingDocumentEntryNo to create a new Incoming Document, or send an existing document number, Data Exchange Type code or vendorNo. Check vendorNo with Data.Records.Get on table Vendor.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'The storage file already backs another attachment.', 'Copy the file with Storage.File.Copy and link the copy.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, LinkedPermissionLbl, PermissionNextLbl));
                end;
            'Storage.Attachment.CreateForRecord':
                begin
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'The host record, its table, the source attachment or the stored file was not found.', 'Check tableId or tableName with recordSystemId or no, sourceSystemId, or path.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'The source attachment has no content, the stored file already backs another attachment, or the table has no attachment key.', 'Choose a source that holds content, copy the stored file first, or attach to a table that supports attachments.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, 'The file name has an image extension and the content is not a readable image.', 'Send the bytes of a valid image, or use a fileName whose extension matches the content, for example .txt or .pdf.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, 'The caller cannot read the host table or write Document Attachment.', 'Ask an administrator for permission on the tables named in the error.'));
                end;
            'Storage.Attachment.ListForRecord':
                begin
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'The table or the record (recordSystemId or no) was not found.', 'Check tableId or tableName with recordSystemId or no.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, 'The caller cannot read the record table or Document Attachment.', 'Ask an administrator for read permission on the tables named in the error.'));
                end;
            'Storage.Upload.CommitToRecord':
                begin
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'The host record, its table, incomingDocumentEntryNo, dataExchangeType or vendorNo was not found. A vendorNo refusal leaves the session open with its chunks.', 'Check the identifiers sent for the target.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'The table of the host record has no attachment key.', 'Attach to a table that supports attachments.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, 'The file name has an image extension and the content is not a readable image (target DocumentAttachment); the session stays open.', 'Send the bytes of a valid image, or use a fileName whose extension matches the content, for example .txt or .pdf.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, 'The caller cannot read the host table or Vendor (non-empty vendorNo with target IncomingDocument), or write Document Attachment or Incoming Document. A vendorNo refusal leaves the session open with its chunks.', 'Ask an administrator for permission on the tables named in the error.'));
                end;
            'Storage.File.Move':
                Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, MovePermissionLbl, MovePermissionNextLbl));
        end;
    end;

    local procedure UsesStorageCode(MessageType: Text): Boolean
    begin
        exit(MessageType in ['Storage.File.List', 'Storage.File.Get', 'Storage.File.CopyToStaging', 'Storage.File.CreateFromStaging', 'Storage.Attachment.CreateFromStaging', 'Storage.File.Exists', 'Storage.File.Create', 'Storage.File.Copy', 'Storage.File.Move', 'Storage.File.Delete',
            'Storage.Directory.List', 'Storage.Directory.Exists', 'Storage.Directory.Create', 'Storage.Directory.Delete',
            'Storage.Attachment.Offload', 'Storage.Attachment.CreateLinked', 'Storage.Attachment.CreateForRecord', 'Storage.Upload.Begin',
            'DataExchange.Import.Run', 'DataExchange.Export.Run', 'DataExchange.Definition.Import', 'DataExchange.Definition.Export', 'DataExchange.PaymentExport.Run']);
    end;

    /// <summary>True for the types that formerly declared the irreversible effect; they still accept expectedCount, which is ignored.</summary>
    procedure AcceptsIgnoredExpectedCount(MessageType: Text): Boolean
    begin
        exit(MessageType in ['Storage.File.Create', 'Storage.File.Delete', 'Storage.File.Copy', 'Storage.File.Move',
            'Storage.Directory.Create', 'Storage.Directory.Delete', 'Storage.Attachment.Offload', 'Storage.Attachment.Restore',
            'Storage.Upload.Commit', 'Storage.Upload.CommitToDataExchange', 'DataExchange.Definition.Export',
            'DataExchange.PaymentExport.Run', 'DataExchange.Export.Run']);
    end;

    /// <summary>The unit the ignored expectedCount named for one former irreversible type.</summary>
    procedure CountUnit(MessageType: Text): Text
    begin
        case MessageType of
            'Storage.File.Create':
                exit('one file written to storage (always 1)');
            'Storage.File.Delete':
                exit('one file deleted from storage (always 1)');
            'Storage.File.Copy':
                exit('one file created at the target path (always 1)');
            'Storage.File.Move':
                exit('one file moved, written at the target path and removed from the source path (always 1)');
            'Storage.Directory.Create':
                exit('one directory created in storage (always 1)');
            'Storage.Directory.Delete':
                exit('one directory deleted from storage (always 1); the files inside it are not counted');
            'Storage.Attachment.Offload':
                exit('one attachment offloaded to storage (always 1)');
            'Storage.Attachment.Restore':
                exit('one attachment restored from storage (always 1)');
            'Storage.Upload.Commit':
                exit('one upload session committed into one storage file (always 1); the chunks are not counted');
            'Storage.Upload.CommitToDataExchange':
                exit('one upload session imported into one Data Exchange entry (always 1); the lines are not counted');
            'DataExchange.Definition.Export':
                exit('one definition exported as one XML file (always 1)');
            'DataExchange.PaymentExport.Run':
                exit('one payment journal batch exported as one bank file (always 1); the journal lines are not counted');
            'DataExchange.Export.Run':
                exit('one export file produced by one definition run (always 1); the exported records are not counted');
        end;
    end;

    local procedure CountParameterText(MessageType: Text): Text
    var
        CountParameterLbl: Label 'Accepted for compatibility and ignored: the operation never asks for a count confirmation (it counts %1).', Locked = true;
    begin
        exit(StrSubstNo(CountParameterLbl, CountUnit(MessageType)));
    end;

    /// <summary>Builds the operation effect for one message type.</summary>
    procedure GetEffect(MessageType: Text) Effect: JsonObject
    var
        Changes: JsonToken;
        DisabledChangesLbl: Label 'Disabled: nothing is deleted or changed. Every call is refused.', Locked = true;
        DisabledPreconditionsLbl: Label 'None. The message type is disabled; delete Data Exchange definitions in Business Central.', Locked = true;
    begin
        if MessageType = 'DataExchange.Definition.Delete' then begin
            Effect.Add('effect', 'write');
            Effect.Add('changes', DisabledChangesLbl);
            Effect.Add('idempotent', true);
            Effect.Add('permissionSet', 'BIFROST DataExch ori');
            Effect.Add('preconditions', DisabledPreconditionsLbl);
            exit;
        end;
        if MessageType = 'Storage.Upload.CommitToStaging' then begin
            Effect.Add('effect', 'write');
            Effect.Add('changes', StagingEffectLbl);
            Effect.Add('idempotent', false);
            Effect.Add('permissionSet', 'BIFROST Attach ori');
            Effect.Add('preconditions', StagingPreconditionsLbl);
            exit;
        end;
        if MessageType = 'Storage.Attachment.ListForRecord' then begin
            Effect.Add('effect', 'read');
            Effect.Add('changes', 'Reads only; nothing is changed. No storage connector is called and offloaded content is not fetched.');
            Effect.Add('idempotent', true);
            Effect.Add('permissionSet', 'BIFROST Attach ori');
            Effect.Add('preconditions', 'The caller can read the record table and Document Attachment.');
            exit;
        end;
        if MessageType = 'Storage.Attachment.CreateFromStaging' then begin
            Effect.Add('effect', 'write');
            Effect.Add('changes', 'Creates one attachment row (and a new incoming document when none is named), its storage link, writes one file to the storage connection and deletes the consumed Foundation staging row. A failure rolls everything back and the staging row is kept. Exception: an XML file that becomes the default attachment of an incoming document makes Business Central commit, also under Omit Commit; a later failure then does not bring back the consumed staging row or remove a new incoming document.');
            Effect.Add('idempotent', false);
            Effect.Add('permissionSet', 'BIFROST Attach ori');
            Effect.Add('preconditions', 'The storage connection is enabled, the staging row belongs to the caller in this company and has content, the target record exists, and the destination is new or overwrite is true and it backs no attachment.');
            Effect.Add('commits', true);
            exit;
        end;
        if MessageType = 'Storage.File.CreateFromStaging' then begin
            Effect.Add('effect', 'write');
            Effect.Add('changes', 'Writes one file to the storage connection and deletes the consumed Foundation staging row. On any failure the staging row is kept.');
            Effect.Add('idempotent', false);
            Effect.Add('permissionSet', 'BIFROST Attach ori');
            Effect.Add('preconditions', 'The storage connection is enabled, the staging row belongs to the caller in this company and has content, and the destination is new or overwrite is true and it backs no attachment.');
            exit;
        end;
        if MessageType = 'Storage.File.CopyToStaging' then begin
            Effect.Add('effect', 'write');
            Effect.Add('changes', 'Creates exactly one Foundation staging row with the content of the storage file, within the caller transaction. The storage file is not changed or removed.');
            Effect.Add('idempotent', false);
            Effect.Add('permissionSet', 'BIFROST Attach ori');
            Effect.Add('preconditions', 'The storage connection is enabled and the file exists below its base path.');
            exit;
        end;
        case true of
            MessageType = 'DataExchange.Export.Run':
                begin
                    Effect.Add('effect', 'write');
                    Effect.Add('changes', DataExchangeChangesLbl + ' ' + DataExchangeExportIrreversibleLbl + ' ' + RunCodeunitCommitLbl);
                end;
            MessageType = 'Storage.Upload.CommitToDataExchange':
                begin
                    Effect.Add('effect', 'write');
                    Effect.Add('changes', DataExchangeChangesLbl + ' ' + DataExchangeUploadIrreversibleLbl + ' ' + DefinitionCommitLbl);
                end;
            MessageType = 'DataExchange.Import.Run':
                begin
                    Effect.Add('effect', 'write');
                    Effect.Add('changes', DataExchangeChangesLbl + ' ' + DefinitionCommitLbl);
                end;
            MessageType = 'DataExchange.Entry.Process':
                begin
                    Effect.Add('effect', 'write');
                    Effect.Add('changes', DataExchangeChangesLbl + ' ' + RunCodeunitCommitLbl);
                end;
            MessageType in ['DataExchange.Type.Set', 'DataExchange.Entry.Delete', 'DataExchange.Definition.Import']:
                begin
                    Effect.Add('effect', 'write');
                    Effect.Add('changes', DataExchangeChangesLbl);
                end;
            MessageType = 'DataExchange.Definition.Export':
                begin
                    Effect.Add('effect', 'write');
                    Effect.Add('changes', DefinitionExportEffectLbl);
                end;
            MessageType = 'DataExchange.PaymentExport.Run':
                begin
                    Effect.Add('effect', 'write');
                    Effect.Add('changes', PaymentChangesLbl);
                end;
            MessageType in ['Storage.File.Delete', 'Storage.Directory.Delete']:
                begin
                    Effect.Add('effect', 'write');
                    Effect.Add('changes', 'Deletes the entry in the external storage. The delete happens outside the Business Central transaction and cannot be undone.');
                end;
            MessageType = 'Storage.Attachment.Restore':
                begin
                    Effect.Add('effect', 'write');
                    Effect.Add('changes', RestoreOwnedFileLbl);
                end;
            MessageType = 'Storage.Attachment.Offload':
                begin
                    Effect.Add('effect', 'write');
                    Effect.Add('changes', 'Links the Business Central attachment to the external file and clears its local content, then writes the file to the external storage. The external write happens outside the Business Central transaction and is not rolled back with it.');
                end;
            MessageType = 'Storage.Upload.Commit':
                begin
                    Effect.Add('effect', 'write');
                    Effect.Add('changes', 'Assembles the staged chunks and writes the file to the external storage. The external write happens outside the Business Central transaction and is not rolled back with it.');
                end;
            MessageType = 'Storage.File.Move':
                begin
                    Effect.Add('effect', 'write');
                    Effect.Add('changes', 'Moves the file in external storage. When it backs attachments, the successful external move always commits, also under Omit Commit, its updated links and everything else open in the caller''s transaction before reporting File Arrived. A connector whose content shares the Business Central transaction keeps the caller''s transaction.');
                end;
            MessageType in ['Storage.File.Create', 'Storage.File.Copy', 'Storage.Directory.Create']:
                begin
                    Effect.Add('effect', 'write');
                    Effect.Add('changes', 'Writes to the external storage. The external write happens outside the Business Central transaction and is not rolled back with it.');
                end;
            MessageType = 'Storage.Upload.CommitToRecord':
                begin
                    Effect.Add('effect', 'write');
                    Effect.Add('changes', RecordCommitEffectLbl);
                end;
            MessageType in ['Storage.Attachment.CreateLinked', 'Storage.Attachment.CreateForRecord', 'Storage.Upload.Begin', 'Storage.Upload.Append', 'Storage.Upload.Abort']:
                begin
                    Effect.Add('effect', 'write');
                    Effect.Add('changes', 'Writes Business Central records only (upload session, chunks or document attachments) inside the caller''s transaction; the external storage is not changed.');
                end;
            else begin
                Effect.Add('effect', 'read');
                Effect.Add('changes', 'Reads only; nothing is changed.');
            end;
        end;
        if MessageType in ['Storage.File.Create', 'Storage.File.Copy', 'Storage.File.Move', 'Storage.File.Delete',
            'Storage.Directory.Create', 'Storage.Directory.Delete', 'Storage.Upload.Commit', 'Storage.Attachment.Offload',
            'Storage.Upload.CommitToDataExchange'] then begin
            Effect.Get('changes', Changes);
            Effect.Replace('changes', Changes.AsValue().AsText() + ' ' + ExternalLastLbl);
        end;
        if MessageType in ['DataExchange.Import.Run', 'Storage.Upload.CommitToDataExchange'] then begin
            Effect.Get('changes', Changes);
            Effect.Replace('changes', Changes.AsValue().AsText() + ' ' + GetTransactionNotes(MessageType));
        end;
        if SupportsStorageOverwrite(MessageType) then begin
            Effect.Get('changes', Changes);
            Effect.Replace('changes', Changes.AsValue().AsText() + ' ' + StorageOverwriteLbl);
        end;
        if MessageType in ['Storage.Attachment.CreateForRecord', 'Storage.Attachment.CreateLinked'] then
            Effect.Replace('changes', LinkedSourceEffectLbl);
        if MessageType = 'Storage.Attachment.CreateLinked' then
            Effect.Replace('changes', LinkedSourceEffectLbl + ' ' + LinkedCommitLbl);
        Effect.Add('idempotent', MessageType in ['Storage.Account.List', 'Storage.File.List', 'Storage.File.Get', 'Storage.File.Exists', 'Storage.Directory.List', 'Storage.Directory.Exists', 'Storage.Upload.Status', 'DataExchange.Definition.List', 'DataExchange.Definition.Get', 'DataExchange.Type.List', 'DataExchange.Entry.List', 'DataExchange.Entry.Get']);
        // The Data Exchange tables are granted by BIFROST DataExch ori only; BIFROST Attach ori does not include them.
        if IsDataExchangeType(MessageType) or (MessageType = 'Storage.Upload.CommitToDataExchange') then
            Effect.Add('permissionSet', 'BIFROST DataExch ori')
        else
            Effect.Add('permissionSet', 'BIFROST Attach ori');
        if IsDataExchangeType(MessageType) or (MessageType = 'Storage.Upload.CommitToDataExchange') then
            Effect.Add('preconditions', DataExchangePreconditionsLbl)
        else
            if MessageType in ['Storage.Upload.Begin', 'Storage.Upload.Append', 'Storage.Upload.Abort', 'Storage.Upload.Status', 'Storage.Upload.CommitToRecord'] then
                Effect.Add('preconditions', RecordUploadPreconditionsLbl)
            else
                Effect.Add('preconditions', 'The storage connection exists, is enabled and permits the requested operation.');
        // True only for the types that can commit under Omit Commit, in this app's code or in Business Central's; false is not written (#345).
        if MessageType in ['Storage.Attachment.CreateLinked', 'Storage.Upload.CommitToRecord', 'DataExchange.PaymentExport.Run', 'DataExchange.Entry.Process', 'DataExchange.Export.Run', 'Storage.File.Move'] then
            Effect.Add('commits', true);
    end;

    /// <summary>Builds related message types for one message type.</summary>
    procedure GetRelated(MessageType: Text) Related: JsonArray
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        if MessageType = 'Storage.Upload.CommitToStaging' then begin
            Related.Add(ContractMgt.RelatedEntry('Storage.Upload.Begin', 'Open an upload session without storageCode.'));
            Related.Add(ContractMgt.RelatedEntry('Storage.Upload.Append', 'Send numbered binary chunks.'));
            Related.Add(ContractMgt.RelatedEntry('Storage.Upload.Status', 'Inspect missing chunks before retrying.'));
            Related.Add(ContractMgt.RelatedEntry('Storage.Upload.Abort', 'Discard an open session.'));
            exit;
        end;
        if MessageType = 'Storage.Attachment.ListForRecord' then begin
            Related.Add(ContractMgt.RelatedEntry('Storage.Attachment.CreateForRecord', 'Attach a photo, signature or document with kind, capturedAt and caption.'));
            Related.Add(ContractMgt.RelatedEntry('Storage.Upload.CommitToRecord', 'Attach a large file with the same capture keys.'));
            Related.Add(ContractMgt.RelatedEntry('Storage.File.Get', 'Read the content of an offloaded attachment.'));
            exit;
        end;
        if MessageType = 'Storage.Attachment.CreateFromStaging' then begin
            Related.Add(ContractMgt.RelatedEntry('Storage.Upload.CommitToStaging', 'Stage a file in chunks and receive stagingId.'));
            Related.Add(ContractMgt.RelatedEntry('Storage.Upload.CommitToRecord', 'Attach uploaded chunks and keep the content in Business Central.'));
            Related.Add(ContractMgt.RelatedEntry('Storage.Attachment.Restore', 'Bring the content back into Business Central.'));
            exit;
        end;
        if MessageType = 'Storage.File.CreateFromStaging' then begin
            Related.Add(ContractMgt.RelatedEntry('Storage.Upload.CommitToStaging', 'Stage a file in chunks and receive stagingId.'));
            Related.Add(ContractMgt.RelatedEntry('Storage.File.CopyToStaging', 'Stage a stored file and receive stagingId.'));
            Related.Add(ContractMgt.RelatedEntry('Storage.File.Create', 'Write base64 content instead of a staging row.'));
            exit;
        end;
        if MessageType = 'Storage.File.CopyToStaging' then begin
            Related.Add(ContractMgt.RelatedEntry('Storage.File.List', 'Find the path of the file to stage.'));
            Related.Add(ContractMgt.RelatedEntry('Storage.File.Get', 'Read the file as base64 instead of staging it.'));
            Related.Add(ContractMgt.RelatedEntry('Storage.Upload.Begin', 'Stage a file that is not in storage yet.'));
            exit;
        end;
        case MessageType of
            'Help.Storage.Get':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Storage.Account.List', 'Choose a configured storage connection.'));
                    Related.Add(ContractMgt.RelatedEntry('Storage.File.List', 'List files in a storage connection.'));
                end;
            'Help.DataExchange.Get':
                begin
                    Related.Add(ContractMgt.RelatedEntry('DataExchange.Definition.List', 'Discover available Data Exchange definitions.'));
                    Related.Add(ContractMgt.RelatedEntry('DataExchange.Entry.List', 'List processed Data Exchange entries.'));
                end;
            'Storage.Account.List':
                Related.Add(ContractMgt.RelatedEntry('Storage.File.List', 'List files after choosing a storageCode.'));
            'Storage.File.List':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Storage.Directory.List', 'List subdirectories instead of files.'));
                    Related.Add(ContractMgt.RelatedEntry('Storage.File.Get', 'Download one listed file.'));
                end;
            'Storage.File.Get':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Storage.File.Exists', 'Check whether a file exists without downloading it.'));
                    Related.Add(ContractMgt.RelatedEntry('Storage.File.Create', 'Upload a file instead of downloading it.'));
                end;
            'Storage.File.Exists':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Storage.File.Get', 'Download the file once you know it exists.'));
                    Related.Add(ContractMgt.RelatedEntry('Storage.Directory.Exists', 'Check a directory instead of a file.'));
                end;
            'Storage.File.Create':
                Related.Add(ContractMgt.RelatedEntry('Storage.Upload.Begin', 'Upload a file larger than the single-call limit.'));
            'Storage.File.Delete':
                Related.Add(ContractMgt.RelatedEntry('Storage.File.Exists', 'Check whether the file exists first.'));
            'Storage.File.Copy':
                Related.Add(ContractMgt.RelatedEntry('Storage.File.Move', 'Move the file and remove the original path.'));
            'Storage.File.Move':
                Related.Add(ContractMgt.RelatedEntry('Storage.File.Copy', 'Copy the file while keeping the original.'));
            'Storage.Directory.List':
                Related.Add(ContractMgt.RelatedEntry('Storage.File.List', 'List files instead of subdirectories.'));
            'Storage.Directory.Create':
                Related.Add(ContractMgt.RelatedEntry('Storage.Directory.Delete', 'Remove a directory.'));
            'Storage.Directory.Delete':
                Related.Add(ContractMgt.RelatedEntry('Storage.Directory.Exists', 'Check whether the directory exists first.'));
            'Storage.Directory.Exists':
                Related.Add(ContractMgt.RelatedEntry('Storage.Directory.List', 'List the directory contents.'));
            'Storage.Attachment.Offload':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Storage.Attachment.Restore', 'Bring the file back into the database.'));
                    Related.Add(ContractMgt.RelatedEntry('Storage.Account.List', 'Find a storageCode.'));
                end;
            'Storage.Attachment.Restore':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Storage.Attachment.Offload', 'Move the file back to storage.'));
                    Related.Add(ContractMgt.RelatedEntry('Storage.Attachment.CreateLinked', 'Create a new linked attachment.'));
                end;
            'Storage.Attachment.CreateLinked':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Storage.Upload.Commit', 'Use the path of a committed upload.'));
                    Related.Add(ContractMgt.RelatedEntry('Storage.Attachment.Restore', 'Bring the linked file into the database.'));
                    Related.Add(ContractMgt.RelatedEntry('DataExchange.Type.Set', 'Wire a Data Exchange Type before process.'));
                end;
            'Storage.Attachment.CreateForRecord':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Storage.Upload.CommitToRecord', 'Attach a chunked upload directly to a record.'));
                    Related.Add(ContractMgt.RelatedEntry('Storage.Attachment.Offload', 'Move inline content to storage later.'));
                end;
            'Storage.Upload.Begin':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Storage.Upload.Append', 'Send each chunk.'));
                    Related.Add(ContractMgt.RelatedEntry('Storage.Upload.Commit', 'Write the completed file to storage.'));
                    Related.Add(ContractMgt.RelatedEntry('Storage.Upload.CommitToRecord', 'Attach the completed file without storage.'));
                end;
            'Storage.Upload.Append':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Storage.Upload.Status', 'Check received bytes.'));
                    Related.Add(ContractMgt.RelatedEntry('Storage.Upload.Commit', 'Commit the completed upload.'));
                end;
            'Storage.Upload.Commit':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Storage.File.Get', 'Download the committed file.'));
                    Related.Add(ContractMgt.RelatedEntry('Storage.Attachment.CreateLinked', 'Attach the committed file.'));
                end;
            'Storage.Upload.Abort':
                Related.Add(ContractMgt.RelatedEntry('Storage.Upload.Begin', 'Start a fresh upload.'));
            'Storage.Upload.Status':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Storage.Upload.Append', 'Send another chunk.'));
                    Related.Add(ContractMgt.RelatedEntry('Storage.Upload.Commit', 'Commit when complete.'));
                end;
            'Storage.Upload.CommitToRecord':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Storage.Attachment.Offload', 'Move the created attachment to storage later.'));
                    Related.Add(ContractMgt.RelatedEntry('DataExchange.Type.Set', 'Wire a Data Exchange Type before process.'));
                end;
            'DataExchange.Definition.List':
                begin
                    Related.Add(ContractMgt.RelatedEntry('DataExchange.Definition.Get', 'Read one definition in full.'));
                    Related.Add(ContractMgt.RelatedEntry('DataExchange.Type.List', 'See which type uses a definition.'));
                end;
            'DataExchange.Definition.Get':
                Related.Add(ContractMgt.RelatedEntry('DataExchange.Definition.List', 'Find another definition code.'));
            'DataExchange.Type.List':
                begin
                    Related.Add(ContractMgt.RelatedEntry('DataExchange.Definition.List', 'List available definitions.'));
                    Related.Add(ContractMgt.RelatedEntry('DataExchange.Definition.Get', 'Read the referenced definition.'));
                end;
            'DataExchange.Entry.List':
                Related.Add(ContractMgt.RelatedEntry('DataExchange.Entry.Get', 'Read one entry and its fields.'));
            'DataExchange.Entry.Get':
                begin
                    Related.Add(ContractMgt.RelatedEntry('DataExchange.Entry.List', 'Find another entry.'));
                    Related.Add(ContractMgt.RelatedEntry('DataExchange.Entry.Process', 'Apply the mappings to the parsed fields.'));
                end;
            'Storage.Upload.CommitToDataExchange':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Storage.Upload.Append', 'Send the chunks first.'));
                    Related.Add(ContractMgt.RelatedEntry('DataExchange.Entry.Get', 'Inspect the parsed fields.'));
                    Related.Add(ContractMgt.RelatedEntry('DataExchange.Entry.Process', 'Apply the mappings when process was false.'));
                end;
            'DataExchange.Entry.Process':
                begin
                    Related.Add(ContractMgt.RelatedEntry('DataExchange.Entry.Get', 'Inspect the parsed fields before processing.'));
                    Related.Add(ContractMgt.RelatedEntry('DataExchange.Import.Run', 'Import a file into a new entry.'));
                end;
            'DataExchange.Entry.Delete':
                begin
                    Related.Add(ContractMgt.RelatedEntry('DataExchange.Entry.List', 'Find the entry to delete.'));
                    Related.Add(ContractMgt.RelatedEntry('DataExchange.Entry.Get', 'Read the entry before deleting it.'));
                end;
            'DataExchange.Definition.Import':
                begin
                    Related.Add(ContractMgt.RelatedEntry('DataExchange.Definition.Export', 'Write a definition as XML.'));
                    Related.Add(ContractMgt.RelatedEntry('DataExchange.Definition.Get', 'Read the installed definition.'));
                    Related.Add(ContractMgt.RelatedEntry('DataExchange.Type.Set', 'Wire an import definition to incoming documents.'));
                end;
            'DataExchange.Export.Run':
                begin
                    Related.Add(ContractMgt.RelatedEntry('DataExchange.Definition.Get', 'Read the export definition and its mapping table.'));
                    Related.Add(ContractMgt.RelatedEntry('Storage.File.Get', 'Read the exported file back from storage.'));
                    Related.Add(ContractMgt.RelatedEntry('DataExchange.PaymentExport.Run', 'Export a payment journal batch instead.'));
                end;
            'DataExchange.PaymentExport.Run':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Storage.File.Get', 'Read the payment file back from storage.'));
                    Related.Add(ContractMgt.RelatedEntry('DataExchange.Export.Run', 'Export records with a Generic Export definition instead.'));
                end;
        end;
    end;
}
