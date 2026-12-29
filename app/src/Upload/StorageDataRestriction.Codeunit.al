namespace Origo.Bifrost.Attachments;

using Microsoft.EServices.EDocument;
using Microsoft.Foundation.Attachment;
using Origo.Bifrost;
using System.IO;

/// <summary>
/// Blocks upload-internal and storage-setup tables from the generic <c>Data.Records.*</c>
/// message types.
///
/// Upload sessions/chunks are openly usable through the dedicated <c>Storage.Upload.*</c>
/// types (their <c>InherentPermissions</c> grant every user the needed rights), but the
/// generic data API must never read or write them — that would let a caller see another
/// user's in-flight chunks or tamper with sessions, bypassing the per-user isolation in
/// <see cref="Codeunit.StorageUploadMgt"/>.
///
/// <c>Storage Setup ori</c> is write-restricted (read stays allowed) so connector binding,
/// account id and base-path changes only happen through the setup UX/logic, not ad-hoc
/// generic writes.
///
/// <c>Data Exch.</c> and <c>Data Exch. Field</c> are write-restricted as well: entries and their
/// parsed fields are written by <c>DataExchange.Import.Run</c> and
/// <c>Storage.Upload.CommitToDataExchange</c>, which the write hint names.
///
/// The definition tables (<c>Data Exch. Def</c>, line, column, mapping and field mapping) are
/// write-restricted and point at <c>DataExchange.Definition.Import</c>. <c>DataExch Entry Link ori</c> and
/// <c>DataExch Entry Line ori</c> are written only by the Data Exchange types and point at <c>DataExchange.Entry.Delete</c>.
///
/// <c>Storage Attachment Link ori</c> is write-restricted the same way. Reads stay allowed
/// for audits. Legitimate rows are written by the attachment message types named in the
/// write hint. <c>Storage Attach. Meta ori</c> (capture metadata, #238) is write-restricted too and
/// written only by Storage.Attachment.CreateForRecord and Storage.Upload.CommitToRecord.
///
/// <c>Data Exchange Type</c> rows are write-restricted and point at <c>DataExchange.Type.Set</c>.
/// <c>Incoming Document."Data Exchange Type"</c> is field-restricted and points at
/// <c>Storage.Upload.CommitToRecord / DataExchange.Type.Set</c>. The rest of Incoming Document
/// stays writable through the generic data types.
///
/// Setup mode (Foundation <c>Bifrost Setup Mode ori</c> facade, read-only): while <c>IsActive()</c>
/// is true, only the setup/configuration tables are write-unrestricted. Foundation logs successful
/// <c>Data.Records.Set</c> writes; permission checks must not log writes. Setup/configuration: <c>Data Exchange Type</c>, <c>Data Exch. Def</c>,
/// <c>Data Exch. Line Def</c>, <c>Data Exch. Column Def</c>, <c>Data Exch. Mapping</c> and
/// <c>Data Exch. Field Mapping</c>. Protected (never open): <c>Storage Setup ori</c> (connector, account,
/// base path), upload sessions/chunks, <c>Data Exch.</c>, <c>Data Exch. Field</c>, <c>Storage Attachment Link ori</c>,
/// <c>DataExch Entry Link ori</c>, <c>DataExch Entry Line ori</c>, and the <c>Document Attachment</c> / <c>Incoming Document</c> field restrictions.
///
/// Foundation raises these events in the session of the calling user, for every table. Execute is inherent (#321), so a user
/// without this app's permission sets can still read other tables, and the restrictions apply to that user too.
/// It grants no access to data.
/// </summary>
codeunit 10035195 "Storage Data Restriction ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    var
        SetupMode: Codeunit "Bifrost Setup Mode ori";
        DataExchWriteHintTxt: Label 'DataExchange.Import.Run / Storage.Upload.CommitToDataExchange', Locked = true;
        MetaWriteHintTxt: Label 'Storage.Attachment.CreateForRecord / Storage.Upload.CommitToRecord', Locked = true;
        LinkWriteHintTxt: Label 'Storage.Attachment.Offload / Storage.Attachment.CreateLinked / Storage.Attachment.CreateForRecord', Locked = true;
        TypeSetHintTxt: Label 'DataExchange.Type.Set', Locked = true;
        IncomingTypeFieldHintTxt: Label 'Storage.Upload.CommitToRecord / DataExchange.Type.Set', Locked = true;
        DefinitionWriteHintTxt: Label 'DataExchange.Definition.Import', Locked = true;
        EntryLinkWriteHintTxt: Label 'DataExchange.Entry.Delete', Locked = true;

    [EventSubscriber(ObjectType::Table, Database::"Message Argument ori", 'OnAfterIsTableReadRestrictedForDataRecords', '', false, false)]
    local procedure RestrictUploadTablesFromRead(TableNo: Integer; var IsRestricted: Boolean)
    begin
        if IsUploadTable(TableNo) then
            IsRestricted := true;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Message Argument ori", 'OnAfterIsTableWriteRestrictedForDataRecords', '', false, false)]
    local procedure RestrictUploadTablesFromWrite(TableNo: Integer; Force: Boolean; var IsRestricted: Boolean)
    begin
        // Foundation 28.0.3.530 passes Force. A permission-granted force does not reopen these tables.
        if IsProtectedTable(TableNo) then begin
            IsRestricted := true;
            exit;
        end;
        // Setup mode (Foundation facade) opens only this app's setup/configuration tables.
        // Foundation logs successful Data.Records.Set writes. This permission check must not log
        // a duplicate write or report a write that later fails validation (#232, AC03 clarification).
        if IsSetupConfigurationTable(TableNo) then
            if not IsSetupModeActive() then
                IsRestricted := true;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Message Argument ori", 'OnGetDedicatedMessageTypeHintForWrite', '', false, false)]
    local procedure HintDataExchWrite(TableNo: Integer; var Hint: Text)
    begin
        if IsDataExchTable(TableNo) then
            Hint := DataExchWriteHintTxt;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Message Argument ori", 'OnGetDedicatedMessageTypeHintForWrite', '', false, false)]
    local procedure HintDefinitionWrite(TableNo: Integer; var Hint: Text)
    begin
        if IsDefinitionTable(TableNo) then
            Hint := DefinitionWriteHintTxt;
        if TableNo in [Database::"DataExch Entry Link ori", Database::"DataExch Entry Line ori"] then
            Hint := EntryLinkWriteHintTxt;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Message Argument ori", 'OnGetDedicatedMessageTypeHintForWrite', '', false, false)]
    local procedure HintAttachmentLinkWrite(TableNo: Integer; var Hint: Text)
    begin
        if IsAttachmentLinkTable(TableNo) then
            Hint := LinkWriteHintTxt;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Message Argument ori", 'OnGetDedicatedMessageTypeHintForWrite', '', false, false)]
    local procedure HintCaptureMetaWrite(TableNo: Integer; var Hint: Text)
    begin
        if TableNo = Database::"Storage Attach. Meta ori" then
            Hint := MetaWriteHintTxt;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Message Argument ori", 'OnGetDedicatedMessageTypeHintForWrite', '', false, false)]
    local procedure HintDataExchangeTypeWrite(TableNo: Integer; var Hint: Text)
    begin
        if IsDataExchangeTypeTable(TableNo) then
            Hint := TypeSetHintTxt;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Message Argument ori", 'OnGetDedicatedMessageTypeHintForField', '', false, false)]
    local procedure HintIncomingDocumentDataExchangeTypeField(TableNo: Integer; FieldNo: Integer; var Hint: Text)
    begin
        if (TableNo = Database::"Incoming Document") and (FieldNo = IncomingDocumentDataExchangeTypeFieldNo()) then
            Hint := IncomingTypeFieldHintTxt;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Message Argument ori", 'OnAfterIsFieldWriteRestrictedForDataRecords', '', false, false)]
    local procedure RestrictNativeExternalStorFieldsFromWrite(TableNo: Integer; FieldNo: Integer; Force: Boolean; var IsRestricted: Boolean)
    begin
        // Foundation 28.0.3.530 passes Force. A permission-granted force does not reopen these fields.
        if (TableNo = Database::"Document Attachment") and (FieldNo in [8750, 8751, 8752, 8753]) then
            IsRestricted := true;
        if (TableNo = Database::"Incoming Document") and (FieldNo = IncomingDocumentDataExchangeTypeFieldNo()) then
            IsRestricted := true;
        if Force and IsRestricted then
            IsRestricted := true;
    end;

    local procedure IsSetupModeActive(): Boolean
    var
        Active: Boolean;
        Handled: Boolean;
    begin
        OnBeforeIsSetupModeActive(Active, Handled);
        if Handled then
            exit(Active);
        exit(SetupMode.IsActive());
    end;

    /// <summary>Test seam: the test app cannot start Foundation setup mode (internal), so it overrides the answer here.</summary>
    [InternalEvent(false)]
    internal procedure OnBeforeIsSetupModeActive(var Active: Boolean; var Handled: Boolean)
    begin
    end;

    local procedure IsProtectedTable(TableNo: Integer): Boolean
    begin
        exit(IsUploadTable(TableNo) or IsStorageSetupTable(TableNo) or IsDataExchTable(TableNo) or IsAttachmentLinkTable(TableNo) or
            (TableNo in [Database::"DataExch Entry Link ori", Database::"DataExch Entry Line ori"]) or (TableNo = Database::"Storage Attach. Meta ori"));
    end;

    local procedure IsSetupConfigurationTable(TableNo: Integer): Boolean
    begin
        exit(IsDataExchangeTypeTable(TableNo) or IsDefinitionTable(TableNo));
    end;

    local procedure IsUploadTable(TableNo: Integer): Boolean
    begin
        exit(TableNo in [Database::"Storage Upload Session ori", Database::"Storage Upload Chunk ori"]);
    end;

    local procedure IsStorageSetupTable(TableNo: Integer): Boolean
    begin
        exit(TableNo = Database::"Storage Setup ori");
    end;

    local procedure IsDataExchTable(TableNo: Integer): Boolean
    begin
        exit(TableNo in [Database::"Data Exch.", Database::"Data Exch. Field"]);
    end;

    local procedure IsDefinitionTable(TableNo: Integer): Boolean
    begin
        exit(TableNo in [Database::"Data Exch. Def", Database::"Data Exch. Line Def", Database::"Data Exch. Column Def", Database::"Data Exch. Mapping", Database::"Data Exch. Field Mapping"]);
    end;

    local procedure IsAttachmentLinkTable(TableNo: Integer): Boolean
    begin
        exit(TableNo = Database::"Storage Attachment Link ori");
    end;

    local procedure IsDataExchangeTypeTable(TableNo: Integer): Boolean
    begin
        exit(TableNo = Database::"Data Exchange Type");
    end;

    local procedure IncomingDocumentDataExchangeTypeFieldNo(): Integer
    var
        IncomingDocument: Record "Incoming Document";
    begin
        exit(IncomingDocument.FieldNo("Data Exchange Type"));
    end;
}
