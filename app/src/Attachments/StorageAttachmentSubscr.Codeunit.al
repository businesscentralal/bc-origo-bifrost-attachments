namespace Origo.Bifrost.Attachments;

using Microsoft.EServices.EDocument;
using Microsoft.Foundation.Attachment;
using System.IO;
using System.Reflection;
using System.Utilities;

/// <summary>
/// Makes offloaded attachment content transparent to Business Central. Subscribes to the
/// attachment tables' content-read hooks and, when a record is offloaded (a
/// <c>Bifrost Storage Attachment Link</c> row exists), serves the content from external storage so
/// existing processes behave as if the file were still local. Also cleans up the remote copy
/// and the link when an attachment record is deleted. Capture details follow every copy that
/// Business Central makes of an attachment, offloaded or local (#349).
/// </summary>
codeunit 10035137 "Storage Attachment Subscr ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;
    Permissions = tabledata "Document Attachment" = r;

    var
        ReadFailedErr: Label 'The file could not be read from external storage. Contact your administrator.', Comment = 'is-IS=Ekki tókst að lesa skrána úr ytri skráageymslu. Hafðu samband við kerfisstjóra.';

    [EventSubscriber(ObjectType::Table, Database::"Incoming Document Attachment", 'OnGetBinaryContent', '', false, false)]
    local procedure ServeIncomingDocumentContent(var Sender: Record "Incoming Document Attachment"; var TempBlob: Codeunit "Temp Blob"; IncomingDocumentEntryNo: Integer)
    var
        Link: Record "Storage Attachment Link ori";
    begin
        if TempBlob.HasValue() then
            exit;
        if not FindReadLink(Database::"Incoming Document Attachment", Sender.SystemId, Link) then
            exit;
        FetchLinkedContent(Link, TempBlob);
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Incoming Doc. with Data. Exch.", 'OnBeforeSetSourceForDataExch', '', false, false)]
    local procedure ServeIncomingDataExchangeContent(IncomingDocument: Record "Incoming Document"; var DataExch: Record "Data Exch."; DataExchDef: Record "Data Exch. Def"; var Result: Boolean; var IsHandled: Boolean)
    var
        IncomingDocumentAttachment: Record "Incoming Document Attachment";
        Link: Record "Storage Attachment Link ori";
        TempBlob: Codeunit "Temp Blob";
        ContentStream: InStream;
    begin
        // The base data-exchange runner reads Content directly instead of calling GetContent.
        // Keep external handlers and unlinked attachments on the standard base-app path.
        if IsHandled or (DataExchDef."Ext. Data Handling Codeunit" <> 0) then
            exit;
        IncomingDocumentAttachment.SetLoadFields(Name);
        if not IncomingDocument.GetMainAttachment(IncomingDocumentAttachment) then
            exit;
        if not FindReadLink(Database::"Incoming Document Attachment", IncomingDocumentAttachment.SystemId, Link) then
            exit;
        if not IncomingDocumentAttachment.GetContent(TempBlob) then
            exit;

        TempBlob.CreateInStream(ContentStream);
        DataExch.InsertRec(IncomingDocumentAttachment.Name, ContentStream, DataExchDef.Code);
        DataExch.Validate("Incoming Entry No.", IncomingDocument."Entry No.");
        DataExch.Modify(true);
        Result := true;
        IsHandled := true;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Document Attachment", 'OnBeforeGetAsTempBlob', '', false, false)]
    local procedure ServeDocumentAttachmentAsTempBlob(var DocumentAttachment: Record "Document Attachment"; var TempBlob: Codeunit "Temp Blob"; var IsHandled: Boolean)
    var
        Link: Record "Storage Attachment Link ori";
    begin
        // A Bifrost link owns the bytes. Microsoft's external-storage module also subscribes and,
        // because the native mirror sets Stored Externally, claims the read and looks in its own account.
        // Serve the linked file even when that subscriber already set IsHandled.
        if not FindReadLink(Database::"Document Attachment", DocumentAttachment.SystemId, Link) then begin
            if IsHandled then
                LogReadAlreadyHandled(DocumentAttachment.SystemId);
            exit;
        end;
        KeepMicrosoftModuleFromClaimingRead(DocumentAttachment);
        FetchLinkedContent(Link, TempBlob);
        IsHandled := true;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Document Attachment", 'OnBeforeModifyEvent', '', false, false)]
    local procedure RestoreStoredInternallyBeforeWrite(var Rec: Record "Document Attachment"; var xRec: Record "Document Attachment"; RunTrigger: Boolean)
    begin
        // The read subscribers mark Stored Internally on the caller's record so Microsoft's
        // module does not claim the bytes. A later Modify, such as Document Attachment Details
        // saving Rec after HasContent, would persist that mark next to Stored Externally and
        // empty media. Put the persisted false back before the write. Rows without a Bifrost
        // link, including Microsoft's own offloads, are left alone.
        // Modify(false) still writes the caller's fields, so a false RunTrigger does not skip the restore.
        // Rename writes only the primary key and does not run OnModify, so it cannot persist the mark.
        if Rec.IsTemporary() or xRec.IsTemporary() then
            exit;
        if (not RunTrigger) and (xRec.SystemId <> Rec.SystemId) then
            exit;
        RestorePersistedStoredInternally(Rec);
    end;

    [EventSubscriber(ObjectType::Table, Database::"Document Attachment", 'OnBeforeInsertEvent', '', false, false)]
    local procedure RestoreStoredInternallyBeforeInsert(var Rec: Record "Document Attachment"; RunTrigger: Boolean)
    begin
        // TransferFields from a record just marked by HasContent copies Stored Internally onto the new row.
        // Insert assigns a new SystemId before this event, so the copy is recognized by the mirrored external path of the existing Bifrost link.
        // Insert(false) still writes that copy. Rename is safe: it writes only the primary key and does not run OnInsert or OnModify.
        if Rec.IsTemporary() then
            exit;
        RestorePersistedStoredInternally(Rec);
    end;

    [EventSubscriber(ObjectType::Table, Database::"Document Attachment", 'OnInsertOnBeforeCheckDocRefID', '', false, false)]
    local procedure CheckCopyContent(var DocumentAttachment: Record "Document Attachment"; var IsHandled: Boolean)
    begin
        AllowOffloadedCopy(DocumentAttachment, IsHandled);
    end;

    /// <summary>Allows only identifiable offloaded copies to pass the local-content insert check.</summary>
    internal procedure AllowOffloadedCopy(var DocumentAttachment: Record "Document Attachment"; var IsHandled: Boolean)
    var
        SourceLink: Record "Storage Attachment Link ori";
        HasCandidates: Boolean;
    begin
        if DocumentAttachment.IsTemporary() or DocumentAttachment."Document Reference ID".HasValue() then
            exit;
        if ResolveCopySource(DocumentAttachment, SourceLink, HasCandidates) or HasCandidates then
            IsHandled := true;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Document Attachment", 'OnAfterInsertEvent', '', false, false)]
    [InherentPermissions(PermissionObjectType::TableData, Database::"Storage Attachment Link ori", 'RI')]
    [InherentPermissions(PermissionObjectType::TableData, Database::"Storage Setup ori", 'R')]
    local procedure LinkOffloadedCopy(var Rec: Record "Document Attachment"; RunTrigger: Boolean)
    var
        SourceLink: Record "Storage Attachment Link ori";
        CopyLink: Record "Storage Attachment Link ori";
        AttachmentMgt: Codeunit "Storage Attachment Mgt ori";
    begin
        if Rec.IsTemporary() or Rec."Document Reference ID".HasValue() then
            exit;
        if CopyLink.Get(Database::"Document Attachment", Rec.SystemId) then
            exit;
        if not FindCopySource(Rec, SourceLink) then
            exit;
        CopyLink := SourceLink;
        CopyLink."Record System Id" := Rec.SystemId;
        Clear(CopyLink.SystemId);
        CopyLink.Insert(true);
        if NativeExternalPath(Rec) = '' then
            AttachmentMgt.SetNativeExternalStorageFields(Rec.SystemId, CopyLink."Storage Code", CopyLink."Storage Path");
    end;

    [EventSubscriber(ObjectType::Table, Database::"Document Attachment", 'OnAfterInsertEvent', '', false, false)]
    [InherentPermissions(PermissionObjectType::TableData, Database::"Storage Attach. Meta ori", 'RI')]
    local procedure CopyCaptureDetails(var Rec: Record "Document Attachment"; RunTrigger: Boolean)
    var
        SourceMeta: Record "Storage Attach. Meta ori";
        CopyMeta: Record "Storage Attach. Meta ori";
    begin
        if Rec.IsTemporary() then
            exit;
        if not FindCaptureDetailsSource(Rec, SourceMeta) then
            exit;
        CopyMeta := SourceMeta;
        CopyMeta."Attachment System Id" := Rec.SystemId;
        Clear(CopyMeta.SystemId);
        CopyMeta.Insert(true);
    end;

    /// <summary>Finds the capture details of the attachment that Business Central copied, without guessing between different details.</summary>
    /// <param name="Attachment">The inserted attachment.</param>
    /// <param name="SourceMeta">The details to copy.</param>
    /// <returns>True when attachments with the same ID, file name and extension all have the same details.</returns>
    [InherentPermissions(PermissionObjectType::TableData, Database::"Storage Attach. Meta ori", 'R')]
    internal procedure FindCaptureDetailsSource(Attachment: Record "Document Attachment"; var SourceMeta: Record "Storage Attach. Meta ori"): Boolean
    var
        Candidate: Record "Storage Attach. Meta ori";
        Found: Boolean;
    begin
        // Business Central keeps the ID on a copy; a new attachment gets an ID no other attachment has.
        if Attachment.ID = 0 then
            exit(false);
        Candidate.SetCurrentKey("Attachment ID");
        Candidate.SetRange("Attachment ID", Attachment.ID);
        if Candidate.FindSet() then
            repeat
                if IsSameFileOfOtherAttachment(Candidate."Attachment System Id", Attachment) then
                    if not Found then begin
                        SourceMeta := Candidate;
                        Found := true;
                    end else
                        if not Candidate.HasSameDetails(SourceMeta) then begin
                            Session.LogMessage('BFA-COPY-349', 'Ambiguous attachment copy; capture details were not copied.', Verbosity::Warning, DataClassification::SystemMetadata, TelemetryScope::ExtensionPublisher, 'attachmentId', Format(Attachment.ID, 0, 9));
                            exit(false);
                        end;
            until Candidate.Next() = 0;
        exit(Found);
    end;

    local procedure IsSameFileOfOtherAttachment(SourceSystemId: Guid; Attachment: Record "Document Attachment"): Boolean
    var
        SourceAttachment: Record "Document Attachment";
    begin
        if SourceSystemId = Attachment.SystemId then
            exit(false);
        SourceAttachment.SetLoadFields("File Name", "File Extension");
        if not SourceAttachment.GetBySystemId(SourceSystemId) then
            exit(false);
        exit((SourceAttachment."File Name" = Attachment."File Name") and (SourceAttachment."File Extension" = Attachment."File Extension"));
    end;

    /// <summary>Identifies an offloaded BC copy without guessing between different stored files.</summary>
    /// <param name="Attachment">The copied attachment, before or after insertion.</param>
    /// <param name="SourceLink">The unambiguous source storage link.</param>
    /// <returns>True when matching links identify the same file and size.</returns>
    internal procedure FindCopySource(Attachment: Record "Document Attachment"; var SourceLink: Record "Storage Attachment Link ori"): Boolean
    var
        HasCandidates: Boolean;
    begin
        exit(ResolveCopySource(Attachment, SourceLink, HasCandidates));
    end;

    [InherentPermissions(PermissionObjectType::TableData, Database::"Storage Attachment Link ori", 'RM')]
    [InherentPermissions(PermissionObjectType::TableData, Database::"Storage Setup ori", 'R')]
    local procedure ResolveCopySource(Attachment: Record "Document Attachment"; var SourceLink: Record "Storage Attachment Link ori"; var HasCandidates: Boolean): Boolean
    var
        Candidate: Record "Storage Attachment Link ori";
        AttachmentMgt: Codeunit "Storage Attachment Mgt ori";
        Found: Boolean;
        Ambiguous: Boolean;
        FileName: Text;
    begin
        if Attachment.ID = 0 then
            exit(false);
        FileName := Attachment."File Name";
        if Attachment."File Extension" <> '' then
            FileName += '.' + Attachment."File Extension";
        Candidate.SetCurrentKey("Table ID", "Attachment ID");
        Candidate.SetRange("Table ID", Database::"Document Attachment");
        Candidate.SetRange("Attachment ID", Attachment.ID);
        Candidate.SetLoadFields("File Name", "Content Size", "Storage Code", "Storage Path", "Created Storage File", "Offloaded At", "Offloaded By");
        if Candidate.FindSet() then
            repeat
                if (Candidate."Record System Id" <> Attachment.SystemId) and (Candidate."File Name" = FileName) and
                   CandidateMatchesNativePath(Attachment, Candidate)
                then begin
                    HasCandidates := true;
                    if not Found then begin
                        SourceLink := Candidate;
                        Found := true;
                    end else
                        if (Candidate."Content Size" <> SourceLink."Content Size") or
                           not AttachmentMgt.LinkMatches(Candidate, SourceLink."Storage Code", SourceLink."Storage Path", false)
                        then
                            Ambiguous := true;
                end;
            until Candidate.Next() = 0;
        if Ambiguous then begin
            // Insert(false) can bypass the content check. Keep every possible source file in
            // that case too, even if BC subsequently deletes the original attachments.
            Candidate.FindSet(true);
            repeat
                if (Candidate."Record System Id" <> Attachment.SystemId) and (Candidate."File Name" = FileName) and
                   CandidateMatchesNativePath(Attachment, Candidate)
                then begin
                    Candidate."Created Storage File" := false;
                    Candidate.Modify(false);
                end;
            until Candidate.Next() = 0;
            Session.LogMessage('BFA-COPY-348', 'Ambiguous offloaded attachment copy; stored files preserved without selecting a source.', Verbosity::Warning, DataClassification::SystemMetadata, TelemetryScope::ExtensionPublisher, 'attachmentId', Format(Attachment.ID, 0, 9));
            exit(false);
        end;
        exit(Found);
    end;

    local procedure NativeExternalPath(Attachment: Record "Document Attachment"): Text
    var
        AttachmentRef: RecordRef;
    begin
        AttachmentRef.GetTable(Attachment);
        if AttachmentRef.FieldExist(8752) then
            exit(Format(AttachmentRef.Field(8752).Value));
        exit('');
    end;

    local procedure CandidateMatchesNativePath(Attachment: Record "Document Attachment"; Candidate: Record "Storage Attachment Link ori"): Boolean
    var
        Setup: Record "Storage Setup ori";
        AttachmentMgt: Codeunit "Storage Attachment Mgt ori";
        ExternalPath: Text;
        StorageCode: Code[20];
        ColonAt: Integer;
    begin
        ExternalPath := NativeExternalPath(Attachment);
        if ExternalPath = '' then
            exit(true);
        ColonAt := StrPos(ExternalPath, ':');
        if ColonAt <= 1 then
            exit(false);
        StorageCode := CopyStr(CopyStr(ExternalPath, 1, ColonAt - 1), 1, MaxStrLen(StorageCode));
        if not Setup.Get(StorageCode) then
            exit(false);
        exit(AttachmentMgt.LinkMatches(Candidate, StorageCode, CopyStr(ExternalPath, ColonAt + 1), false));
    end;

    [InherentPermissions(PermissionObjectType::TableData, Database::"Storage Attachment Link ori", 'R')]
    local procedure RestorePersistedStoredInternally(var Rec: Record "Document Attachment")
    var
        Link: Record "Storage Attachment Link ori";
        RecRef: RecordRef;
        StoredExternallyFld: FieldRef;
        ExternalFilePathFld: FieldRef;
        StoredInternallyFld: FieldRef;
        StoredExternally: Boolean;
        StoredInternally: Boolean;
    begin
        RecRef.GetTable(Rec);
        if not RecRef.FieldExist(8750) or not RecRef.FieldExist(8752) or not RecRef.FieldExist(8753) then begin
            RecRef.Close();
            exit;
        end;
        StoredExternallyFld := RecRef.Field(8750);
        ExternalFilePathFld := RecRef.Field(8752);
        StoredInternallyFld := RecRef.Field(8753);
        StoredExternally := StoredExternallyFld.Value;
        StoredInternally := StoredInternallyFld.Value;
        if StoredExternally and StoredInternally and (Format(ExternalFilePathFld.Value) <> '') then
            if Link.Get(Database::"Document Attachment", Rec.SystemId) or MirroredPathHasBifrostLink(Format(ExternalFilePathFld.Value)) then
                if TryClearStoredInternally(StoredInternallyFld) then
                    RecRef.SetTable(Rec)
                else
                    ClearLastError();
        RecRef.Close();
    end;

    local procedure MirroredPathHasBifrostLink(ExternalPath: Text): Boolean
    var
        Link: Record "Storage Attachment Link ori";
        RequestMgt: Codeunit "Storage Request Mgt ori";
        StorageCode: Code[20];
        StoragePath: Text;
        ColonAt: Integer;
    begin
        // Field 8752 is stored as "<storage code>:<storage path>", matching Storage Attachment Link ori.
        ColonAt := StrPos(ExternalPath, ':');
        if ColonAt <= 1 then
            exit(false);
        StorageCode := CopyStr(CopyStr(ExternalPath, 1, ColonAt - 1), 1, MaxStrLen(StorageCode));
        StoragePath := CopyStr(ExternalPath, ColonAt + 1);
        if (StorageCode = '') or (StoragePath = '') then
            exit(false);
        // Compare canonical paths (#75): a mirrored or stored value with outer slashes still names the same file.
        // The comparison is exact and case-sensitive, so a mismatch only keeps the local content flag.
        StoragePath := RequestMgt.CanonicalPath(StoragePath);
        Link.ReadIsolation := IsolationLevel::ReadCommitted;
        Link.SetLoadFields("Table ID", "Storage Code", "Storage Path");
        Link.SetRange("Table ID", Database::"Document Attachment");
        Link.SetRange("Storage Code", StorageCode);
        if Link.FindSet() then
            repeat
                if RequestMgt.PathsEqual(RequestMgt.CanonicalPath(Link."Storage Path"), StoragePath, true) then
                    exit(true);
            until Link.Next() = 0;
        exit(false);
    end;

    [EventSubscriber(ObjectType::Table, Database::"Document Attachment", 'OnBeforeExportToStream', '', false, false)]
    local procedure ServeDocumentAttachmentToStream(var DocumentAttachment: Record "Document Attachment"; var AttachmentOutStream: OutStream; var IsHandled: Boolean)
    var
        Link: Record "Storage Attachment Link ori";
        TempBlob: Codeunit "Temp Blob";
        ContentInStream: InStream;
    begin
        if not FindReadLink(Database::"Document Attachment", DocumentAttachment.SystemId, Link) then begin
            if IsHandled then
                LogReadAlreadyHandled(DocumentAttachment.SystemId);
            exit;
        end;
        KeepMicrosoftModuleFromClaimingRead(DocumentAttachment);
        FetchLinkedContent(Link, TempBlob);
        TempBlob.CreateInStream(ContentInStream);
        CopyStream(AttachmentOutStream, ContentInStream);
        IsHandled := true;
    end;

    // The four standard reads above run as any user who may open the attachment. The grants below cover
    // that read only (#355); the storage tables stay closed to the user everywhere else.
    [InherentPermissions(PermissionObjectType::TableData, Database::"Storage Attachment Link ori", 'R')]
    local procedure FindReadLink(TableId: Integer; RecSystemId: Guid; var Link: Record "Storage Attachment Link ori"): Boolean
    begin
        Link.SetLoadFields("Storage Code", "Storage Path");
        exit(Link.Get(TableId, RecSystemId));
    end;

    local procedure FetchLinkedContent(var Link: Record "Storage Attachment Link ori"; var TempBlob: Codeunit "Temp Blob")
    var
        StorageSetup: Record "Storage Setup ori";
    begin
        // Asked here, outside the grant: a user with storage rights keeps the connector's own error.
        if StorageSetup.ReadPermission() then begin
            FetchWithReadGrant(Link, TempBlob);
            exit;
        end;
        // The connector's text may name the storage path or the connection, so nobody else sees it.
        if TryFetchWithReadGrant(Link, TempBlob) then
            exit;
        ClearLastError();
        Session.LogMessage('BFA-READ-355', 'Attachment content could not be read from external storage.', Verbosity::Warning, DataClassification::SystemMetadata, TelemetryScope::ExtensionPublisher, 'attachmentSystemId', Format(Link."Record System Id", 0, 4), 'tableId', Format(Link."Table ID", 0, 9));
        Error(ReadFailedErr);
    end;

    [TryFunction]
    local procedure TryFetchWithReadGrant(var Link: Record "Storage Attachment Link ori"; var TempBlob: Codeunit "Temp Blob")
    begin
        FetchWithReadGrant(Link, TempBlob);
    end;

    [InherentPermissions(PermissionObjectType::TableData, Database::"Storage Setup ori", 'R')]
    [InherentPermissions(PermissionObjectType::TableData, Database::"Storage Mock Entry ori", 'R')]
    local procedure FetchWithReadGrant(var Link: Record "Storage Attachment Link ori"; var TempBlob: Codeunit "Temp Blob")
    var
        AttachmentMgt: Codeunit "Storage Attachment Mgt ori";
    begin
        AttachmentMgt.FetchContent(Link."Storage Code", Link."Storage Path", TempBlob);
    end;

    [EventSubscriber(ObjectType::Table, Database::"Document Attachment", 'OnBeforeHasContent', '', false, false)]
    [InherentPermissions(PermissionObjectType::TableData, Database::"Storage Attachment Link ori", 'R')]
    local procedure ReportOffloadedDocumentAttachmentHasContent(var DocumentAttachment: Record "Document Attachment"; var AttachmentIsAvailable: Boolean; var IsHandled: Boolean)
    var
        Link: Record "Storage Attachment Link ori";
    begin
        // Offloaded attachments have no local media, but the file is still available from storage,
        // so the UI must keep treating them as having content (download/preview stay enabled).
        Link.SetLoadFields("Storage Code");
        if not Link.Get(Database::"Document Attachment", DocumentAttachment.SystemId) then begin
            if IsHandled then
                LogReadAlreadyHandled(DocumentAttachment.SystemId);
            exit;
        end;
        KeepMicrosoftModuleFromClaimingRead(DocumentAttachment);
        AttachmentIsAvailable := true;
        IsHandled := true;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Incoming Document Attachment", 'OnAfterDeleteEvent', '', false, false)]
    local procedure CleanupIncomingDocumentAttachment(var Rec: Record "Incoming Document Attachment"; RunTrigger: Boolean)
    var
        Link: Record "Storage Attachment Link ori";
    begin
        if Rec.IsTemporary() then
            exit;
        RemoveLink(Database::"Incoming Document Attachment", Rec.SystemId, Link.WritePermission());
    end;

    [EventSubscriber(ObjectType::Table, Database::"Document Attachment", 'OnAfterDeleteEvent', '', false, false)]
    local procedure CleanupDocumentAttachment(var Rec: Record "Document Attachment"; RunTrigger: Boolean)
    var
        Link: Record "Storage Attachment Link ori";
    begin
        if Rec.IsTemporary() then
            exit;
        RemoveLink(Database::"Document Attachment", Rec.SystemId, Link.WritePermission());
        RemoveCaptureMeta(Rec.SystemId);
    end;

    [InherentPermissions(PermissionObjectType::TableData, Database::"Storage Attach. Meta ori", 'RD')]
    local procedure RemoveCaptureMeta(RecSystemId: Guid)
    var
        AttachmentMgt: Codeunit "Storage Attachment Mgt ori";
    begin
        AttachmentMgt.DeleteCaptureMeta(RecSystemId);
    end;

    [InherentPermissions(PermissionObjectType::TableData, Database::"Storage Attachment Link ori", 'RD')]
    [InherentPermissions(PermissionObjectType::TableData, Database::"Storage Setup ori", 'R')]
    local procedure RemoveLink(TableId: Integer; RecSystemId: Guid; CanDeleteRemote: Boolean)
    var
        Link: Record "Storage Attachment Link ori";
        StorageSetup: Record "Storage Setup ori";
        AttachmentMgt: Codeunit "Storage Attachment Mgt ori";
    begin
        Link.SetLoadFields("Storage Code", "Storage Path", "Created Storage File");
        if not Link.Get(TableId, RecSystemId) then
            exit;
        Link.Delete(true);
        if not Link."Created Storage File" then
            exit;
        StorageSetup.SetLoadFields(Code);
        if not StorageSetup.Get(Link."Storage Code") then
            exit;
        if AttachmentMgt.IsStorageFileLinked(Link."Storage Code", Link."Storage Path") then
            exit;
        if not CanDeleteRemote then begin
            Session.LogMessage('BFA-RIGHTS-348', 'Attachment link removed; storage file retained because the user has no storage rights.', Verbosity::Warning, DataClassification::SystemMetadata, TelemetryScope::ExtensionPublisher, 'tableId', Format(TableId, 0, 9));
            exit;
        end;
        if AttachmentMgt.RemoteWritesInTransaction(Link."Storage Code") then
            AttachmentMgt.DeleteRemote(Link."Storage Code", Link."Storage Path")
        else
            if not TryDeleteRemote(AttachmentMgt, Link."Storage Code", Link."Storage Path") then
                ClearLastError();
    end;

    [TryFunction]
    local procedure TryDeleteRemote(var AttachmentMgt: Codeunit "Storage Attachment Mgt ori"; StorageCode: Code[20]; Path: Text)
    begin
        AttachmentMgt.DeleteRemote(StorageCode, Path);
    end;

    local procedure KeepMicrosoftModuleFromClaimingRead(var DocumentAttachment: Record "Document Attachment")
    var
        RecRef: RecordRef;
        StoredInternallyFld: FieldRef;
    begin
        // Field 8753 is Stored Internally on External Storage - Document Attachments.
        // That module claims the read when Stored Externally is set and Stored Internally is not,
        // and it does not look at IsHandled. The native mirror sets exactly that pair.
        // Marking the in-memory record internally stored makes that subscriber leave the read alone.
        // RestorePersistedStoredInternally puts the persisted false back before Modify or Insert.
        RecRef.GetTable(DocumentAttachment);
        if not RecRef.FieldExist(8753) then begin
            RecRef.Close();
            exit;
        end;
        StoredInternallyFld := RecRef.Field(8753);
        if TryMarkStoredInternally(StoredInternallyFld) then
            RecRef.SetTable(DocumentAttachment)
        else
            ClearLastError();
        RecRef.Close();
    end;

    [TryFunction]
    local procedure TryMarkStoredInternally(var StoredInternallyFld: FieldRef)
    begin
        StoredInternallyFld.Value := true;
    end;

    [TryFunction]
    local procedure TryClearStoredInternally(var StoredInternallyFld: FieldRef)
    begin
        StoredInternallyFld.Value := false;
    end;

    local procedure LogReadAlreadyHandled(RecSystemId: Guid)
    begin
        Session.LogMessage('BFA-EXTSTOR-02', 'Document Attachment read already handled before Bifrost subscriber ran.', Verbosity::Warning, DataClassification::SystemMetadata, TelemetryScope::ExtensionPublisher, 'systemId', Format(RecSystemId, 0, 4));
    end;
}
