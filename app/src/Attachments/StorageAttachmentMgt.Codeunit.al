namespace Origo.Bifrost.Attachments;

using Microsoft.EServices.EDocument;
using Microsoft.Foundation.Attachment;
using Microsoft.Purchases.Vendor;
using Origo.Bifrost;
using System.DataAdministration;
using System.Environment;
using System.ExternalFileStorage;
using System.IO;
using System.Reflection;
using System.Security.AccessControl;
using System.Utilities;

/// <summary>
/// Moves attachment file content between the Business Central database and external storage.
/// Offload reads the current content, uploads it through the configured <c>Bifrost Storage
/// Connector</c>, records a <c>Bifrost Storage Attachment Link</c> row and clears the local
/// content. Restore fetches the content back, writes it into the record, deletes the remote
/// copy and removes the link. The same connector helpers serve content transparently to the
/// table read hooks (see <see cref="Codeunit.StorageAttachmentSubscr"/>).
/// </summary>
/// <remarks>
/// The message-type procedures read every request value first and answer all problems at once
/// with a stable code. Everything they can check is checked before the first database write, so
/// such an answer leaves nothing behind. A problem that only shows after a write is raised with
/// <c>RaiseCollectedErrors</c>, which rolls the write back and still reaches the caller structured.
/// </remarks>
codeunit 10035136 "Storage Attachment Mgt ori"
{
    Access = Internal;

    var
        BasePathTok: Label 'bifrost-attachments', Locked = true;
        IncDocPathWithYearTok: Label '%1/incoming-documents/%2/%3/%4', Comment = '%1 = base path, %2 = year, %3 = entry no., %4 = file name', Locked = true;
        IncDocPathTok: Label '%1/incoming-documents/%2/%3', Comment = '%1 = base path, %2 = entry no., %3 = file name', Locked = true;
        DocumentAttachmentTok: Label 'DocumentAttachment', Locked = true;
        IncomingDocumentTok: Label 'IncomingDocument', Locked = true;
        UnknownTargetErr: Label 'Parameter "%1" has value "%2", which is not an attachment target.', Comment = '%1 = parameter, %2 = received value, is-IS=Færibreyta "%1" hefur gildið "%2", sem er ekki viðhengjamarkmið.';
        TargetExpectedLbl: Label 'DocumentAttachment or IncomingDocument', Comment = 'is-IS=DocumentAttachment eða IncomingDocument';
        UnknownCodeErr: Label 'No storage connection is configured for storageCode "%1".', Comment = '%1 = storage code, is-IS=Engin geymslutenging er skilgreind fyrir storageCode "%1".';
        DisabledCodeErr: Label 'The storage connection "%1" is disabled.', Comment = '%1 = storage code, is-IS=Geymslutengingin "%1" er óvirk.';
        RecordNotFoundErr: Label '%1 "%2" was not found (from %3).', Comment = '%1 = table caption, %2 = value received, %3 = request parameter, is-IS=%1 "%2" fannst ekki (úr %3).';
        RecordNotFoundNextStepLbl: Label 'Check the record with Data.Records.Get on table %1.', Comment = '%1 = table caption, is-IS=Athugaðu færsluna með Data.Records.Get á töflunni %1.';
        NoContentErr: Label 'The attachment has no content.', Comment = 'is-IS=Viðhengið hefur ekkert innihald.';
        NoContentNextStepLbl: Label 'Add the file to the attachment in Business Central first.', Comment = 'is-IS=Bættu skránni fyrst við viðhengið í Business Central.';
        AlreadyOffloadedErr: Label 'The attachment is already offloaded.', Comment = 'is-IS=Viðhengið hefur þegar verið útvistað.';
        AlreadyOffloadedNextStepLbl: Label 'Restore it with Storage.Attachment.Restore before offloading it again.', Comment = 'is-IS=Endurheimtu það með Storage.Attachment.Restore áður en þú útvistar því aftur.';
        NotOffloadedErr: Label 'The attachment is not offloaded, so there is nothing to restore.', Comment = 'is-IS=Viðhenginu hefur ekki verið útvistað og því er ekkert að endurheimta.';
        NotOffloadedNextStepLbl: Label 'Read the Offloaded ori field of the attachment to find the offloaded ones.', Comment = 'is-IS=Lestu reitinn Bifröst útvistað á viðhenginu til að finna þau sem hefur verið útvistað.';
        OffloadedExpectedLbl: Label 'an offloaded attachment', Comment = 'is-IS=útvistað viðhengi';
        NotOffloadedExpectedLbl: Label 'an attachment that is not offloaded', Comment = 'is-IS=viðhengi sem hefur ekki verið útvistað';
        NoStorageFileErr: Label 'No file was found in storage at "%1".', Comment = '%1 = storage path, is-IS=Engin skrá fannst í geymslunni á "%1".';
        NoStorageFileNextStepLbl: Label 'Check the path with Storage.File.Exists or Storage.File.List.', Comment = 'is-IS=Athugaðu slóðina með Storage.File.Exists eða Storage.File.List.';
        PathAlreadyLinkedErr: Label 'The storage path "%1" on connection "%2" already backs another attachment. Only attachment copies made by Business Central may share a storage file.', Comment = '%1 = storage path, %2 = storage code, is-IS=Geymsluslóðin "%1" á tengingunni "%2" geymir þegar annað viðhengi. Aðeins afrit viðhengja sem Business Central býr til mega deila sömu geymsluskrá.';
        PathAlreadyLinkedNextStepLbl: Label 'Copy the file with Storage.File.Copy and link the copy, or attach the file with content instead.', Comment = 'is-IS=Afritaðu skrána með Storage.File.Copy og tengdu afritið eða hengdu skrána við með innihaldi.';
        UnlinkedExpectedLbl: Label 'a file that no attachment is linked to', Comment = 'is-IS=skrá sem ekkert viðhengi er tengt við';
        NativePermissionExpectedLbl: Label 'read and write permission on every linked attachment', Comment = 'is-IS=les- og skrifheimild á öllum tengdum viðhengjum';
        NativePermissionNextStepLbl: Label 'Ask the administrator to grant attachment access before retrying.', Comment = 'is-IS=Biddu kerfisstjóra um að veita aðgang að viðhengjum áður en þú reynir aftur.';
        OrphanLinkErr: Label 'File "%1" may hold the content of an attachment linked to storage connection "%2", which no longer exists. Nothing was changed.', Comment = '%1 = storage path, %2 = storage code of the deleted connection||is-IS=Skráin "%1" gæti geymt innihald viðhengis sem er tengt við geymslutenginguna "%2", en sú tenging er ekki lengur til. Engu var breytt.';
        OrphanLinkNextStepLbl: Label 'Create storage connection "%1" again with the storage type, file account and base path it had, or use another path.', Comment = '%1 = storage code of the deleted connection||is-IS=Stofnaðu geymslutenginguna "%1" aftur með sömu geymslutegund, skráareikningi og grunnslóð og hún hafði eða notaðu aðra slóð.';
        AliasMoveErr: Label 'The destination cannot be represented by every linked storage connection. Nothing was changed.', Comment = 'is-IS=Ekki er hægt að tákna áfangastaðinn með öllum tengdum geymslutengingum. Engu var breytt.';
        AliasRootExpectedLbl: Label 'a destination inside every linked connection base path', Comment = 'is-IS=áfangastaður innan grunnslóðar allra tengdra geymslutenginga';
        AliasMoveNextStepLbl: Label 'Choose a destination inside all linked roots, or restore the attachments before moving the file.', Comment = 'is-IS=Veldu áfangastað innan allra tengdra rótarslóða eða endurheimtu viðhengin áður en skráin er færð.';
        LinkPermissionErr: Label 'You do not have permission to update Bifröst storage attachment links.', Comment = 'is-IS=Þú hefur ekki heimild til að uppfæra viðhengjatengingar Bifröst geymslu.';
        TargetPermissionErr: Label 'You do not have permission to update the linked Business Central table %1.', Comment = '%1 = table id, is-IS=Þú hefur ekki heimild til að uppfæra tengdu Business Central töfluna %1.';
        ReadPermissionErr: Label 'You do not have permission to read table %1.', Comment = '%1 = table id, is-IS=Þú hefur ekki heimild til að lesa töflu %1.';
        ReadPermissionExpectedLbl: Label 'permission to read table %1', Comment = '%1 = table id, is-IS=heimild til að lesa töflu %1';
        ReadPermissionNextStepLbl: Label 'Ask an administrator to grant read access to table %1, then send the request again.', Comment = '%1 = table id, is-IS=Biddu kerfisstjóra um lesaðgang að töflu %1 og sendu beiðnina svo aftur.';
        UnknownTableErr: Label 'Table %1 does not exist.', Comment = '%1 = table id, is-IS=Tafla %1 er ekki til.';
        UnknownTableNameErr: Label 'No table named "%1" exists.', Comment = '%1 = table name, is-IS=Engin tafla heitir "%1".';
        UnknownTableNextStepLbl: Label 'Find the table with Help.Tables.Get.', Comment = 'is-IS=Finndu töfluna með Help.Tables.Get.';
        TableRequiredErr: Label 'Send tableId or tableName to say which table the record is in.', Comment = 'is-IS=Sendu tableId eða tableName til að segja í hvaða töflu færslan er.';
        TableExpectedLbl: Label 'tableId or tableName', Comment = 'is-IS=tableId eða tableName';
        RecordRequiredErr: Label 'Send recordSystemId or no to say which record the attachment belongs to.', Comment = 'is-IS=Sendu recordSystemId eða no til að segja hvaða færslu viðhengið tilheyrir.';
        RecordExpectedLbl: Label 'recordSystemId or no', Comment = 'is-IS=recordSystemId eða no';
        TableNextStepLbl: Label 'Send tableId or tableName, then retry the request.', Comment = 'is-IS=Sendu tableId eða tableName og reyndu beiðnina aftur.';
        RecordNextStepLbl: Label 'Send recordSystemId or no for the record that will receive the attachment.', Comment = 'is-IS=Sendu recordSystemId eða no fyrir færsluna sem á að fá viðhengið.';
        SourceNextStepLbl: Label 'Choose one source: contentBase64 (or content), storageCode with path, or sourceTarget with sourceSystemId.', Comment = 'is-IS=Veldu eina uppsprettu: contentBase64 (eða content), storageCode með path eða sourceTarget með sourceSystemId.';
        InlineNextStepLbl: Label 'Send contentBase64 or content and remove the other key.', Comment = 'is-IS=Sendu contentBase64 eða content og fjarlægðu hinn lykilinn.';
        TargetNextStepLbl: Label 'Send DocumentAttachment or IncomingDocument as the attachment target.', Comment = 'is-IS=Sendu DocumentAttachment eða IncomingDocument sem áfangastað viðhengis.';
        MissingValueLbl: Label '(missing)', Comment = 'is-IS=(vantar)';
        CompositeKeyErr: Label 'Table %1 has a composite primary key, so it cannot be addressed with "no".', Comment = '%1 = table id, is-IS=Tafla %1 hefur samsettan aðallykil og því er ekki hægt að vísa í hana með "no".';
        NonCodeKeyErr: Label 'The primary key of table %1 is not a code or text field, so it cannot be addressed with "no".', Comment = '%1 = table id, is-IS=Aðallykill töflu %1 er hvorki kóða- né textareitur og því er ekki hægt að vísa í hana með "no".';
        UseRecordSystemIdLbl: Label 'Send recordSystemId instead.', Comment = 'is-IS=Sendu recordSystemId í staðinn.';
        RecordNoTooLongErr: Label 'The record identifier "%1" is longer than the 20 characters a document attachment can hold.', Comment = '%1 = record identifier, is-IS=Færsluauðkennið "%1" er lengra en þeir 20 stafir sem viðhengi skjals getur geymt.';
        RecordNoExpectedLbl: Label 'at most 20 characters', Comment = 'is-IS=í mesta lagi 20 stafir';
        ContentSourceErr: Label 'Send exactly one content source: contentBase64 (or the alias content), storageCode with path, or sourceTarget with sourceSystemId.', Comment = 'is-IS=Sendu nákvæmlega eina uppsprettu innihalds: contentBase64 (eða samheitið content), storageCode með path eða sourceTarget með sourceSystemId.';
        ContentSourceParameterTok: Label 'contentBase64, storageCode, sourceSystemId', Locked = true;
        ContentSourceExpectedLbl: Label 'exactly one of contentBase64 (or the alias content), storageCode with path, sourceTarget with sourceSystemId', Comment = 'is-IS=nákvæmlega eitt af contentBase64 (eða samheitinu content), storageCode með path, sourceTarget með sourceSystemId';
        BothInlineContentErr: Label 'Supply contentBase64 or content, not both.', Comment = 'is-IS=Gefðu upp contentBase64 eða content, ekki bæði.';
        BothInlineContentExpectedLbl: Label 'contentBase64 or content, not both', Comment = 'is-IS=contentBase64 eða content, ekki bæði';
        NoAttachmentKeyErr: Label 'Business Central does not know which field identifies a record in table %1, so an attachment cannot be keyed to it.', Comment = '%1 = table id, is-IS=Business Central veit ekki hvaða reitur auðkennir færslu í töflu %1 og því er ekki hægt að tengja viðhengi við hana.';
        AttachmentGoneErr: Label 'The attachment was removed while it was being processed.', Comment = 'is-IS=Viðhenginu var eytt á meðan verið var að vinna með það.';
        NoAttachmentKeyNextStepLbl: Label 'Attach the file to a record of a table that supports attachments, or have a developer subscribe to Document Attachment Mgmt.OnAfterTableHasNumberFieldPrimaryKey for this table.', Comment = 'is-IS=Hengdu skrána við færslu í töflu sem styður viðhengi eða láttu forritara gerast áskrifanda að Document Attachment Mgmt.OnAfterTableHasNumberFieldPrimaryKey fyrir þessa töflu.';
        UnknownDataExchangeTypeErr: Label 'Data Exchange Type %1 was not found.', Comment = '%1 = type code||is-IS=Gerð gagnaskipta %1 fannst ekki.';
        DataExchangeTypeExpectedLbl: Label 'an existing Data Exchange Type code', Comment = 'is-IS=kóði fyrirliggjandi gerðar gagnaskipta';
        SelectDataExchangeTypeLbl: Label 'Call DataExchange.Type.List or DataExchange.Type.Set, then send the exact code.', Comment = 'is-IS=Kallaðu á DataExchange.Type.List eða DataExchange.Type.Set og sendu síðan nákvæman kóða.';
        DataExchangeTypeTooLongErr: Label 'Parameter "dataExchangeType" exceeds the maximum length of 20 characters.', Comment = 'is-IS=Færibreytan "dataExchangeType" er lengri en leyfilegt hámark, 20 stafir.';
        VendorNoTooLongErr: Label 'Parameter "vendorNo" exceeds the maximum length of 20 characters.', Comment = 'is-IS=Færibreytan "vendorNo" er lengri en leyfilegt hámark, 20 stafir.';
        Code20ExpectedLbl: Label 'at most 20 characters', Comment = 'is-IS=að hámarki 20 stafir';
        ShortenCodeLbl: Label 'Send the complete code within 20 characters; values are never truncated.', Comment = 'is-IS=Sendu allan kóðann innan 20 stafa; gildi eru aldrei stytt.';

    /// <summary>Offloads an attachment's content to storage and clears it from the database.</summary>
    /// <param name="Argument">The message argument carrying <c>target</c>, <c>systemId</c>, <c>storageCode</c> and optional <c>folderPath</c>; receives the error response.</param>
    /// <param name="ResultData">Out: the success payload describing the offloaded file.</param>
    /// <returns>True when the attachment was offloaded; false when an error response was written.</returns>
    procedure Offload(var Argument: Record "Message Argument ori"; var ResultData: JsonObject): Boolean
    var
        StorageSetup: Record "Storage Setup ori";
        Link: Record "Storage Attachment Link ori";
        TempBlob: Codeunit "Temp Blob";
        Reader: Codeunit "Storage Request Reader ori";
        RequestMgt: Codeunit "Storage Request Mgt ori";
        Connector: Interface "Storage Connector ori";
        Target: Enum "Storage Attachment Target ori";
        RequestJson: JsonObject;
        RecSystemId: Guid;
        TableId: Integer;
        EntryNo: Integer;
        LineNo: Integer;
        FileName: Text;
        FolderPath: Text;
        Path: Text;
        Existing: Boolean;
    begin
        RequestJson := Argument.GetRequestJson();
        ReadTarget(Argument, RequestJson, 'target', Target);
        Reader.ReadGuid(Argument, RequestJson, 'systemId', true, RecSystemId);
        RequestMgt.ReadSetup(Argument, RequestJson, StorageSetup, Connector);
        Reader.ReadPath(Argument, RequestJson, 'folderPath', false, FolderPath);
        if Reader.RespondIfErrors(Argument) then
            exit(false);

        TableId := TableIdForTarget(Target);
        if not ReadAttachment(Target, RecSystemId, TempBlob, FileName, EntryNo, LineNo) then begin
            RespondRecordNotFound(Argument, TableId, Format(RecSystemId, 0, 4), 'systemId');
            exit(false);
        end;
        if Link.Get(TableId, RecSystemId) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, AlreadyOffloadedErr, 'systemId', Format(RecSystemId, 0, 4), NotOffloadedExpectedLbl, AlreadyOffloadedNextStepLbl);
            exit(false);
        end;
        if not TempBlob.HasValue() then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, NoContentErr, 'systemId', Format(RecSystemId, 0, 4), '', NoContentNextStepLbl);
            exit(false);
        end;

        Path := BuildPath(Target, TableId, RecSystemId, FileName, EntryNo, FolderPath);
        CheckAttachmentFileName(Argument, FileName);
        Reader.CheckStoragePath(Argument, StorageSetup, 'path', Path, false);
        CheckNativePathLength(Argument, TableId, StorageSetup.Code, Path, 'path');
        if Reader.RespondIfErrors(Argument) then
            exit(false);
        if not RequestMgt.CheckWriteDestination(Argument, StorageSetup, Connector, Path, 'path', Existing) then
            exit(false);
        if Reader.RespondIfTablePermissionDenied(Argument, Database::"Storage Attachment Link ori", true) then
            exit(false);

        // The database writes happen first, then the upload last. The upload is the only step that
        // is not part of the transaction, so any failure before it rolls back cleanly (nothing
        // uploaded), and a failed upload rolls back the link insert and the content clear with it —
        // leaving no orphan blob in storage and the attachment content intact.
        Link.Init();
        Link."Table ID" := TableId;
        Link."Record System Id" := RecSystemId;
        Link."Storage Code" := StorageSetup."Code";
        Link."Storage Path" := CopyStr(Path, 1, MaxStrLen(Link."Storage Path"));
        Link."File Name" := CopyStr(FileName, 1, MaxStrLen(Link."File Name"));
        Link."Content Size" := TempBlob.Length();
        Link."Created Storage File" := not Existing;
        Link."Inc. Doc. Entry No." := EntryNo;
        Link."Inc. Doc. Line No." := LineNo;
        Link."Offloaded At" := CurrentDateTime();
        Link."Offloaded By" := UserSecurityId();
        Link.Insert(true);

        ClearAttachment(Target, RecSystemId);

        if Target = Target::DocumentAttachment then
            SetNativeExternalStorageFields(RecSystemId, StorageSetup.Code, Path);
        // Native field persistence can fail; complete it before the irreversible upload.
        Connector.CreateFile(StorageSetup, Path, TempBlob);
        EventReporter.FileArrived(StorageSetup, Path, TempBlob.Length());

        if TaskScheduler.CanCreateTask() then
            TaskScheduler.CreateTask(Codeunit::"Media Cleanup Runner", 0, true, CompanyName, CurrentDateTime() + 5000);

        ResultData.Add('target', TargetName(Target));
        ResultData.Add('systemId', Format(RecSystemId, 0, 4));
        ResultData.Add('storageCode', StorageSetup."Code");
        ResultData.Add('path', Path);
        ResultData.Add('contentLength', Link."Content Size");
        exit(true);
    end;

    /// <summary>Restores attachment content and deletes a file created by Bifrost only after its last attachment link is removed.</summary>
    /// <param name="Argument">The message argument carrying <c>target</c> and <c>systemId</c>; receives the error response.</param>
    /// <param name="ResultData">Out: the success payload describing the restored file.</param>
    /// <returns>True when the attachment was restored; false when an error response was written.</returns>
    procedure Restore(var Argument: Record "Message Argument ori"; var ResultData: JsonObject): Boolean
    var
        StorageSetup: Record "Storage Setup ori";
        Link: Record "Storage Attachment Link ori";
        TempBlob: Codeunit "Temp Blob";
        Reader: Codeunit "Storage Request Reader ori";
        RequestMgt: Codeunit "Storage Request Mgt ori";
        Connector: Interface "Storage Connector ori";
        Target: Enum "Storage Attachment Target ori";
        RequestJson: JsonObject;
        RecSystemId: Guid;
        TableId: Integer;
    begin
        RequestJson := Argument.GetRequestJson();
        ReadTarget(Argument, RequestJson, 'target', Target);
        Reader.ReadGuid(Argument, RequestJson, 'systemId', true, RecSystemId);
        if Reader.RespondIfErrors(Argument) then
            exit(false);

        TableId := TableIdForTarget(Target);
        if not AttachmentExists(Target, RecSystemId) then begin
            RespondRecordNotFound(Argument, TableId, Format(RecSystemId, 0, 4), 'systemId');
            exit(false);
        end;
        Link.SetLoadFields("Storage Code", "Storage Path", "File Name", "Created Storage File");
        if not Link.Get(TableId, RecSystemId) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, NotOffloadedErr, 'systemId', Format(RecSystemId, 0, 4), OffloadedExpectedLbl, NotOffloadedNextStepLbl);
            exit(false);
        end;
        // The connection is the one the link names, not a request value.
        if not RequestMgt.ResolveSetup(Argument, Link."Storage Code", '', StorageSetup, Connector) then begin
            Reader.RespondIfErrors(Argument);
            exit(false);
        end;

        Connector.GetFile(StorageSetup, Link."Storage Path", TempBlob);
        WriteAttachment(Target, RecSystemId, TempBlob, Link."File Name");
        if Target = Target::DocumentAttachment then
            ClearNativeExternalStorageFields(RecSystemId);

        ResultData.Add('target', TargetName(Target));
        ResultData.Add('systemId', Format(RecSystemId, 0, 4));
        ResultData.Add('contentLength', TempBlob.Length());

        // Same discipline as Offload: every database write happens first and the irreversible
        // remote step last. Deleting the remote copy before the link row is removed would, on any
        // later failure, roll the database back to the offloaded state with the only copy of the
        // file already gone. In this order a failing delete rolls the whole task back instead —
        // the attachment stays offloaded and its remote copy stays where the link says it is.
        Link.Delete(true);
        if Link."Created Storage File" and not IsStorageFileLinked(Link."Storage Code", Link."Storage Path") then
            Connector.DeleteFile(StorageSetup, Link."Storage Path");
        exit(true);
    end;

    /// <summary>
    /// Creates an incoming-document attachment that points at a file already in storage (typically
    /// delivered through the chunked-upload message types). The attachment is created from the
    /// stored content, immediately linked, then its local content is cleared — so it ends up in the
    /// same transparently-served, born-offloaded state as <see cref="Offload"/> produces, without
    /// the file ever passing through the database from the caller.
    /// </summary>
    /// <param name="Argument">The message argument carrying <c>storageCode</c>, <c>path</c>, <c>fileName</c> and optional <c>incomingDocumentEntryNo</c>/<c>description</c>; receives the error response.</param>
    /// <param name="ResultData">Out: the success payload describing the new linked attachment.</param>
    /// <returns>True when the attachment was created; false when an error response was written.</returns>
    procedure CreateLinked(var Argument: Record "Message Argument ori"; var ResultData: JsonObject): Boolean
    var
        StorageSetup: Record "Storage Setup ori";
        IncomingDocument: Record "Incoming Document";
        IncomingDocumentAttachment: Record "Incoming Document Attachment";
        Link: Record "Storage Attachment Link ori";
        TempBlob: Codeunit "Temp Blob";
        Reader: Codeunit "Storage Request Reader ori";
        RequestMgt: Codeunit "Storage Request Mgt ori";
        Connector: Interface "Storage Connector ori";
        RequestJson: JsonObject;
        ContentInStream: InStream;
        StoragePath: Text;
        FileName: Text;
        Description: Text;
        Extension: Text;
        EntryNo: Integer;
        DataExchangeTypeCode: Code[20];
        VendorNo: Code[20];
        Process: Boolean;
    begin
        RequestJson := Argument.GetRequestJson();
        RequestMgt.ReadSetup(Argument, RequestJson, StorageSetup, Connector);
        Reader.ReadPath(Argument, RequestJson, 'path', true, StoragePath);
        Reader.CheckStoragePath(Argument, StorageSetup, 'path', StoragePath, false);
        if Reader.ReadText(Argument, RequestJson, 'fileName', true, FileName) then
            CheckAttachmentFileName(Argument, FileName);
        Reader.ReadText(Argument, RequestJson, 'description', false, Description);
        Reader.ReadNonNegativeInteger(Argument, RequestJson, 'incomingDocumentEntryNo', false, EntryNo);
        ReadDataExchangeRequest(Argument, RequestJson, DataExchangeTypeCode, Process, VendorNo);
        if Reader.RespondIfErrors(Argument) then
            exit(false);
        if Reader.RespondIfTablePermissionDenied(Argument, Database::"Incoming Document", true) then
            exit(false);

        if EntryNo <> 0 then
            if not IncomingDocument.Get(EntryNo) then begin
                RespondRecordNotFound(Argument, Database::"Incoming Document", Format(EntryNo, 0, 9), 'incomingDocumentEntryNo');
                exit(false);
            end;
        if IsStorageFileLinked(StorageSetup."Code", StoragePath) then begin
            if AddOrphanLinkError(Argument, StorageSetup."Code", StoragePath, 'path') then
                Reader.RespondIfErrors(Argument)
            else
                RespondPathAlreadyLinked(Argument, StorageSetup."Code", StoragePath);
            exit(false);
        end;
        if not RequestMgt.TryReadStorageFile(StorageSetup, Connector, StoragePath, TempBlob) then begin
            RequestMgt.RespondStorageFailure(Argument, StorageSetup, Connector, StoragePath, 'path', Enum::"Ext. File Storage File Type"::File);
            exit(false);
        end;
        if not TempBlob.HasValue() then begin
            Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(NoStorageFileErr, StoragePath), 'path', StoragePath, '', NoStorageFileNextStepLbl);
            exit(false);
        end;

        if EntryNo = 0 then begin
            if Description = '' then
                Description := FileName;
            EntryNo := IncomingDocument.CreateIncomingDocument(CopyStr(Description, 1, 100), '');
            IncomingDocument.Get(EntryNo);
        end;
        ApplyDataExchangeToIncomingDocument(IncomingDocument, DataExchangeTypeCode, VendorNo);

        Extension := FileExtensionOf(FileName);
        TempBlob.CreateInStream(ContentInStream);
        IncomingDocument.AddAttachmentFromStream(IncomingDocumentAttachment, FileName, Extension, ContentInStream);

        Link.Init();
        Link."Table ID" := Database::"Incoming Document Attachment";
        Link."Record System Id" := IncomingDocumentAttachment.SystemId;
        Link."Storage Code" := StorageSetup."Code";
        Link."Storage Path" := CopyStr(StoragePath, 1, MaxStrLen(Link."Storage Path"));
        Link."File Name" := CopyStr(FileName, 1, MaxStrLen(Link."File Name"));
        Link."Content Size" := TempBlob.Length();
        Link."Inc. Doc. Entry No." := IncomingDocumentAttachment."Incoming Document Entry No.";
        Link."Inc. Doc. Line No." := IncomingDocumentAttachment."Line No.";
        Link."Offloaded At" := CurrentDateTime();
        Link."Offloaded By" := UserSecurityId();
        Link.Insert(true);


        Clear(IncomingDocumentAttachment.Content);
        IncomingDocumentAttachment.Modify(true);

        ResultData.Add('target', IncomingDocumentTok);
        ResultData.Add('incomingDocumentEntryNo', IncomingDocumentAttachment."Incoming Document Entry No.");
        ResultData.Add('lineNo', IncomingDocumentAttachment."Line No.");
        ResultData.Add('systemId', Format(IncomingDocumentAttachment.SystemId, 0, 4));
        ResultData.Add('storageCode', StorageSetup."Code");
        ResultData.Add('path', StoragePath);
        ResultData.Add('fileName', FileName);
        ResultData.Add('contentLength', Link."Content Size");
        AddDataExchangeResult(Argument, IncomingDocument, DataExchangeTypeCode, Process, ResultData);
        exit(true);
    end;

    /// <summary>
    /// Creates a <c>Document Attachment</c> on any Business Central record — a customer, a vendor,
    /// a fixed asset, a posted document — from one of three content sources: inline base64, a file
    /// already sitting in storage, or an attachment that already exists somewhere else in Business
    /// Central. When the source is a storage file the attachment is born offloaded: it is linked to
    /// the stored file and its local content is cleared, the same end state <see cref="CreateLinked"/>
    /// produces for incoming documents. The other two sources keep the content in the database.
    /// </summary>
    /// <remarks>
    /// The row is written through the base application's own <c>SaveAttachmentFromStream</c>, which
    /// fills the attachment key from the record, gives the file a name that is unique within that
    /// record, imports the content and inserts — in that order, because <c>Document Attachment</c>'s
    /// insert trigger rejects a row that has no file yet. Which tables it can key is decided by
    /// <c>Document Attachment Mgmt</c>; see <see cref="Codeunit.StorageAttachKeySubscr"/> for the
    /// subscriber that widens that set to every table with a single code primary key.
    /// </remarks>
    /// <param name="Argument">The message argument carrying the record address, <c>fileName</c> and one content source; receives the error response.</param>
    /// <param name="ResultData">Out: the success payload describing the new attachment.</param>
    /// <returns>True when the attachment was created; false when an error response was written.</returns>
    procedure CreateForRecord(var Argument: Record "Message Argument ori"; var ResultData: JsonObject): Boolean
    var
        DocumentAttachment: Record "Document Attachment";
        Link: Record "Storage Attachment Link ori";
        StorageSetup: Record "Storage Setup ori";
        TempBlob: Codeunit "Temp Blob";
        Reader: Codeunit "Storage Request Reader ori";
        RecordRef: RecordRef;
        Connector: Interface "Storage Connector ori";
        SourceTarget: Enum "Storage Attachment Target ori";
        RequestJson: JsonObject;
        SourceSystemId: Guid;
        FromStorage: Boolean;
        ContentInStream: InStream;
        FileName: Text;
        SourceFileName: Text;
        StoragePath: Text;
        CaptureKind: Enum "Storage Capture Kind ori";
        CapturedAt: DateTime;
        CaptureCaption: Text;
        CaptureGiven: Boolean;
    begin
        RequestJson := Argument.GetRequestJson();
        ReadRecordAddress(Argument, RequestJson, RecordRef);
        ReadContentSource(Argument, RequestJson, TempBlob, StorageSetup, Connector, StoragePath, SourceTarget, SourceSystemId, FromStorage);
        Reader.ReadText(Argument, RequestJson, 'fileName', false, FileName);
        ReadCaptureMeta(Argument, RequestJson, CaptureKind, CapturedAt, CaptureCaption, CaptureGiven);
        if Reader.RespondIfErrors(Argument) then
            exit(false);

        if not LoadContent(Argument, TempBlob, StorageSetup, Connector, StoragePath, SourceTarget, SourceSystemId, FromStorage, SourceFileName) then
            exit(false);

        // fileName is optional only when copying an attachment that already carries one.
        if FileName = '' then
            FileName := SourceFileName;
        if FileName = '' then begin
            Reader.ReadText(Argument, RequestJson, 'fileName', true, FileName);
            Reader.RespondIfErrors(Argument);
            exit(false);
        end;

        CheckAttachmentFileName(Argument, FileName);
        if Reader.RespondIfErrors(Argument) then
            exit(false);
        if Reader.RespondIfTablePermissionDenied(Argument, Database::"Document Attachment", true) then begin
            RecordRef.Close();
            exit(false);
        end;
        CheckImageContent(Argument, TempBlob, FileName, ContentParameterName(RequestJson, FromStorage));
        if Reader.RespondIfErrors(Argument) then begin
            RecordRef.Close();
            exit(false);
        end;
        if FromStorage then begin
            CheckNativePathLength(Argument, Database::"Document Attachment", StorageSetup.Code, StoragePath, 'path');
            if Reader.RespondIfErrors(Argument) then
                exit(false);
        end;
        TempBlob.CreateInStream(ContentInStream);
        DocumentAttachment.Init();
        DocumentAttachment.SaveAttachmentFromStream(ContentInStream, RecordRef, FileName);
        RaiseIfNoAttachmentKey(Argument, DocumentAttachment, RecordRef.Number());
        RecordRef.Close();

        if FromStorage then begin
            Link.Init();
            Link."Table ID" := Database::"Document Attachment";
            Link."Record System Id" := DocumentAttachment.SystemId;
            Link."Storage Code" := StorageSetup."Code";
            Link."Storage Path" := CopyStr(StoragePath, 1, MaxStrLen(Link."Storage Path"));
            Link."File Name" := CopyStr(FileName, 1, MaxStrLen(Link."File Name"));
            Link."Content Size" := TempBlob.Length();
            Link."Offloaded At" := CurrentDateTime();
            Link."Offloaded By" := UserSecurityId();
            Link.Insert(true);

            Clear(DocumentAttachment."Document Reference ID");
            DocumentAttachment.Modify(true);
            SetNativeExternalStorageFields(DocumentAttachment.SystemId, StorageSetup.Code, StoragePath);
        end;

        AddDocumentAttachmentResult(DocumentAttachment, TempBlob, FromStorage, ResultData);
        if FromStorage then begin
            ResultData.Add('storageCode', StorageSetup."Code");
            ResultData.Add('path', StoragePath);
        end;
        if CaptureGiven then
            StoreCaptureMeta(DocumentAttachment.SystemId, CaptureKind, CapturedAt, CaptureCaption, TempBlob.Length(), ResultData);
        exit(true);
    end;

    /// <summary>Creates a document attachment from pre-assembled content (used by CommitToRecord).</summary>
    /// <param name="Argument">The message argument carrying the record address and optional <c>fileName</c>; receives the error response.</param>
    /// <param name="TempBlob">The assembled content.</param>
    /// <param name="SessionFileName">The file name given when the upload began; used when the request has none.</param>
    /// <param name="ResultData">Out: the success payload describing the new attachment.</param>
    /// <returns>True when the attachment was created; false when an error response was written.</returns>
    procedure CreateForRecordFromBlob(var Argument: Record "Message Argument ori"; var TempBlob: Codeunit "Temp Blob"; SessionFileName: Text; var ResultData: JsonObject): Boolean
    var
        DocumentAttachment: Record "Document Attachment";
        Reader: Codeunit "Storage Request Reader ori";
        RecordRef: RecordRef;
        RequestJson: JsonObject;
        ContentInStream: InStream;
        FileName: Text;
        CaptureKind: Enum "Storage Capture Kind ori";
        CapturedAt: DateTime;
        CaptureCaption: Text;
        CaptureGiven: Boolean;
    begin
        RequestJson := Argument.GetRequestJson();
        ReadRecordAddress(Argument, RequestJson, RecordRef);
        Reader.ReadText(Argument, RequestJson, 'fileName', SessionFileName = '', FileName);
        if FileName = '' then
            FileName := SessionFileName;
        ReadCaptureMeta(Argument, RequestJson, CaptureKind, CapturedAt, CaptureCaption, CaptureGiven);
        if Reader.RespondIfErrors(Argument) then
            exit(false);

        CheckAttachmentFileName(Argument, FileName);
        if Reader.RespondIfErrors(Argument) then
            exit(false);
        if Reader.RespondIfTablePermissionDenied(Argument, Database::"Document Attachment", true) then begin
            RecordRef.Close();
            exit(false);
        end;
        CheckImageContent(Argument, TempBlob, FileName, 'fileName');
        if Reader.RespondIfErrors(Argument) then begin
            RecordRef.Close();
            exit(false);
        end;
        TempBlob.CreateInStream(ContentInStream);
        DocumentAttachment.Init();
        DocumentAttachment.SaveAttachmentFromStream(ContentInStream, RecordRef, FileName);
        RaiseIfNoAttachmentKey(Argument, DocumentAttachment, RecordRef.Number());
        RecordRef.Close();

        AddDocumentAttachmentResult(DocumentAttachment, TempBlob, false, ResultData);
        if CaptureGiven then
            StoreCaptureMeta(DocumentAttachment.SystemId, CaptureKind, CapturedAt, CaptureCaption, TempBlob.Length(), ResultData);
        exit(true);
    end;

    /// <summary>
    /// Lists the document attachments of one record with their capture metadata (Storage.Attachment.ListForRecord, #238).
    /// Rows are sorted newest first by <c>Captured At</c>, else the attachment's <c>SystemCreatedAt</c>, and paged with
    /// <c>skip</c>/<c>take</c>. Reads only the record, <c>Document Attachment</c>, the app's link and metadata tables,
    /// <c>User</c> (guarded, falls back to an empty name) and <c>Tenant Media</c> (guarded, falls back to a null size).
    /// No storage connector is called and offloaded content is never fetched.
    /// </summary>
    /// <param name="Argument">The message argument carrying the record address, optional <c>kind</c>, <c>skip</c> and <c>take</c>; receives the error response.</param>
    /// <param name="ResultData">Out: <c>attachments</c>, <c>noOfRecords</c>, <c>summary</c> and <c>nextSteps</c>.</param>
    /// <returns>True when the list was built; false when an error response was written.</returns>
    procedure ListForRecord(var Argument: Record "Message Argument ori"; var ResultData: JsonObject): Boolean
    var
        DocumentAttachment: Record "Document Attachment";
        TempSortBuffer: Record "Storage Attach. Meta ori" temporary;
        Meta: Record "Storage Attach. Meta ori";
        Reader: Codeunit "Storage Request Reader ori";
        RecordRef: RecordRef;
        RequestJson: JsonObject;
        Rows: JsonArray;
        NextSteps: JsonArray;
        KindFilter: Enum "Storage Capture Kind ori";
        KindGiven: Boolean;
        HasMeta: Boolean;
        AnyOffloaded: Boolean;
        Skip: Integer;
        Take: Integer;
        Position: Integer;
        TableCaption: Text;
        ListSummaryLbl: Label '%1 of %2 attachments on %3 %4.', Comment = '%1 = rows returned, %2 = total rows, %3 = table caption, %4 = record key, is-IS=%1 af %2 viðhengjum á %3 %4.';
        FileGetNextStepLbl: Label 'Offloaded rows: read the content with Storage.File.Get using the storage path of the attachment.', Comment = 'is-IS=Útvistaðar færslur: lestu innihaldið með Storage.File.Get og geymsluslóð viðhengisins.';
        ListMoreNextStepLbl: Label 'More rows exist: send skip %1 to read the next page.', Comment = '%1 = next skip value, is-IS=Fleiri færslur eru til: sendu skip %1 til að lesa næstu síðu.';
        TakeRangeErr: Label 'Parameter "take" must be between 1 and 1000.', Comment = 'is-IS=Færibreytan "take" verður að vera á bilinu 1 til 1000.';
        TakeExpectedLbl: Label 'an integer from 1 to 1000', Comment = 'is-IS=heiltala frá 1 til 1000';
        TakeNextStepLbl: Label 'Send take 1000 or less and page with skip.', Comment = 'is-IS=Sendu take 1000 eða minna og flettu með skip.';
    begin
        RequestJson := Argument.GetRequestJson();
        ReadRecordAddress(Argument, RequestJson, RecordRef);
        KindGiven := ReadCaptureKind(Argument, RequestJson, KindFilter);
        Skip := 0;
        Reader.ReadNonNegativeInteger(Argument, RequestJson, 'skip', false, Skip);
        Take := 100;
        if Reader.ReadInteger(Argument, RequestJson, 'take', false, Take) then
            if (Take < 1) or (Take > 1000) then
                Argument.AddError("Bifrost Error Code ori"::InvalidParameter, TakeRangeErr, 'take', Format(Take, 0, 9), TakeExpectedLbl, TakeNextStepLbl);
        if Reader.RespondIfErrors(Argument) then
            exit(false);
        if Reader.RespondIfTablePermissionDenied(Argument, Database::"Document Attachment", false) then begin
            RecordRef.Close();
            exit(false);
        end;

        DocumentAttachment.InitFieldsFromRecRef(RecordRef);
        DocumentAttachment.SetRange("Table ID", DocumentAttachment."Table ID");
        DocumentAttachment.SetRange("No.", DocumentAttachment."No.");
        DocumentAttachment.SetRange("Document Type", DocumentAttachment."Document Type");
        DocumentAttachment.SetRange("Line No.", DocumentAttachment."Line No.");
        TableCaption := RecordRef.Caption();
        RecordRef.Close();
        if DocumentAttachment.FindSet() then
            repeat
                HasMeta := Meta.Get(DocumentAttachment.SystemId);
                if (not KindGiven) or (HasMeta and (Meta.Kind = KindFilter)) then begin
                    TempSortBuffer.Init();
                    TempSortBuffer."Attachment System Id" := DocumentAttachment.SystemId;
                    TempSortBuffer."Captured At" := DocumentAttachment.SystemCreatedAt;
                    if HasMeta and (Meta."Captured At" <> 0DT) then
                        TempSortBuffer."Captured At" := Meta."Captured At";
                    TempSortBuffer.Insert();
                end;
            until DocumentAttachment.Next() = 0;

        TempSortBuffer.SetCurrentKey("Captured At");
        TempSortBuffer.Ascending(false);
        if TempSortBuffer.FindSet() then
            repeat
                Position += 1;
                if (Position > Skip) and (Position - Skip <= Take) then begin
                    DocumentAttachment.GetBySystemId(TempSortBuffer."Attachment System Id");
                    Rows.Add(AttachmentListRow(DocumentAttachment, AnyOffloaded));
                end;
            until TempSortBuffer.Next() = 0;

        ResultData.Add('attachments', Rows);
        ResultData.Add('noOfRecords', TempSortBuffer.Count());
        ResultData.Add('summary', StrSubstNo(ListSummaryLbl, Rows.Count(), TempSortBuffer.Count(), TableCaption, DocumentAttachment.GetFilter("No.")));
        if AnyOffloaded then
            NextSteps.Add(FileGetNextStepLbl);
        if Take < TempSortBuffer.Count() - Skip then
            NextSteps.Add(StrSubstNo(ListMoreNextStepLbl, Skip + Take));
        ResultData.Add('nextSteps', NextSteps);
        exit(true);
    end;

    local procedure AttachmentListRow(DocumentAttachment: Record "Document Attachment"; var AnyOffloaded: Boolean) Row: JsonObject
    var
        Link: Record "Storage Attachment Link ori";
        Meta: Record "Storage Attach. Meta ori";
        NullValue: JsonValue;
        CapturedById: Guid;
        HasMeta: Boolean;
        Offloaded: Boolean;
        SizeBytes: Integer;
    begin
        NullValue.SetValueToNull();
        HasMeta := Meta.Get(DocumentAttachment.SystemId);
        Link.SetLoadFields("Content Size");
        Offloaded := Link.Get(Database::"Document Attachment", DocumentAttachment.SystemId);
        AnyOffloaded := AnyOffloaded or Offloaded;

        Row.Add('attachmentId', DocumentAttachment.ID);
        Row.Add('systemId', Format(DocumentAttachment.SystemId, 0, 4));
        Row.Add('fileName', ComposeFileName(DocumentAttachment."File Name", DocumentAttachment."File Extension"));
        if HasMeta then
            Row.Add('kind', CaptureKindName(Meta.Kind))
        else
            Row.Add('kind', '');
        if Offloaded then
            Row.Add('sizeBytes', Link."Content Size")
        else
            if HasMeta and (Meta."Size Bytes" > 0) then
                Row.Add('sizeBytes', Meta."Size Bytes")
            else
                if TryLocalMediaSize(DocumentAttachment, SizeBytes) then
                    Row.Add('sizeBytes', SizeBytes)
                else
                    Row.Add('sizeBytes', NullValue);
        if HasMeta and (Meta."Captured At" <> 0DT) then
            Row.Add('capturedAt', Format(Meta."Captured At", 0, 9))
        else
            Row.Add('capturedAt', NullValue);
        if HasMeta then
            CapturedById := Meta."Captured By"
        else
            CapturedById := DocumentAttachment.SystemCreatedBy;
        Row.Add('capturedById', Format(CapturedById, 0, 4));
        Row.Add('capturedBy', UserNameOf(CapturedById));
        if HasMeta then
            Row.Add('caption', Meta.Caption)
        else
            Row.Add('caption', '');
        Row.Add('offloaded', Offloaded);
    end;

    /// <summary>Content length of a local attachment from Tenant Media; false when the caller cannot read it or there is none.</summary>
    local procedure TryLocalMediaSize(DocumentAttachment: Record "Document Attachment"; var SizeBytes: Integer): Boolean
    var
        TenantMedia: Record "Tenant Media";
    begin
        SizeBytes := 0;
        // Check the permission first: even Media.HasValue() reads Tenant Media.
        if not TenantMedia.ReadPermission() then
            exit(false);
        if IsNullGuid(DocumentAttachment."Document Reference ID".MediaId()) then
            exit(false);
        TenantMedia.SetLoadFields(Content);
        if not TenantMedia.Get(DocumentAttachment."Document Reference ID".MediaId()) then
            exit(false);
        TenantMedia.CalcFields(Content);
        SizeBytes := TenantMedia.Content.Length();
        exit(true);
    end;

    /// <summary>The user name of a user security id; empty when the caller cannot read User or the user does not exist.</summary>
    local procedure UserNameOf(UserSecurityIdValue: Guid): Text
    var
        User: Record User;
    begin
        if IsNullGuid(UserSecurityIdValue) then
            exit('');
        if not User.ReadPermission() then
            exit('');
        User.SetLoadFields("User Name");
        if not User.Get(UserSecurityIdValue) then
            exit('');
        exit(User."User Name");
    end;

    /// <summary>
    /// Reads the optional capture keys <c>kind</c>, <c>capturedAt</c> (ISO 8601) and <c>caption</c> of a create request.
    /// Problems are collected on the argument so they are answered before any write.
    /// </summary>
    local procedure ReadCaptureMeta(var Argument: Record "Message Argument ori"; RequestJson: JsonObject; var CaptureKind: Enum "Storage Capture Kind ori"; var CapturedAt: DateTime; var CaptureCaption: Text; var Given: Boolean)
    var
        Meta: Record "Storage Attach. Meta ori";
        Reader: Codeunit "Storage Request Reader ori";
        CapturedAtText: Text;
        CapturedAtErr: Label 'Parameter "capturedAt" value "%1" is not an ISO 8601 date and time.', Comment = '%1 = value received, is-IS=Gildið "%1" í færibreytunni "capturedAt" er ekki dagsetning og tími á ISO 8601 sniði.';
        CapturedAtExpectedLbl: Label 'an ISO 8601 date and time, e.g. 2026-12-11T08:30:00Z', Comment = 'is-IS=dagsetning og tími á ISO 8601 sniði, t.d. 2026-12-11T08:30:00Z';
        CapturedAtNextStepLbl: Label 'Send capturedAt as an ISO 8601 date and time, or omit it.', Comment = 'is-IS=Sendu capturedAt sem dagsetningu og tíma á ISO 8601 sniði, eða slepptu því.';
    begin
        Given := false;
        CapturedAt := 0DT;
        if ReadCaptureKind(Argument, RequestJson, CaptureKind) then
            Given := true;
        if Reader.ReadText(Argument, RequestJson, 'capturedAt', false, CapturedAtText) then
            if CapturedAtText <> '' then begin
                Given := true;
                if not Evaluate(CapturedAt, CapturedAtText, 9) then
                    Argument.AddError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(CapturedAtErr, CapturedAtText), 'capturedAt', CapturedAtText, CapturedAtExpectedLbl, CapturedAtNextStepLbl);
            end;
        if RequestJson.Contains('caption') then
            if Reader.ReadText(Argument, RequestJson, 'caption', false, CaptureCaption) then
                if CaptureCaption <> '' then begin
                    Given := true;
                    Reader.CheckTextLength(Argument, 'caption', CaptureCaption, MaxStrLen(Meta.Caption));
                end;
    end;

    /// <summary>Reads the optional <c>kind</c> key; an unknown name adds <c>InvalidParameter</c>.</summary>
    /// <returns>True when a valid kind was sent.</returns>
    local procedure ReadCaptureKind(var Argument: Record "Message Argument ori"; RequestJson: JsonObject; var CaptureKind: Enum "Storage Capture Kind ori"): Boolean
    var
        Reader: Codeunit "Storage Request Reader ori";
        KindText: Text;
        KindName: Text;
        Index: Integer;
        KindErr: Label 'Parameter "kind" value "%1" is not a known kind.', Comment = '%1 = value received, is-IS=Gildið "%1" í færibreytunni "kind" er ekki þekkt tegund.';
        KindExpectedLbl: Label 'photo, signature, document or voiceNote', Comment = 'is-IS=photo, signature, document eða voiceNote';
        KindNextStepLbl: Label 'Send kind photo, signature, document or voiceNote, or omit it.', Comment = 'is-IS=Sendu kind photo, signature, document eða voiceNote, eða slepptu því.';
    begin
        CaptureKind := CaptureKind::" ";
        if not Reader.ReadText(Argument, RequestJson, 'kind', false, KindText) then
            exit(false);
        if KindText = '' then
            exit(false);
        for Index := 1 to CaptureKind.Names().Count() do begin
            KindName := CaptureKind.Names().Get(Index);
            if (KindName <> ' ') and (LowerCase(KindName) = LowerCase(KindText)) then begin
                CaptureKind := Enum::"Storage Capture Kind ori".FromInteger(CaptureKind.Ordinals().Get(Index));
                exit(true);
            end;
        end;
        Argument.AddError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(KindErr, KindText), 'kind', KindText, KindExpectedLbl, KindNextStepLbl);
        exit(false);
    end;

    /// <summary>Inserts the capture metadata row of a new document attachment and echoes the stored keys.</summary>
    local procedure StoreCaptureMeta(AttachmentSystemId: Guid; CaptureKind: Enum "Storage Capture Kind ori"; CapturedAt: DateTime; CaptureCaption: Text; SizeBytes: Integer; var ResultData: JsonObject)
    var
        Meta: Record "Storage Attach. Meta ori";
        NullValue: JsonValue;
    begin
        Meta.Init();
        Meta."Attachment System Id" := AttachmentSystemId;
        Meta.Kind := CaptureKind;
        Meta."Captured At" := CapturedAt;
        Meta."Captured By" := UserSecurityId();
        Meta.Caption := CopyStr(CaptureCaption, 1, MaxStrLen(Meta.Caption));
        Meta."Size Bytes" := SizeBytes;
        Meta.Insert(true);

        NullValue.SetValueToNull();
        ResultData.Add('kind', CaptureKindName(CaptureKind));
        if CapturedAt <> 0DT then
            ResultData.Add('capturedAt', Format(CapturedAt, 0, 9))
        else
            ResultData.Add('capturedAt', NullValue);
        ResultData.Add('caption', Meta.Caption);
    end;

    local procedure CaptureKindName(CaptureKind: Enum "Storage Capture Kind ori"): Text
    begin
        if CaptureKind = CaptureKind::" " then
            exit('');
        exit(CaptureKind.Names().Get(CaptureKind.Ordinals().IndexOf(CaptureKind.AsInteger())));
    end;

    /// <summary>Deletes the capture metadata of a deleted document attachment.</summary>
    /// <param name="AttachmentSystemId">The SystemId of the deleted attachment.</param>
    internal procedure DeleteCaptureMeta(AttachmentSystemId: Guid)
    var
        Meta: Record "Storage Attach. Meta ori";
    begin
        if Meta.Get(AttachmentSystemId) then
            Meta.Delete();
    end;

    /// <summary>Creates an incoming document attachment from pre-assembled content (used by CommitToRecord).</summary>
    /// <param name="Argument">The message argument carrying optional <c>fileName</c>, <c>description</c> and <c>incomingDocumentEntryNo</c>; receives the error response.</param>
    /// <param name="TempBlob">The assembled content.</param>
    /// <param name="SessionFileName">The file name given when the upload began; used when the request has none.</param>
    /// <param name="ResultData">Out: the success payload describing the new attachment.</param>
    /// <returns>True when the attachment was created; false when an error response was written.</returns>
    procedure CreateIncomingFromBlob(var Argument: Record "Message Argument ori"; var TempBlob: Codeunit "Temp Blob"; SessionFileName: Text; var ResultData: JsonObject): Boolean
    var
        IncomingDocument: Record "Incoming Document";
        IncomingDocumentAttachment: Record "Incoming Document Attachment";
        Reader: Codeunit "Storage Request Reader ori";
        RequestJson: JsonObject;
        ContentInStream: InStream;
        FileName: Text;
        Description: Text;
        Extension: Text;
        EntryNo: Integer;
        DataExchangeTypeCode: Code[20];
        VendorNo: Code[20];
        Process: Boolean;
    begin
        RequestJson := Argument.GetRequestJson();
        Reader.ReadText(Argument, RequestJson, 'fileName', SessionFileName = '', FileName);
        if FileName = '' then
            FileName := SessionFileName;
        CheckAttachmentFileName(Argument, FileName);
        Reader.ReadText(Argument, RequestJson, 'description', false, Description);
        Reader.ReadNonNegativeInteger(Argument, RequestJson, 'incomingDocumentEntryNo', false, EntryNo);
        ReadDataExchangeRequest(Argument, RequestJson, DataExchangeTypeCode, Process, VendorNo);
        if Reader.RespondIfErrors(Argument) then
            exit(false);
        if Reader.RespondIfTablePermissionDenied(Argument, Database::"Incoming Document", true) then
            exit(false);

        if EntryNo <> 0 then
            if not IncomingDocument.Get(EntryNo) then begin
                RespondRecordNotFound(Argument, Database::"Incoming Document", Format(EntryNo, 0, 9), 'incomingDocumentEntryNo');
                exit(false);
            end;
        if EntryNo = 0 then begin
            if Description = '' then
                Description := FileName;
            EntryNo := IncomingDocument.CreateIncomingDocument(CopyStr(Description, 1, 100), '');
            IncomingDocument.Get(EntryNo);
        end;
        ApplyDataExchangeToIncomingDocument(IncomingDocument, DataExchangeTypeCode, VendorNo);

        Extension := FileExtensionOf(FileName);
        TempBlob.CreateInStream(ContentInStream);
        IncomingDocument.AddAttachmentFromStream(IncomingDocumentAttachment, FileName, Extension, ContentInStream);

        ResultData.Add('target', IncomingDocumentTok);
        ResultData.Add('incomingDocumentEntryNo', IncomingDocumentAttachment."Incoming Document Entry No.");
        ResultData.Add('lineNo', IncomingDocumentAttachment."Line No.");
        ResultData.Add('systemId', Format(IncomingDocumentAttachment.SystemId, 0, 4));
        ResultData.Add('fileName', FileName);
        ResultData.Add('contentLength', TempBlob.Length());
        ResultData.Add('offloaded', false);
        AddDataExchangeResult(Argument, IncomingDocument, DataExchangeTypeCode, Process, ResultData);
        exit(true);
    end;

    /// <summary>
    /// Creates a document or incoming-document attachment from the caller's Foundation staging row and offloads
    /// it to storage in one call (Storage.Attachment.CreateFromStaging). Request problems are answered before the
    /// staging row is taken; every problem after the Take is raised, so the transaction rolls back and the
    /// staging row is kept.
    /// </summary>
    /// <param name="Argument">The message argument carrying the request; receives the error response.</param>
    /// <param name="ResultData">Out: the success payload describing the new offloaded attachment.</param>
    /// <returns>True when the attachment was created and offloaded; false when an error response was written.</returns>
    procedure CreateFromStaging(var Argument: Record "Message Argument ori"; var ResultData: JsonObject): Boolean
    var
        DocumentAttachment: Record "Document Attachment";
        IncomingDocument: Record "Incoming Document";
        IncomingDocumentAttachment: Record "Incoming Document Attachment";
        Link: Record "Storage Attachment Link ori";
        StorageSetup: Record "Storage Setup ori";
        Staging: Codeunit "Blob Staging ori";
        TempBlob: Codeunit "Temp Blob";
        Reader: Codeunit "Storage Request Reader ori";
        RequestMgt: Codeunit "Storage Request Mgt ori";
        RecordRef: RecordRef;
        Connector: Interface "Storage Connector ori";
        Target: Enum "Storage Attachment Target ori";
        RequestJson: JsonObject;
        ContentInStream: InStream;
        StagingId: Guid;
        RecSystemId: Guid;
        NoContentTypes: List of [Text];
        TargetText: Text;
        FileName: Text;
        StagedFileName: Text;
        StagedContentType: Text;
        FolderPath: Text;
        Description: Text;
        Path: Text;
        TableId: Integer;
        EntryNo: Integer;
        LineNo: Integer;
        Existing: Boolean;
        RecordOpen: Boolean;
        RefusedAfterTakeErr: Label 'The attachment could not be created. Nothing was written and the staging row is kept.', Comment = 'is-IS=Ekki tókst að búa til viðhengið. Ekkert var skrifað og bráðabirgðafærslan er óbreytt.';
    begin
        RequestJson := Argument.GetRequestJson();
        RequestMgt.ReadSetup(Argument, RequestJson, StorageSetup, Connector);
        Reader.ReadGuid(Argument, RequestJson, 'stagingId', true, StagingId);
        Reader.ReadText(Argument, RequestJson, 'target', false, TargetText);
        case TargetText of
            '', DocumentAttachmentTok:
                Target := Target::DocumentAttachment;
            IncomingDocumentTok:
                Target := Target::IncomingDocument;
            else
                Argument.AddError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(UnknownTargetErr, 'target', TargetText), 'target', TargetText, TargetExpectedLbl, TargetNextStepLbl);
        end;
        Reader.ReadPath(Argument, RequestJson, 'folderPath', false, FolderPath);
        Reader.ReadText(Argument, RequestJson, 'fileName', false, FileName);
        if FileName <> '' then
            CheckAttachmentFileName(Argument, FileName);
        RequestMgt.ReadExpectedSingleCount(Argument, RequestJson);
        if Target = Target::DocumentAttachment then
            RecordOpen := ReadRecordAddress(Argument, RequestJson, RecordRef)
        else begin
            Reader.ReadText(Argument, RequestJson, 'description', false, Description);
            Reader.ReadNonNegativeInteger(Argument, RequestJson, 'incomingDocumentEntryNo', false, EntryNo);
        end;
        if Reader.RespondIfErrors(Argument) then
            exit(false);
        TableId := TableIdForTarget(Target);
        if Target = Target::IncomingDocument then begin
            if Reader.RespondIfTablePermissionDenied(Argument, Database::"Incoming Document", true) then
                exit(false);
            if EntryNo <> 0 then
                if not IncomingDocument.Get(EntryNo) then begin
                    RespondRecordNotFound(Argument, Database::"Incoming Document", Format(EntryNo, 0, 9), 'incomingDocumentEntryNo');
                    exit(false);
                end;
        end;
        if Reader.RespondIfTablePermissionDenied(Argument, TableId, true) then
            exit(false);
        if Reader.RespondIfTablePermissionDenied(Argument, Database::"Storage Attachment Link ori", true) then
            exit(false);
        if not Staging.Exists(StagingId) then begin
            RequestMgt.RespondStagingNotFound(Argument, StagingId);
            exit(false);
        end;

        // From here every refusal is raised, so the Take and all database writes roll back.
        if not RequestMgt.TakeStaging(Argument, StagingId, TempBlob, StagedFileName) then
            exit(false);
        if FileName = '' then begin
            Staging.NormalizeMetadata(StagedContentType, StagedFileName, NoContentTypes);
            FileName := StagedFileName;
            CheckAttachmentFileName(Argument, FileName);
            if Argument.HasCollectedErrors() then
                Argument.RaiseCollectedErrors("Bifrost Error Code ori"::InvalidParameter, RefusedAfterTakeErr);
        end;

        if Target = Target::DocumentAttachment then begin
            CheckImageContent(Argument, TempBlob, FileName, 'stagingId');
            if Argument.HasCollectedErrors() then
                Argument.RaiseCollectedErrors("Bifrost Error Code ori"::InvalidParameterFormat, RefusedAfterTakeErr);
        end;

        TempBlob.CreateInStream(ContentInStream);
        if Target = Target::DocumentAttachment then begin
            DocumentAttachment.Init();
            DocumentAttachment.SaveAttachmentFromStream(ContentInStream, RecordRef, FileName);
            RaiseIfNoAttachmentKey(Argument, DocumentAttachment, RecordRef.Number());
            RecSystemId := DocumentAttachment.SystemId;
        end else begin
            if EntryNo = 0 then begin
                if Description = '' then
                    Description := FileName;
                EntryNo := IncomingDocument.CreateIncomingDocument(CopyStr(Description, 1, 100), '');
                IncomingDocument.Get(EntryNo);
            end;
            IncomingDocument.AddAttachmentFromStream(IncomingDocumentAttachment, FileName, FileExtensionOf(FileName), ContentInStream);
            RecSystemId := IncomingDocumentAttachment.SystemId;
            LineNo := IncomingDocumentAttachment."Line No.";
        end;
        if RecordOpen then
            RecordRef.Close();

        Path := BuildPath(Target, TableId, RecSystemId, FileName, EntryNo, FolderPath);
        Reader.CheckStoragePath(Argument, StorageSetup, 'path', Path, false);
        CheckNativePathLength(Argument, TableId, StorageSetup.Code, Path, 'path');
        if not Argument.HasCollectedErrors() then
            RequestMgt.CollectWriteDestinationErrors(Argument, StorageSetup, Connector, Path, 'path', Existing);
        if Argument.HasCollectedErrors() then
            Argument.RaiseCollectedErrors("Bifrost Error Code ori"::PreconditionFailed, RefusedAfterTakeErr);

        // Database writes first, the external upload last: a failed upload rolls back the link, the
        // attachment and the Take, so the staging row is kept and no attachment is left behind.
        Link.Init();
        Link."Table ID" := TableId;
        Link."Record System Id" := RecSystemId;
        Link."Storage Code" := StorageSetup."Code";
        Link."Storage Path" := CopyStr(Path, 1, MaxStrLen(Link."Storage Path"));
        Link."File Name" := CopyStr(FileName, 1, MaxStrLen(Link."File Name"));
        Link."Content Size" := TempBlob.Length();
        Link."Created Storage File" := not Existing;
        Link."Inc. Doc. Entry No." := EntryNo;
        Link."Inc. Doc. Line No." := LineNo;
        Link."Offloaded At" := CurrentDateTime();
        Link."Offloaded By" := UserSecurityId();
        Link.Insert(true);

        ClearAttachment(Target, RecSystemId);
        if Target = Target::DocumentAttachment then
            SetNativeExternalStorageFields(RecSystemId, StorageSetup.Code, Path);
        Connector.CreateFile(StorageSetup, Path, TempBlob);
        EventReporter.FileArrived(StorageSetup, Path, TempBlob.Length());

        if Target = Target::DocumentAttachment then
            AddDocumentAttachmentResult(DocumentAttachment, TempBlob, true, ResultData)
        else begin
            ResultData.Add('target', IncomingDocumentTok);
            ResultData.Add('incomingDocumentEntryNo', EntryNo);
            ResultData.Add('lineNo', LineNo);
            ResultData.Add('systemId', Format(RecSystemId, 0, 4));
            ResultData.Add('fileName', FileName);
            ResultData.Add('contentLength', TempBlob.Length());
            ResultData.Add('offloaded', true);
        end;
        ResultData.Add('storageCode', StorageSetup."Code");
        ResultData.Add('path', Path);
        ResultData.Add('stagingId', Format(StagingId, 0, 4));
        exit(true);
    end;

    local procedure ReadDataExchangeRequest(var Argument: Record "Message Argument ori"; RequestJson: JsonObject; var DataExchangeTypeCode: Code[20]; var Process: Boolean; var VendorNo: Code[20])
    var
        DataExchangeType: Record "Data Exchange Type";
        Vendor: Record Vendor;
        Reader: Codeunit "Storage Request Reader ori";
        TypeText: Text;
        VendorText: Text;
    begin
        Clear(DataExchangeTypeCode);
        Process := false;
        Clear(VendorNo);
        Reader.ReadText(Argument, RequestJson, 'dataExchangeType', false, TypeText);
        Reader.ReadBoolean(Argument, RequestJson, 'process', false, Process);
        Reader.ReadText(Argument, RequestJson, 'vendorNo', false, VendorText);
        if StrLen(TypeText) > MaxStrLen(DataExchangeTypeCode) then
            Argument.AddError("Bifrost Error Code ori"::InvalidParameterFormat, DataExchangeTypeTooLongErr, 'dataExchangeType', TypeText, Code20ExpectedLbl, ShortenCodeLbl)
        else
            if TypeText <> '' then begin
                DataExchangeTypeCode := CopyStr(TypeText, 1, MaxStrLen(DataExchangeTypeCode));
                DataExchangeType.SetLoadFields(Code);
                DataExchangeType.ReadIsolation := IsolationLevel::ReadCommitted;
                if not DataExchangeType.Get(DataExchangeTypeCode) then
                    Argument.AddError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(UnknownDataExchangeTypeErr, TypeText), 'dataExchangeType', TypeText, DataExchangeTypeExpectedLbl, SelectDataExchangeTypeLbl);
            end;
        if StrLen(VendorText) > MaxStrLen(VendorNo) then
            Argument.AddError("Bifrost Error Code ori"::InvalidParameterFormat, VendorNoTooLongErr, 'vendorNo', VendorText, Code20ExpectedLbl, ShortenCodeLbl)
        else
            if VendorText <> '' then begin
                VendorNo := CopyStr(VendorText, 1, MaxStrLen(VendorNo));
                if not Vendor.ReadPermission() then
                    Argument.AddError("Bifrost Error Code ori"::PermissionDenied, StrSubstNo(ReadPermissionErr, Database::Vendor), 'vendorNo', VendorText, StrSubstNo(ReadPermissionExpectedLbl, Database::Vendor), StrSubstNo(ReadPermissionNextStepLbl, Database::Vendor))
                else begin
                    Vendor.SetLoadFields("No.");
                    Vendor.ReadIsolation := IsolationLevel::ReadCommitted;
                    if not Vendor.Get(VendorNo) then
                        AddRecordNotFound(Argument, Database::Vendor, VendorText, 'vendorNo');
                end;
            end;
    end;

    local procedure ApplyDataExchangeToIncomingDocument(var IncomingDocument: Record "Incoming Document"; DataExchangeTypeCode: Code[20]; VendorNo: Code[20])
    var
        NeedModify: Boolean;
    begin
        if DataExchangeTypeCode <> '' then begin
            IncomingDocument."Data Exchange Type" := DataExchangeTypeCode;
            NeedModify := true;
        end;
        if VendorNo <> '' then begin
            IncomingDocument."Vendor No." := VendorNo;
            NeedModify := true;
        end;
        if NeedModify then
            IncomingDocument.Modify(true);
    end;

    local procedure AddDataExchangeResult(var Argument: Record "Message Argument ori"; IncomingDocument: Record "Incoming Document"; DataExchangeTypeCode: Code[20]; Process: Boolean; var ResultData: JsonObject)
    var
        RelatedRecordRef: RecordRef;
        ProcessErrors: JsonArray;
        CreatedDocument: JsonObject;
        SavedRequest: JsonObject;
        ProcessRequest: JsonObject;
        RelatedRecord: Variant;
        CreatedSystemId: Guid;
        LastError: Text;
        AppliedDataExchangeTypeCode: Code[20];
        Processed: Boolean;
        EntryNo: Integer;
    begin
        EntryNo := IncomingDocument."Entry No.";
        if Process then begin
            Commit();
            SavedRequest := Argument.GetRequestJson();
            ProcessRequest.Add('incomingDocumentEntryNo', EntryNo);
            Argument.SetRequestJson(ProcessRequest);
            if not Codeunit.Run(Codeunit::"DataExch Inc Doc Proc ori", Argument) then
                LastError := GetLastErrorText();
            Argument.SetRequestJson(SavedRequest);
            if IncomingDocument.Get(EntryNo) then begin
                CollectProcessErrors(IncomingDocument, LastError, ProcessErrors);
                ResultData.Add('incomingDocumentStatus', IncomingDocumentStatusName(IncomingDocument));
                if IncomingDocument."Document No." <> '' then begin
                    Processed := true;
                    CreatedDocument.Add('type', IncomingDocumentTypeName(IncomingDocument));
                    CreatedDocument.Add('no', IncomingDocument."Document No.");
                    if IncomingDocument.GetRecord(RelatedRecord) then begin
                        RelatedRecordRef.GetTable(RelatedRecord);
                        CreatedSystemId := RelatedRecordRef.Field(RelatedRecordRef.SystemIdNo()).Value;
                        CreatedDocument.Add('systemId', Format(CreatedSystemId, 0, 4));
                        RelatedRecordRef.Close();
                    end;
                    ResultData.Add('createdDocument', CreatedDocument);
                end;
            end else
                if LastError <> '' then
                    AddProcessError(ProcessErrors, LastError);
            ResultData.Add('processErrors', ProcessErrors);
        end;
        // Business Central's Data Exch. Type Selector can replace the requested type when an attachment is
        // inserted, so the applied type is read from the document after the attachment and any processing.
        if IncomingDocument.Get(EntryNo) then
            AppliedDataExchangeTypeCode := IncomingDocument."Data Exchange Type";
        if DataExchangeTypeCode <> '' then
            ResultData.Add('requestedDataExchangeType', DataExchangeTypeCode);
        if AppliedDataExchangeTypeCode <> '' then begin
            ResultData.Add('appliedDataExchangeType', AppliedDataExchangeTypeCode);
            ResultData.Add('dataExchangeType', AppliedDataExchangeTypeCode);
        end;
        ResultData.Add('processed', Processed);
    end;

    /// <summary>Reads persisted errors scoped to this incoming document and supplies an actionable fallback.</summary>
    /// <param name="IncomingDocument">The document whose context owns the errors.</param>
    /// <param name="LastError">Raised processing failure when there is no persisted error.</param>
    /// <param name="ProcessErrors">Receives structured code, message and nextStep entries.</param>
    internal procedure CollectProcessErrors(var IncomingDocument: Record "Incoming Document"; LastError: Text; var ProcessErrors: JsonArray)
    var
        ErrorMessage: Record "Error Message";
        FailedErr: Label 'Incoming document processing failed. Inspect the incoming document for details.', Comment = 'is-IS=Úrvinnsla skjals í innleið mistókst. Skoðaðu skjalið í innleið til að fá nánari upplýsingar.';
    begin
        // SaveErrorMessages writes INTO the record buffer; it does not read persisted errors.
        ErrorMessage.SetRange("Context Record ID", IncomingDocument.RecordId);
        ErrorMessage.SetRange("Message Type", ErrorMessage."Message Type"::Error);
        if ErrorMessage.ReadPermission() then
            if ErrorMessage.FindSet() then
                repeat
                    if ErrorMessage."Message" <> '' then
                        AddProcessError(ProcessErrors, ErrorMessage."Message");
                until ErrorMessage.Next() = 0;
        if (ProcessErrors.Count() = 0) and (LastError <> '') then
            AddProcessError(ProcessErrors, LastError);
        if (ProcessErrors.Count() = 0) and (IncomingDocument.Status = IncomingDocument.Status::Failed) then
            AddProcessError(ProcessErrors, FailedErr);
    end;

    local procedure AddProcessError(var ProcessErrors: JsonArray; ErrorText: Text)
    var
        ProcessError: JsonObject;
        NextStepLbl: Label 'Inspect Incoming.Document.Get and correct the data exchange definition or source file, then retry Incoming.Document.Process.', Comment = 'is-IS=Skoðaðu Incoming.Document.Get og leiðréttu gagnaskiptaskilgreininguna eða upprunaskrána og reyndu svo Incoming.Document.Process aftur.';
    begin
        ProcessError.Add('code', 'BusinessCentralError');
        ProcessError.Add('message', ErrorText);
        ProcessError.Add('nextStep', NextStepLbl);
        ProcessErrors.Add(ProcessError);
    end;

    local procedure IncomingDocumentStatusName(IncomingDocument: Record "Incoming Document"): Text
    var
        Status: Enum "Incoming Document Status";
    begin
        Status := IncomingDocument.Status;
        exit(Status.Names().Get(Status.Ordinals().IndexOf(Status.AsInteger())));
    end;

    local procedure IncomingDocumentTypeName(IncomingDocument: Record "Incoming Document"): Text
    var
        DocType: Enum "Incoming Related Document Type";
        Ordinals: List of [Integer];
        Names: List of [Text];
        Index: Integer;
    begin
        DocType := IncomingDocument."Document Type";
        Ordinals := DocType.Ordinals();
        Names := DocType.Names();
        Index := Ordinals.IndexOf(DocType.AsInteger());
        if Index = 0 then
            exit('');
        exit(Names.Get(Index));
    end;

    /// <summary>
    /// Reads an attachment target (<c>DocumentAttachment</c> or <c>IncomingDocument</c>). A missing
    /// target adds <c>MissingParameter</c>; any other text adds <c>InvalidParameter</c>.
    /// </summary>
    /// <param name="Argument">The message argument that collects the problems.</param>
    /// <param name="RequestJson">The request JSON.</param>
    /// <param name="ParameterName">The JSON property to read.</param>
    /// <param name="Target">Out: the target.</param>
    /// <returns>True when the target is usable.</returns>
    procedure ReadTarget(var Argument: Record "Message Argument ori"; RequestJson: JsonObject; ParameterName: Text; var Target: Enum "Storage Attachment Target ori"): Boolean
    var
        Reader: Codeunit "Storage Request Reader ori";
        TargetText: Text;
    begin
        if not Reader.ReadText(Argument, RequestJson, ParameterName, true, TargetText) then
            exit(false);
        case TargetText of
            DocumentAttachmentTok:
                Target := Target::DocumentAttachment;
            IncomingDocumentTok:
                Target := Target::IncomingDocument;
            else begin
                Argument.AddError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(UnknownTargetErr, ParameterName, TargetText), ParameterName, TargetText, TargetExpectedLbl, TargetNextStepLbl);
                exit(false);
            end;
        end;
        exit(true);
    end;

    /// <summary>
    /// Reads the table (<c>tableId</c> or <c>tableName</c>) and the record (<c>recordSystemId</c> or
    /// <c>no</c>) an attachment belongs to and positions <paramref name="RecordRef"/> on it.
    /// <c>recordSystemId</c> works for every table; <c>no</c> is the convenience path for master
    /// records, whose primary key is one code field. Problems are collected on the argument.
    /// </summary>
    local procedure ReadRecordAddress(var Argument: Record "Message Argument ori"; RequestJson: JsonObject; var RecordRef: RecordRef): Boolean
    var
        Reader: Codeunit "Storage Request Reader ori";
        FieldRef: FieldRef;
        KeyRef: KeyRef;
        RecSystemId: Guid;
        AttachmentNo: Code[20];
        TableId: Integer;
        TableParameter: Text;
        NoText: Text;
    begin
        if not ReadTableId(Argument, RequestJson, TableId, TableParameter) then begin
            // The record cannot be looked up without its table, but its identifiers can still be checked.
            Reader.ReadGuid(Argument, RequestJson, 'recordSystemId', false, RecSystemId);
            exit(false);
        end;

        RecordRef.Open(TableId);
        if not RecordRef.ReadPermission() then begin
            Argument.AddError("Bifrost Error Code ori"::PermissionDenied, StrSubstNo(ReadPermissionErr, TableId), TableParameter, Format(TableId, 0, 9), StrSubstNo(ReadPermissionExpectedLbl, TableId), StrSubstNo(ReadPermissionNextStepLbl, TableId));
            exit(false);
        end;

        if not Reader.ReadGuid(Argument, RequestJson, 'recordSystemId', false, RecSystemId) then
            exit(false);
        if not IsNullGuid(RecSystemId) then begin
            if RecordRef.GetBySystemId(RecSystemId) then
                exit(true);
            AddRecordNotFound(Argument, TableId, Format(RecSystemId, 0, 4), 'recordSystemId');
            exit(false);
        end;

        Reader.ReadText(Argument, RequestJson, 'no', false, NoText);
        if NoText = '' then begin
            Argument.AddError("Bifrost Error Code ori"::MissingParameter, RecordRequiredErr, 'no', MissingValueLbl, RecordExpectedLbl, RecordNextStepLbl);
            exit(false);
        end;
        // Document Attachment's own key is a Code[20], so a longer identifier can never be stored.
        if StrLen(NoText) > MaxStrLen(AttachmentNo) then begin
            Argument.AddError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(RecordNoTooLongErr, NoText), 'no', NoText, RecordNoExpectedLbl, UseRecordSystemIdLbl);
            exit(false);
        end;
        KeyRef := RecordRef.KeyIndex(1);
        if KeyRef.FieldCount() <> 1 then begin
            Argument.AddError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(CompositeKeyErr, TableId), 'no', NoText, '', UseRecordSystemIdLbl);
            exit(false);
        end;
        FieldRef := KeyRef.FieldIndex(1);
        if not (FieldRef.Type() in [FieldType::Code, FieldType::Text]) then begin
            Argument.AddError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(NonCodeKeyErr, TableId), 'no', NoText, '', UseRecordSystemIdLbl);
            exit(false);
        end;

        FieldRef.Value := NoText;
        if RecordRef.Find('=') then
            exit(true);
        AddRecordNotFound(Argument, TableId, NoText, 'no');
        exit(false);
    end;

    local procedure ReadTableId(var Argument: Record "Message Argument ori"; RequestJson: JsonObject; var TableId: Integer; var TableParameter: Text): Boolean
    var
        AllObjWithCaption: Record AllObjWithCaption;
        Reader: Codeunit "Storage Request Reader ori";
        TableName: Text;
    begin
        TableId := 0;
        TableParameter := 'tableId';
        if not Reader.ReadInteger(Argument, RequestJson, 'tableId', false, TableId) then
            exit(false);
        if TableId <> 0 then begin
            if AllObjWithCaption.Get(AllObjWithCaption."Object Type"::Table, TableId) then
                exit(true);
            Argument.AddError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(UnknownTableErr, TableId), 'tableId', Format(TableId, 0, 9), '', UnknownTableNextStepLbl);
            exit(false);
        end;

        TableParameter := 'tableName';
        Reader.ReadText(Argument, RequestJson, 'tableName', false, TableName);
        if TableName = '' then begin
            Argument.AddError("Bifrost Error Code ori"::MissingParameter, TableRequiredErr, 'tableId', MissingValueLbl, TableExpectedLbl, TableNextStepLbl);
            exit(false);
        end;
        AllObjWithCaption.SetRange("Object Type", AllObjWithCaption."Object Type"::Table);
        AllObjWithCaption.SetRange("Object Name", CopyStr(TableName, 1, MaxStrLen(AllObjWithCaption."Object Name")));
        if AllObjWithCaption.FindFirst() then begin
            TableId := AllObjWithCaption."Object ID";
            exit(true);
        end;
        Argument.AddError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(UnknownTableNameErr, TableName), 'tableName', TableName, '', UnknownTableNextStepLbl);
        exit(false);
    end;

    /// <summary>
    /// Reads which of the three content sources the request names and checks that it names exactly
    /// one. Inline content is decoded here; the storage file and the source attachment are fetched
    /// by <see cref="LoadContent"/> once every request value has been read.
    /// </summary>
    local procedure ReadContentSource(var Argument: Record "Message Argument ori"; RequestJson: JsonObject; var TempBlob: Codeunit "Temp Blob"; var StorageSetup: Record "Storage Setup ori"; var Connector: Interface "Storage Connector ori"; var StoragePath: Text; var SourceTarget: Enum "Storage Attachment Target ori"; var SourceSystemId: Guid; var FromStorage: Boolean): Boolean
    var
        Reader: Codeunit "Storage Request Reader ori";
        RequestMgt: Codeunit "Storage Request Mgt ori";
        HasContent: Boolean;
        HasContentBase64: Boolean;
        HasContentAlias: Boolean;
        HasStorage: Boolean;
        HasSource: Boolean;
        SourceCount: Integer;
    begin
        Clear(TempBlob);
        FromStorage := false;
        // A JSON object or array reads as an empty text below, so it would count as a source that was not sent.
        if not CheckSourceParameterTypes(Argument, RequestJson) then
            exit(false);
        // contentBase64 is canonical; content remains an accepted alias. Both names in one request is an error.
        HasContentBase64 := RequestMgt.GetText(RequestJson, 'contentBase64') <> '';
        HasContentAlias := RequestMgt.GetText(RequestJson, 'content') <> '';
        if HasContentBase64 and HasContentAlias then begin
            Argument.AddError("Bifrost Error Code ori"::InvalidParameter, BothInlineContentErr, 'content', '', BothInlineContentExpectedLbl, InlineNextStepLbl);
            exit(false);
        end;
        HasContent := HasContentBase64 or HasContentAlias;
        HasStorage := (RequestMgt.GetText(RequestJson, 'storageCode') <> '') or (RequestMgt.GetText(RequestJson, 'path') <> '');
        HasSource := RequestJson.Contains('sourceTarget') or RequestJson.Contains('sourceSystemId');
        if HasSource then begin
            ReadTarget(Argument, RequestJson, 'sourceTarget', SourceTarget);
            Reader.ReadGuid(Argument, RequestJson, 'sourceSystemId', true, SourceSystemId);
        end;
        if HasContent then
            SourceCount += 1;
        if HasStorage then
            SourceCount += 1;
        if HasSource then
            SourceCount += 1;
        if SourceCount <> 1 then begin
            Argument.AddError("Bifrost Error Code ori"::InvalidParameter, ContentSourceErr, ContentSourceParameterTok, '', ContentSourceExpectedLbl, SourceNextStepLbl);
            exit(false);
        end;

        if HasContent then begin
            if HasContentBase64 then
                exit(Reader.ReadBase64Content(Argument, RequestJson, 'contentBase64', true, TempBlob));
            exit(Reader.ReadBase64Content(Argument, RequestJson, 'content', true, TempBlob));
        end;

        if HasSource then
            exit(not Argument.HasCollectedErrors());

        FromStorage := true;
        RequestMgt.ReadSetup(Argument, RequestJson, StorageSetup, Connector);
        if not Reader.ReadPath(Argument, RequestJson, 'path', true, StoragePath) then
            exit(false);
        exit(Reader.CheckStoragePath(Argument, StorageSetup, 'path', StoragePath, false));
    end;

    /// <summary>
    /// Refuses a JSON object or array in each text parameter that names a content source, one
    /// <c>InvalidParameterFormat</c> per parameter. An omitted, null or empty value is accepted.
    /// </summary>
    local procedure CheckSourceParameterTypes(var Argument: Record "Message Argument ori"; RequestJson: JsonObject) AllUsable: Boolean
    var
        Reader: Codeunit "Storage Request Reader ori";
        Value: Text;
    begin
        AllUsable := Reader.ReadText(Argument, RequestJson, 'contentBase64', false, Value);
        AllUsable := Reader.ReadText(Argument, RequestJson, 'content', false, Value) and AllUsable;
        AllUsable := Reader.ReadText(Argument, RequestJson, 'storageCode', false, Value) and AllUsable;
        AllUsable := Reader.ReadText(Argument, RequestJson, 'path', false, Value) and AllUsable;
    end;

    /// <summary>
    /// Fetches the content of the source <see cref="ReadContentSource"/> accepted: a file in storage
    /// (born offloaded) or an existing attachment. Inline content is already decoded. Answers the
    /// error itself and returns false when the source is not usable. <c>Connector</c> is passed by
    /// reference because it is never assigned for inline or copied content, and an unassigned
    /// interface cannot be passed by value.
    /// </summary>
    local procedure LoadContent(var Argument: Record "Message Argument ori"; var TempBlob: Codeunit "Temp Blob"; StorageSetup: Record "Storage Setup ori"; var Connector: Interface "Storage Connector ori"; StoragePath: Text; SourceTarget: Enum "Storage Attachment Target ori"; SourceSystemId: Guid; FromStorage: Boolean; var SourceFileName: Text): Boolean
    var
        Reader: Codeunit "Storage Request Reader ori";
        RequestMgt: Codeunit "Storage Request Mgt ori";
        SourceEntryNo: Integer;
        SourceLineNo: Integer;
    begin
        SourceFileName := '';
        if FromStorage then begin
            if IsStorageFileLinked(StorageSetup."Code", StoragePath) then begin
                if AddOrphanLinkError(Argument, StorageSetup."Code", StoragePath, 'path') then
                    Reader.RespondIfErrors(Argument)
                else
                    RespondPathAlreadyLinked(Argument, StorageSetup."Code", StoragePath);
                exit(false);
            end;
            if not RequestMgt.TryReadStorageFile(StorageSetup, Connector, StoragePath, TempBlob) then begin
                RequestMgt.RespondStorageFailure(Argument, StorageSetup, Connector, StoragePath, 'path', Enum::"Ext. File Storage File Type"::File);
                exit(false);
            end;
            if TempBlob.HasValue() then
                exit(true);
            Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(NoStorageFileErr, StoragePath), 'path', StoragePath, '', NoStorageFileNextStepLbl);
            exit(false);
        end;

        if IsNullGuid(SourceSystemId) then
            exit(true);
        // Reads through the transparent serve hooks, so a source that is itself offloaded works.
        if not ReadAttachment(SourceTarget, SourceSystemId, TempBlob, SourceFileName, SourceEntryNo, SourceLineNo) then begin
            RespondRecordNotFound(Argument, TableIdForTarget(SourceTarget), Format(SourceSystemId, 0, 4), 'sourceSystemId');
            exit(false);
        end;
        if TempBlob.HasValue() then
            exit(true);
        Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, NoContentErr, 'sourceSystemId', Format(SourceSystemId, 0, 4), '', NoContentNextStepLbl);
        exit(false);
    end;

    /// <summary>
    /// Raises when the base application could not tell which field identifies the record, so the
    /// attachment it just inserted has an empty key. The raise rolls the insert back with the whole
    /// message, and the collected error still reaches the caller structured.
    /// </summary>
    local procedure RaiseIfNoAttachmentKey(var Argument: Record "Message Argument ori"; DocumentAttachment: Record "Document Attachment"; TableId: Integer)
    begin
        if DocumentAttachment."No." <> '' then
            exit;
        Argument.AddError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(NoAttachmentKeyErr, TableId), 'tableId', Format(TableId, 0, 9), '', NoAttachmentKeyNextStepLbl);
        Argument.RaiseCollectedErrors("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(NoAttachmentKeyErr, TableId));
    end;

    local procedure AddDocumentAttachmentResult(DocumentAttachment: Record "Document Attachment"; var TempBlob: Codeunit "Temp Blob"; Offloaded: Boolean; var ResultData: JsonObject)
    begin
        ResultData.Add('target', DocumentAttachmentTok);
        ResultData.Add('tableId', DocumentAttachment."Table ID");
        ResultData.Add('no', DocumentAttachment."No.");
        ResultData.Add('documentType', DocumentAttachment."Document Type".Names().Get(DocumentAttachment."Document Type".Ordinals().IndexOf(DocumentAttachment."Document Type".AsInteger())));
        ResultData.Add('lineNo', DocumentAttachment."Line No.");
        ResultData.Add('attachmentId', DocumentAttachment.ID);
        ResultData.Add('systemId', Format(DocumentAttachment.SystemId, 0, 4));
        ResultData.Add('fileName', ComposeFileName(DocumentAttachment."File Name", DocumentAttachment."File Extension"));
        ResultData.Add('contentLength', TempBlob.Length());
        ResultData.Add('offloaded', Offloaded);
    end;

    local procedure AddRecordNotFound(var Argument: Record "Message Argument ori"; TableId: Integer; Value: Text; ParameterName: Text)
    var
        TableCaption: Text;
    begin
        TableCaption := GetTableCaption(TableId);
        Argument.AddError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(RecordNotFoundErr, TableCaption, Value, ParameterName), ParameterName, Value, '', StrSubstNo(RecordNotFoundNextStepLbl, TableCaption));
    end;

    local procedure RespondRecordNotFound(var Argument: Record "Message Argument ori"; TableId: Integer; Value: Text; ParameterName: Text)
    var
        Reader: Codeunit "Storage Request Reader ori";
    begin
        AddRecordNotFound(Argument, TableId, Value, ParameterName);
        Reader.RespondIfErrors(Argument);
    end;

    local procedure RespondPathAlreadyLinked(var Argument: Record "Message Argument ori"; StorageCode: Code[20]; Path: Text)
    begin
        Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(PathAlreadyLinkedErr, Path, StorageCode), 'path', Path, UnlinkedExpectedLbl, PathAlreadyLinkedNextStepLbl);
    end;

    local procedure GetTableCaption(TableId: Integer): Text
    var
        RecordRef: RecordRef;
        TableCaption: Text;
    begin
        RecordRef.Open(TableId);
        TableCaption := RecordRef.Caption();
        RecordRef.Close();
        exit(TableCaption);
    end;

    /// <summary>Fetches offloaded content from storage. Used by the transparent read hooks.</summary>
    /// <param name="StorageCode">The storage connection that holds the content.</param>
    /// <param name="Path">The path of the offloaded file.</param>
    /// <param name="TempBlob">Out: the fetched content.</param>
    procedure FetchContent(StorageCode: Code[20]; Path: Text; var TempBlob: Codeunit "Temp Blob")
    var
        StorageSetup: Record "Storage Setup ori";
        Connector: Interface "Storage Connector ori";
    begin
        GetConnector(StorageCode, StorageSetup, Connector);
        Connector.GetFile(StorageSetup, Path, TempBlob);
    end;

    /// <summary>Deletes an offloaded file from storage. Used by attachment delete cleanup.</summary>
    /// <param name="StorageCode">The storage connection that holds the content.</param>
    /// <param name="Path">The path of the offloaded file.</param>
    procedure DeleteRemote(StorageCode: Code[20]; Path: Text)
    var
        StorageSetup: Record "Storage Setup ori";
        Connector: Interface "Storage Connector ori";
    begin
        StorageSetup.SetLoadFields("Storage Type");
        if not StorageSetup.Get(StorageCode) then
            exit;
        Connector := StorageSetup."Storage Type";
        if Connector.FileExists(StorageSetup, Path) then
            Connector.DeleteFile(StorageSetup, Path);
    end;

    /// <summary>Reports whether delete cleanup must run outside a TryFunction.</summary>
    /// <param name="StorageCode">The link's storage connection.</param>
    /// <returns>True for a connector whose writes participate in the database transaction.</returns>
    internal procedure RemoteWritesInTransaction(StorageCode: Code[20]): Boolean
    var
        StorageSetup: Record "Storage Setup ori";
        Connector: Interface "Storage Connector ori";
        TransactionImpl: Interface "Storage Transaction ori";
    begin
        StorageSetup.SetLoadFields("Storage Type");
        if not StorageSetup.Get(StorageCode) then
            exit(false);
        Connector := StorageSetup."Storage Type";
        if not (Connector is "Storage Transaction ori") then
            exit(false);
        TransactionImpl := Connector as "Storage Transaction ori";
        exit(TransactionImpl.WritesInTransaction());
    end;

    /// <summary>Tells whether a storage file backs an attachment, so it must not be deleted directly.</summary>
    /// <param name="StorageCode">The storage connection that holds the file.</param>
    /// <param name="Path">The storage path.</param>
    /// <returns>True when an attachment link points at the file, or may point at it because the connection of the link no longer exists.</returns>
    procedure IsStorageFileLinked(StorageCode: Code[20]; Path: Text): Boolean
    var
        Link: Record "Storage Attachment Link ori";
        OrphanCode: Code[20];
    begin
        if FindLinkedStorageFile(StorageCode, Path, Link) then
            exit(true);
        exit(FindOrphanLink(StorageCode, Path, OrphanCode));
    end;

    /// <summary>
    /// Collects a refusal when a file may back an attachment whose storage connection no longer exists.
    /// A link to an existing connection wins: the caller then keeps its own answer for linked files.
    /// </summary>
    /// <param name="Argument">The argument collecting the refusal.</param>
    /// <param name="StorageCode">The storage connection of the request.</param>
    /// <param name="Path">The storage path of the request.</param>
    /// <param name="ParameterName">The request parameter that holds the path.</param>
    /// <returns>True when the refusal was added.</returns>
    internal procedure AddOrphanLinkError(var Argument: Record "Message Argument ori"; StorageCode: Code[20]; Path: Text; ParameterName: Text): Boolean
    var
        Link: Record "Storage Attachment Link ori";
        OrphanCode: Code[20];
    begin
        if FindLinkedStorageFile(StorageCode, Path, Link) then
            exit(false);
        if not FindOrphanLink(StorageCode, Path, OrphanCode) then
            exit(false);
        Argument.AddError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(OrphanLinkErr, Path, OrphanCode), ParameterName, Path, UnlinkedExpectedLbl, StrSubstNo(OrphanLinkNextStepLbl, OrphanCode));
        exit(true);
    end;

    /// <summary>Tells whether any file inside a storage directory backs an attachment.</summary>
    /// <param name="StorageCode">The storage connection that holds the directory.</param>
    /// <param name="DirectoryPath">The storage directory.</param>
    /// <returns>True when an attachment link points at a file inside the directory.</returns>
    procedure IsStorageDirectoryLinked(StorageCode: Code[20]; DirectoryPath: Text): Boolean
    var
        Link: Record "Storage Attachment Link ori";
    begin
        exit(FindLinkedStoragePathInDirectory(StorageCode, DirectoryPath, Link));
    end;

    /// <summary>
    /// Tells whether the current user may update the link rows of a linked file that is about to
    /// be moved. A file that no attachment is linked to can always be moved.
    /// </summary>
    /// <param name="StorageCode">The storage connection that holds the file.</param>
    /// <param name="SourcePath">The current storage path.</param>
    /// <param name="BlockReason">Out: why the links cannot be updated.</param>
    /// <returns>True when the file can be moved.</returns>
    procedure CanUpdateLinksOf(StorageCode: Code[20]; SourcePath: Text; var BlockReason: Text): Boolean
    var
        Link: Record "Storage Attachment Link ori";
    begin
        BlockReason := '';
        if not FindLinkedStorageFile(StorageCode, SourcePath, Link) then
            exit(true);
        repeat
            if LinkMatches(Link, StorageCode, SourcePath, false) then begin
                BlockReason := LinkUpdateBlockReason(Link);
                if BlockReason <> '' then
                    exit(false);
            end;
        until Link.Next() = 0;
        exit(true);
    end;

    /// <summary>Updates attachment link rows after a linked storage file is moved.</summary>
    /// <param name="StorageCode">The storage connection that holds the file.</param>
    /// <param name="SourcePath">The previous storage path.</param>
    /// <param name="TargetPath">The new storage path.</param>
    procedure UpdateMovedStorageFile(StorageCode: Code[20]; SourcePath: Text; TargetPath: Text)
    var
        Link: Record "Storage Attachment Link ori";
        TempArgument: Record "Message Argument ori" temporary;
        Reader: Codeunit "Storage Request Reader ori";
        LinkTargetPath: Text;
        OrphanMoveErr: Label 'The file may back an attachment of a storage connection that no longer exists. Nothing was changed.', Comment = 'is-IS=Skráin gæti geymt viðhengi geymslutengingar sem er ekki lengur til. Engu var breytt.';
        MovePathTooLongErr: Label 'The destination path exceeds the attachment link capacity.', Comment = 'is-IS=Áfangaslóðin er lengri en viðhengjatengingin leyfir.';
    begin
        // The content of a deleted connection may be in this file; its link cannot follow the move.
        if AddOrphanLinkError(TempArgument, StorageCode, SourcePath, 'sourcePath') then
            TempArgument.RaiseCollectedErrors("Bifrost Error Code ori"::PreconditionFailed, OrphanMoveErr);
        // Validate every affected link before a direct AL caller can change the first row.
        CheckMovedPath(TempArgument, StorageCode, SourcePath, TargetPath);
        if TempArgument.HasCollectedErrors() then
            TempArgument.RaiseCollectedErrors("Bifrost Error Code ori"::PreconditionFailed, AliasMoveErr);
        Link.ReadIsolation := IsolationLevel::UpdLock;
        if not FindLinkedStorageFile(StorageCode, SourcePath, Link) then
            exit;
        repeat
            if LinkMatches(Link, StorageCode, SourcePath, false) then begin
                LinkTargetPath := RelativeMovedPath(Link, StorageCode, TargetPath);
                // Public callers must not bypass the path capacity checked by the message preflight.
                if not Reader.CheckTextLength(TempArgument, 'targetPath', LinkTargetPath, MaxStrLen(Link."Storage Path")) then
                    TempArgument.RaiseCollectedErrors("Bifrost Error Code ori"::InvalidParameter, MovePathTooLongErr);
                Link."Storage Path" := CopyStr(LinkTargetPath, 1, MaxStrLen(Link."Storage Path"));
                Link.Modify(true);
                if Link."Table ID" = Database::"Document Attachment" then
                    UpdateNativeMovedPath(Link."Record System Id", Link."Storage Code", LinkTargetPath);
            end;
        until Link.Next() = 0;
    end;

    /// <summary>Checks every matching link's native address capacity before moving its remote content.</summary>
    /// <param name="Argument">The argument collecting validation problems.</param>
    /// <param name="StorageCode">The selected connection.</param>
    /// <param name="SourcePath">The file being moved.</param>
    /// <param name="TargetPath">The complete new relative path.</param>
    internal procedure CheckMovedPath(var Argument: Record "Message Argument ori"; StorageCode: Code[20]; SourcePath: Text; TargetPath: Text)
    var
        Link: Record "Storage Attachment Link ori";
        LinkSetup: Record "Storage Setup ori";
        Reader: Codeunit "Storage Request Reader ori";
        LinkedRecord: RecordRef;
        LinkTargetPath: Text;
    begin
        if not FindLinkedStorageFile(StorageCode, SourcePath, Link) then
            exit;
        repeat
            if LinkMatches(Link, StorageCode, SourcePath, false) then begin
                LinkedRecord.Open(Link."Table ID");
                LinkedRecord.ReadIsolation := IsolationLevel::RepeatableRead;
                if not LinkedRecord.GetBySystemId(Link."Record System Id") then
                    AddRecordNotFound(Argument, Link."Table ID", Format(Link."Record System Id", 0, 4), 'sourcePath');
                LinkedRecord.Close();
                LinkTargetPath := RelativeMovedPath(Link, StorageCode, TargetPath);
                if LinkTargetPath = '' then
                    Argument.AddError("Bifrost Error Code ori"::PreconditionFailed, AliasMoveErr, 'targetPath', TargetPath, AliasRootExpectedLbl, AliasMoveNextStepLbl)
                else begin
                    LinkSetup.Get(Link."Storage Code");
                    Reader.CheckStoragePath(Argument, LinkSetup, 'targetPath', LinkTargetPath, false);
                    CheckNativePathLength(Argument, Link."Table ID", Link."Storage Code", LinkTargetPath, 'targetPath');
                end;
            end;
        until Link.Next() = 0;
    end;

    local procedure CheckAttachmentFileName(var Argument: Record "Message Argument ori"; FileName: Text)
    var
        DocumentAttachment: Record "Document Attachment";
        Reader: Codeunit "Storage Request Reader ori";
    begin
        Reader.CheckFileName(Argument, FileName);
        Reader.CheckTextLength(Argument, 'fileName', FileExtensionOf(FileName), MaxStrLen(DocumentAttachment."File Extension"));
    end;

    /// <summary>The request key that carried the content of CreateForRecord, for the image content refusal.</summary>
    local procedure ContentParameterName(RequestJson: JsonObject; FromStorage: Boolean): Text
    var
        RequestMgt: Codeunit "Storage Request Mgt ori";
    begin
        if FromStorage then
            exit('path');
        if RequestJson.Contains('sourceSystemId') then
            exit('sourceSystemId');
        if RequestMgt.GetText(RequestJson, 'contentBase64') <> '' then
            exit('contentBase64');
        exit('content');
    end;

    /// <summary>
    /// Collects a refusal when the file name has an image extension and the content is not a readable image.
    /// The platform loads the content of such a file when it imports the attachment and fails with a raw error.
    /// The extensions are the ones for which the platform import does so; every other file name is left alone.
    /// </summary>
    local procedure CheckImageContent(var Argument: Record "Message Argument ori"; var TempBlob: Codeunit "Temp Blob"; FileName: Text; ParameterName: Text)
    var
        UnreadableImageErr: Label 'The content of "%1" is not a readable image.', Comment = '%1 = file name, is-IS=Innihald "%1" er ekki læsileg mynd.';
        ImageExpectedLbl: Label 'The bytes of a valid image, or a fileName whose extension matches the content.', Comment = 'is-IS=Bæti gildrar myndar, eða fileName með endingu sem passar við innihaldið.';
        ImageNextStepLbl: Label 'Send the bytes of a valid image, or use a fileName whose extension matches the content, for example .txt or .pdf.', Comment = 'is-IS=Sendu bæti gildrar myndar, eða notaðu fileName með endingu sem passar við innihaldið, til dæmis .txt eða .pdf.';
    begin
        if not PlatformLoadsImage(LowerCase(FileExtensionOf(FileName))) then
            exit;
        if not TempBlob.HasValue() then
            exit;
        if TryLoadImage(TempBlob) then
            exit;
        Argument.AddError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(UnreadableImageErr, FileName), ParameterName, '', ImageExpectedLbl, ImageNextStepLbl);
    end;

    /// <summary>True when the platform import loads the content of a file with this lower case extension as an image.</summary>
    local procedure PlatformLoadsImage(Extension: Text): Boolean
    begin
        case Extension of
            'png', 'jpg', 'jpeg', 'jpe', 'jfif', 'gif', 'bmp', 'dib', 'tif', 'tiff', 'ico', 'wmf', 'emf', 'art', 'cmx', 'cod', 'ief',
            'pbm', 'pgm', 'pnm', 'pnz', 'ppm', 'ras', 'rf', 'rgb', 'wbmp', 'xbm', 'xpm', 'xwd':
                exit(true);
            'webp':
                exit(PlatformMajorVersion() < 29); // Measured: platform 28 refuses unreadable webp content, platform 29 accepts it.
            else
                exit(false);
        end;
    end;

    local procedure PlatformMajorVersion() Major: Integer
    var
        ApplicationSystemConstants: Codeunit "Application System Constants";
    begin
        Evaluate(Major, ApplicationSystemConstants.PlatformFileVersion().Split('.').Get(1));
    end;

    [TryFunction]
    local procedure TryLoadImage(var TempBlob: Codeunit "Temp Blob")
    var
        Image: Codeunit Image;
        ContentInStream: InStream;
    begin
        TempBlob.CreateInStream(ContentInStream);
        Image.FromStream(ContentInStream);
    end;

    local procedure CheckNativePathLength(var Argument: Record "Message Argument ori"; TableId: Integer; StorageCode: Code[20]; Path: Text; ParameterName: Text)
    var
        Reader: Codeunit "Storage Request Reader ori";
        RecRef: RecordRef;
        ExternalFilePathFld: FieldRef;
        NativeModule: ModuleInfo;
        NativeModuleId: Guid;
    begin
        if TableId <> Database::"Document Attachment" then
            exit;
        NativeModuleId := '5f2e93a0-6083-4718-b05a-7ac89be5644d';
        if not NavApp.GetModuleInfo(NativeModuleId, NativeModule) then
            exit;
        RecRef.Open(TableId);
        if not NativeFieldMatches(RecRef, 8750, 'Stored Externally', FieldType::Boolean) or
           not NativeFieldMatches(RecRef, 8751, 'External Upload Date', FieldType::DateTime) or
           not NativeFieldMatches(RecRef, 8752, 'External File Path', FieldType::Text) or
           not NativeFieldMatches(RecRef, 8753, 'Stored Internally', FieldType::Boolean)
        then begin
            // Microsoft's fields are only mirrored, never required: an unexpected schema skips the
            // mirror (see TryGetDocAttachExtStorFields) and the write goes ahead (#120).
            RecRef.Close();
            exit;
        end;
        if not RecRef.ReadPermission() or not RecRef.WritePermission() then
            Argument.AddError("Bifrost Error Code ori"::PermissionDenied, StrSubstNo(TargetPermissionErr, TableId), ParameterName, StorageCode, NativePermissionExpectedLbl, NativePermissionNextStepLbl);
        ExternalFilePathFld := RecRef.Field(8752);
        Reader.CheckAddressLength(Argument, ParameterName, StorageCode + ':' + Path, ExternalFilePathFld.Length());
        RecRef.Close();
    end;

    local procedure NativeFieldMatches(RecRef: RecordRef; FieldNumber: Integer; FieldName: Text; ExpectedType: FieldType): Boolean
    var
        NativeField: FieldRef;
    begin
        if not RecRef.FieldExist(FieldNumber) then
            exit(false);
        NativeField := RecRef.Field(FieldNumber);
        exit((NativeField.Name = FieldName) and (NativeField.Type = ExpectedType));
    end;

    local procedure UpdateNativeMovedPath(RecSystemId: Guid; StorageCode: Code[20]; Path: Text)
    var
        StoredExternallyFld: FieldRef;
        ExternalUploadDateFld: FieldRef;
        ExternalFilePathFld: FieldRef;
        StoredInternallyFld: FieldRef;
        RecRef: RecordRef;
    begin
        if not TryGetDocAttachExtStorFields(RecRef, StoredExternallyFld, ExternalUploadDateFld, ExternalFilePathFld, StoredInternallyFld) then
            exit;
        if RecRef.GetBySystemId(RecSystemId) then begin
            // Only the address changes. A failure must roll back before the remote move.
            ExternalFilePathFld.Value := StorageCode + ':' + Path;
            RecRef.Modify(true);
        end;
        RecRef.Close();
    end;

    /// <summary>Returns the table id that an attachment target maps to.</summary>
    /// <param name="Target">The attachment target.</param>
    /// <returns>The Business Central table id.</returns>
    procedure TableIdForTarget(Target: Enum "Storage Attachment Target ori"): Integer
    begin
        case Target of
            Target::DocumentAttachment:
                exit(Database::"Document Attachment");
            Target::IncomingDocument:
                exit(Database::"Incoming Document Attachment");
        end;
    end;

    local procedure FindLinkedStorageFile(StorageCode: Code[20]; Path: Text; var Link: Record "Storage Attachment Link ori"): Boolean
    begin
        Link.Reset();
        // Do not filter on storage code, Enabled, raw path or a wildcard expression.
        // Existing disabled setups and differently rooted aliases still protect their links.
        if Link.FindSet() then
            repeat
                if LinkMatches(Link, StorageCode, Path, false) then
                    exit(true);
            until Link.Next() = 0;
        exit(false);
    end;

    local procedure FindLinkedStoragePathInDirectory(StorageCode: Code[20]; DirectoryPath: Text; var Link: Record "Storage Attachment Link ori"): Boolean
    begin
        Link.Reset();
        if Link.FindSet() then
            repeat
                if LinkMatches(Link, StorageCode, DirectoryPath, true) then
                    exit(true);
            until Link.Next() = 0;
        exit(false);
    end;

    /// <summary>Compares linked content using the registered account and canonical storage path.</summary>
    internal procedure LinkMatches(Link: Record "Storage Attachment Link ori"; StorageCode: Code[20]; Path: Text; IncludeDescendants: Boolean): Boolean
    var
        SelectedSetup: Record "Storage Setup ori";
        LinkSetup: Record "Storage Setup ori";
        RequestMgt: Codeunit "Storage Request Mgt ori";
        SelectedAddress: Text;
        LinkAddress: Text;
    begin
        SelectedSetup.Get(StorageCode);
        // A link whose connection was deleted never matches here; see FindOrphanLink.
        if not LinkSetup.Get(Link."Storage Code") then
            exit(false);
        if not SameRegisteredAccount(SelectedSetup, LinkSetup) then
            exit(false);
        SelectedAddress := RequestMgt.CombinedPath(SelectedSetup."Base Path", Path);
        LinkAddress := RequestMgt.CombinedPath(LinkSetup."Base Path", Link."Storage Path");
        if RequestMgt.PathsEqual(SelectedAddress, LinkAddress, true) then
            exit(true);
        if not IncludeDescendants then
            exit(false);
        if SelectedAddress = '' then
            exit(LinkAddress <> '');
        exit(RequestMgt.PathsEqual(CopyStr(LinkAddress, 1, StrLen(SelectedAddress) + 1), SelectedAddress + '/', true));
    end;

    /// <summary>
    /// Finds a link to a deleted connection that may point at a file of the selected connection. The account and base path
    /// of the deleted connection are unknown. On the same account the full path of its file is that base path plus the link
    /// path, so only a full path that equals the link path or ends with "/" plus the link path can be that file.
    /// Mock content is separate for each connection code, so a Mock connection never reaches the file of another one.
    /// </summary>
    local procedure FindOrphanLink(StorageCode: Code[20]; Path: Text; var OrphanCode: Code[20]): Boolean
    var
        Link: Record "Storage Attachment Link ori";
        SelectedSetup: Record "Storage Setup ori";
        LinkSetup: Record "Storage Setup ori";
        RequestMgt: Codeunit "Storage Request Mgt ori";
        SelectedAddress: Text;
    begin
        OrphanCode := '';
        if not Link.FindSet() then
            exit(false);
        SelectedSetup.Get(StorageCode);
        if SelectedSetup."Storage Type" = SelectedSetup."Storage Type"::Mock then
            exit(false);
        SelectedAddress := RequestMgt.CombinedPath(SelectedSetup."Base Path", Path);
        repeat
            if AddressMayBePath(SelectedAddress, RequestMgt.CanonicalPath(Link."Storage Path")) then
                if not LinkSetup.Get(Link."Storage Code") then begin
                    OrphanCode := Link."Storage Code";
                    exit(true);
                end;
        until Link.Next() = 0;
        exit(false);
    end;

    local procedure AddressMayBePath(Address: Text; LinkPath: Text): Boolean
    var
        RequestMgt: Codeunit "Storage Request Mgt ori";
    begin
        if (LinkPath = '') or (StrLen(Address) < StrLen(LinkPath)) then
            exit(false);
        if StrLen(Address) = StrLen(LinkPath) then
            exit(RequestMgt.PathsEqual(Address, LinkPath, true));
        exit(RequestMgt.PathsEqual(CopyStr(Address, StrLen(Address) - StrLen(LinkPath)), '/' + LinkPath, true));
    end;

    local procedure RelativeMovedPath(Link: Record "Storage Attachment Link ori"; StorageCode: Code[20]; TargetPath: Text): Text
    var
        SelectedSetup: Record "Storage Setup ori";
        LinkSetup: Record "Storage Setup ori";
        RequestMgt: Codeunit "Storage Request Mgt ori";
        FullTarget: Text;
        LinkBase: Text;
    begin
        SelectedSetup.Get(StorageCode);
        LinkSetup.Get(Link."Storage Code");
        if not SameRegisteredAccount(SelectedSetup, LinkSetup) then
            exit('');
        FullTarget := RequestMgt.CombinedPath(SelectedSetup."Base Path", TargetPath);
        LinkBase := RequestMgt.CanonicalPath(LinkSetup."Base Path");
        if LinkBase = '' then
            exit(FullTarget);
        if RequestMgt.PathsEqual(CopyStr(FullTarget, 1, StrLen(LinkBase) + 1), LinkBase + '/', true) then
            exit(CopyStr(FullTarget, StrLen(LinkBase) + 2));
        exit('');
    end;

    local procedure SameRegisteredAccount(FirstSetup: Record "Storage Setup ori"; SecondSetup: Record "Storage Setup ori"): Boolean
    var
        ConnectorImpl: Interface "Storage Connector ori";
        NamespaceImpl: Interface "Storage Namespace ori";
    begin
        if FirstSetup."Storage Type" <> SecondSetup."Storage Type" then
            exit(false);
        ConnectorImpl := FirstSetup."Storage Type";
        if ConnectorImpl is "Storage Namespace ori" then begin
            NamespaceImpl := ConnectorImpl as "Storage Namespace ori";
            exit(NamespaceImpl.GetNamespace(FirstSetup) = NamespaceImpl.GetNamespace(SecondSetup));
        end;
        exit((FirstSetup."Storage Type" = SecondSetup."Storage Type") and
             (FirstSetup.Connector = SecondSetup.Connector) and
             (FirstSetup."File Account Id" = SecondSetup."File Account Id"));
    end;

    local procedure LinkUpdateBlockReason(var Link: Record "Storage Attachment Link ori"): Text
    var
        LinkedRecordRef: RecordRef;
        CanWrite: Boolean;
    begin
        if not Link.ReadPermission() or not Link.WritePermission() then
            exit(LinkPermissionErr);
        LinkedRecordRef.Open(Link."Table ID");
        CanWrite := LinkedRecordRef.ReadPermission() and LinkedRecordRef.WritePermission();
        LinkedRecordRef.Close();
        if not CanWrite then
            exit(StrSubstNo(TargetPermissionErr, Link."Table ID"));
        exit('');
    end;

    local procedure ReadAttachment(Target: Enum "Storage Attachment Target ori"; RecSystemId: Guid; var TempBlob: Codeunit "Temp Blob"; var FileName: Text; var EntryNo: Integer; var LineNo: Integer): Boolean
    var
        DocumentAttachment: Record "Document Attachment";
        IncomingDocumentAttachment: Record "Incoming Document Attachment";
    begin
        EntryNo := 0;
        LineNo := 0;
        case Target of
            Target::DocumentAttachment:
                begin
                    if not DocumentAttachment.GetBySystemId(RecSystemId) then
                        exit(false);
                    FileName := ComposeFileName(DocumentAttachment."File Name", DocumentAttachment."File Extension");
                    DocumentAttachment.GetAsTempBlob(TempBlob);
                end;
            Target::IncomingDocument:
                begin
                    if not IncomingDocumentAttachment.GetBySystemId(RecSystemId) then
                        exit(false);
                    FileName := ComposeFileName(IncomingDocumentAttachment.Name, IncomingDocumentAttachment."File Extension");
                    EntryNo := IncomingDocumentAttachment."Incoming Document Entry No.";
                    LineNo := IncomingDocumentAttachment."Line No.";
                    IncomingDocumentAttachment.GetContent(TempBlob);
                end;
        end;
        exit(true);
    end;

    local procedure AttachmentExists(Target: Enum "Storage Attachment Target ori"; RecSystemId: Guid): Boolean
    var
        DocumentAttachment: Record "Document Attachment";
        IncomingDocumentAttachment: Record "Incoming Document Attachment";
    begin
        case Target of
            Target::DocumentAttachment:
                begin
                    DocumentAttachment.SetLoadFields(ID);
                    exit(DocumentAttachment.GetBySystemId(RecSystemId));
                end;
            Target::IncomingDocument:
                begin
                    IncomingDocumentAttachment.SetLoadFields("Line No.");
                    exit(IncomingDocumentAttachment.GetBySystemId(RecSystemId));
                end;
        end;
        exit(false);
    end;


    local procedure ClearAttachment(Target: Enum "Storage Attachment Target ori"; RecSystemId: Guid)
    var
        DocumentAttachment: Record "Document Attachment";
        IncomingDocumentAttachment: Record "Incoming Document Attachment";
    begin
        case Target of
            Target::DocumentAttachment:
                begin
                    if not DocumentAttachment.GetBySystemId(RecSystemId) then
                        Error(AttachmentGoneErr);
                    Clear(DocumentAttachment."Document Reference ID");
                    DocumentAttachment.Modify(true);
                end;
            Target::IncomingDocument:
                begin
                    if not IncomingDocumentAttachment.GetBySystemId(RecSystemId) then
                        Error(AttachmentGoneErr);
                    Clear(IncomingDocumentAttachment.Content);
                    IncomingDocumentAttachment.Modify(true);
                end;
        end;
    end;

    local procedure WriteAttachment(Target: Enum "Storage Attachment Target ori"; RecSystemId: Guid; var TempBlob: Codeunit "Temp Blob"; FileName: Text)
    var
        DocumentAttachment: Record "Document Attachment";
        IncomingDocumentAttachment: Record "Incoming Document Attachment";
        ContentInStream: InStream;
    begin
        case Target of
            Target::DocumentAttachment:
                begin
                    if not DocumentAttachment.GetBySystemId(RecSystemId) then
                        Error(AttachmentGoneErr);
                    TempBlob.CreateInStream(ContentInStream);
                    DocumentAttachment.ImportFromStream(ContentInStream, FileName);
                    // ImportFromStream writes the media; the analyzer cannot see the change, so suppress the false AA0214.
#pragma warning disable AA0214
                    DocumentAttachment.Modify(true);
#pragma warning restore AA0214
                end;
            Target::IncomingDocument:
                begin
                    if not IncomingDocumentAttachment.GetBySystemId(RecSystemId) then
                        Error(AttachmentGoneErr);
                    IncomingDocumentAttachment.SetContentFromBlob(TempBlob);
                    // SetContentFromBlob writes the BLOB via a RecordRef; the analyzer cannot see the change, so suppress the false AA0214.
#pragma warning disable AA0214
                    IncomingDocumentAttachment.Modify(true);
#pragma warning restore AA0214
                end;
        end;
    end;

    local procedure GetConnector(StorageCode: Code[20]; var StorageSetup: Record "Storage Setup ori"; var Connector: Interface "Storage Connector ori")
    begin
        if not StorageSetup.Get(StorageCode) then
            Error(UnknownCodeErr, StorageCode);
        if not StorageSetup.Enabled then
            Error(DisabledCodeErr, StorageCode);
        Connector := StorageSetup."Storage Type";
    end;

    local procedure TargetName(Target: Enum "Storage Attachment Target ori"): Text
    begin
        case Target of
            Target::DocumentAttachment:
                exit(DocumentAttachmentTok);
            Target::IncomingDocument:
                exit(IncomingDocumentTok);
        end;
    end;

    local procedure ComposeFileName(Name: Text; Extension: Text): Text
    begin
        if Extension = '' then
            exit(Name);
        exit(StrSubstNo('%1.%2', Name, Extension));
    end;

    local procedure FileExtensionOf(FileName: Text): Text
    var
        Index: Integer;
        DotPos: Integer;
    begin
        for Index := 1 to StrLen(FileName) do
            if FileName[Index] = '.' then
                DotPos := Index;
        if DotPos = 0 then
            exit('');
        exit(CopyStr(FileName, DotPos + 1));
    end;

    local procedure BuildPath(Target: Enum "Storage Attachment Target ori"; TableId: Integer; RecSystemId: Guid; FileName: Text; EntryNo: Integer; FolderPath: Text): Text
    var
        Folder: Text;
        IdPart: Text;
        YearPart: Text;
    begin
        Folder := NormalizeFolder(FolderPath);
        if Folder <> '' then
            exit(StrSubstNo('%1/%2', Folder, FileName));

        // Navigable default for incoming documents: group by year (from the posting/document date)
        // then by the entry number, so the blob can be traced back to its incoming document.
        if (Target = Target::IncomingDocument) and (EntryNo <> 0) then begin
            YearPart := IncomingDocumentYear(EntryNo);
            if YearPart <> '' then
                exit(StrSubstNo(IncDocPathWithYearTok, BasePathTok, YearPart, EntryNo, FileName));
            exit(StrSubstNo(IncDocPathTok, BasePathTok, EntryNo, FileName));
        end;

        IdPart := DelChr(Format(RecSystemId, 0, 4), '=', '{}');
        exit(StrSubstNo('%1/%2/%3/%4', BasePathTok, TableId, IdPart, FileName));
    end;

    local procedure IncomingDocumentYear(EntryNo: Integer): Text
    var
        IncomingDocument: Record "Incoming Document";
    begin
        IncomingDocument.SetLoadFields("Posting Date", "Document Date");
        if not IncomingDocument.Get(EntryNo) then
            exit('');
        if IncomingDocument."Posting Date" <> 0D then
            exit(Format(Date2DMY(IncomingDocument."Posting Date", 3)));
        if IncomingDocument."Document Date" <> 0D then
            exit(Format(Date2DMY(IncomingDocument."Document Date", 3)));
        exit('');
    end;

    local procedure NormalizeFolder(FolderPath: Text): Text
    var
        RequestMgt: Codeunit "Storage Request Mgt ori";
    begin
        exit(RequestMgt.CanonicalPath(FolderPath));
    end;

    /// <summary>
    /// Mirrors BC 28 native external-storage fields on a document attachment after a successful offload.
    /// No-op when Microsoft's External Storage - Document Attachments app is not installed (#11).
    /// </summary>
    internal procedure SetNativeExternalStorageFields(RecSystemId: Guid; StorageCode: Code[20]; Path: Text)
    var
        StoredExternallyFld: FieldRef;
        ExternalUploadDateFld: FieldRef;
        ExternalFilePathFld: FieldRef;
        StoredInternallyFld: FieldRef;
        RecRef: RecordRef;
    begin
        if not TryGetDocAttachExtStorFields(RecRef, StoredExternallyFld, ExternalUploadDateFld, ExternalFilePathFld, StoredInternallyFld) then
            exit;
        if not RecRef.GetBySystemId(RecSystemId) then
            exit;
        if TryAssignNativeExternalStorageFields(StoredExternallyFld, ExternalUploadDateFld, ExternalFilePathFld, StoredInternallyFld, true, StorageCode, Path) then
            // Persist only after the field-assignment TryFunction has returned successfully.
            RecRef.Modify(true)
        else
            LogNativeFieldMirrorFailure(RecSystemId, true);
    end;

    /// <summary>
    /// Clears the BC 28 native external-storage fields after a restore. No-op when the fields do not exist (#11).
    /// </summary>
    internal procedure ClearNativeExternalStorageFields(RecSystemId: Guid)
    var
        StoredExternallyFld: FieldRef;
        ExternalUploadDateFld: FieldRef;
        ExternalFilePathFld: FieldRef;
        StoredInternallyFld: FieldRef;
        RecRef: RecordRef;
    begin
        if not TryGetDocAttachExtStorFields(RecRef, StoredExternallyFld, ExternalUploadDateFld, ExternalFilePathFld, StoredInternallyFld) then
            exit;
        if not RecRef.GetBySystemId(RecSystemId) then
            exit;
        if TryAssignNativeExternalStorageFields(StoredExternallyFld, ExternalUploadDateFld, ExternalFilePathFld, StoredInternallyFld, false, '', '') then
            // Persist only after the field-assignment TryFunction has returned successfully.
            RecRef.Modify(true)
        else
            LogNativeFieldMirrorFailure(RecSystemId, false);
    end;

    local procedure TryGetDocAttachExtStorFields(var RecRef: RecordRef; var StoredExternallyFld: FieldRef; var ExternalUploadDateFld: FieldRef; var ExternalFilePathFld: FieldRef; var StoredInternallyFld: FieldRef): Boolean
    var
        ModuleInfo: ModuleInfo;
        ExternalStorageAppId: Guid;
    begin
        ExternalStorageAppId := '5f2e93a0-6083-4718-b05a-7ac89be5644d';
        if not NavApp.GetModuleInfo(ExternalStorageAppId, ModuleInfo) then
            exit(false);
        RecRef.Open(Database::"Document Attachment");
        if not NativeFieldMatches(RecRef, 8750, 'Stored Externally', FieldType::Boolean) or
           not NativeFieldMatches(RecRef, 8751, 'External Upload Date', FieldType::DateTime) or
           not NativeFieldMatches(RecRef, 8752, 'External File Path', FieldType::Text) or
           not NativeFieldMatches(RecRef, 8753, 'Stored Internally', FieldType::Boolean)
        then begin
            RecRef.Close();
            exit(false);
        end;
        StoredExternallyFld := RecRef.Field(8750);
        ExternalUploadDateFld := RecRef.Field(8751);
        ExternalFilePathFld := RecRef.Field(8752);
        StoredInternallyFld := RecRef.Field(8753);
        exit(true);
    end;

    [TryFunction]
    local procedure TryAssignNativeExternalStorageFields(var StoredExternallyFld: FieldRef; var ExternalUploadDateFld: FieldRef; var ExternalFilePathFld: FieldRef; var StoredInternallyFld: FieldRef; Offloaded: Boolean; StorageCode: Code[20]; Path: Text)
    begin
        StoredExternallyFld.Value := Offloaded;
        if Offloaded then
            ExternalUploadDateFld.Value := CurrentDateTime()
        else
            ExternalUploadDateFld.Value := 0DT;
        if Offloaded then
            ExternalFilePathFld.Value := StrSubstNo('%1:%2', StorageCode, Path)
        else
            ExternalFilePathFld.Value := '';
        StoredInternallyFld.Value := not Offloaded;
    end;

    local procedure LogNativeFieldMirrorFailure(RecSystemId: Guid; Offloaded: Boolean)
    var
        Dimensions: Dictionary of [Text, Text];
    begin
        Dimensions := NativeFieldMirrorFailureDimensions(RecSystemId, Offloaded);
        Session.LogMessage('BFA-EXTSTOR-01', 'Native external-storage field mirror failed.', Verbosity::Warning, DataClassification::SystemMetadata, TelemetryScope::ExtensionPublisher, Dimensions);
    end;

    /// <summary>Builds publisher telemetry from safe identifiers and fixed categories only.</summary>
    internal procedure NativeFieldMirrorFailureDimensions(RecSystemId: Guid; Offloaded: Boolean) Dimensions: Dictionary of [Text, Text]
    begin
        Dimensions.Add('systemId', Format(RecSystemId, 0, 4));
        Dimensions.Add('errorCode', 'NativeFieldAssignmentFailed');
        if Offloaded then
            Dimensions.Add('operation', 'SetNativeExternalStorageFields')
        else
            Dimensions.Add('operation', 'ClearNativeExternalStorageFields');
    end;

    var
        EventReporter: Codeunit "Storage Event Reporter ori";
}
