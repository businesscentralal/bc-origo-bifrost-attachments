namespace Origo.Bifrost.Attachments.Test;

using Microsoft.EServices.EDocument;
using Microsoft.Foundation.Attachment;
using Microsoft.Sales.Customer;
using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.IO;
using System.Text;
using System.Utilities;

/// <summary>Story 314: public dispatcher permission refusals, isolated rights, unchanged fixtures and granted retries.</summary>
codeunit 96251 "Storage Permission 314 ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    var
        LibraryAssert: Codeunit System.TestLibraries.Utilities."Library Assert";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        MockState: Codeunit "Storage Mock State";
        Staging: Codeunit "Blob Staging ori";
        StorageCode: Code[20];
        CustomerNo: Code[20];
        DefinitionCode: Code[20];
        FixtureAttachmentId: Guid;
        FixtureUploadId: Guid;
        StagingId: Guid;
        FixtureEntryNo: Integer;
        IncomingEntryNo: Integer;
        Snapshot: Text;
        LanguageId: Integer;

    [Test]
    /// <summary>AC1/AC2/AC3: Account.List refuses missing setup read before any data or effect, then succeeds when granted.</summary>
    procedure Scenario_AC01_AccountList_MissingSetupRead()
    begin
        // #314 | Independent of WorkDate | One missing right at the public dispatcher.
        CheckStorage(Enum::"Message Type ori"::"Storage.Account.List");
    end;

    [Test]
    /// <summary>AC1/AC2/AC3: Attachment.CreateFromStaging refuses missing setup read before any data or effect, then succeeds when granted.</summary>
    procedure Scenario_AC01_AttachmentCreateFromStaging_MissingSetupRead()
    begin
        // #314 | Independent of WorkDate | One missing right at the public dispatcher.
        CheckStorage(Enum::"Message Type ori"::"Storage.Attachment.CreateFromStaging");
    end;

    [Test]
    /// <summary>AC1/AC2/AC3: Attachment.CreateLinked refuses missing setup read before any data or effect, then succeeds when granted.</summary>
    procedure Scenario_AC01_AttachmentCreateLinked_MissingSetupRead()
    begin
        // #314 | Independent of WorkDate | One missing right at the public dispatcher.
        CheckStorage(Enum::"Message Type ori"::"Storage.Attachment.CreateLinked");
    end;

    [Test]
    /// <summary>AC1/AC2/AC3: Attachment.Restore refuses missing setup read before any data or effect, then succeeds when granted.</summary>
    procedure Scenario_AC01_AttachmentRestore_MissingSetupRead()
    begin
        // #314 | Independent of WorkDate | One missing right at the public dispatcher.
        CheckStorage(Enum::"Message Type ori"::"Storage.Attachment.Restore");
    end;

    [Test]
    /// <summary>AC1/AC2/AC3: Directory.Create refuses missing setup read before any data or effect, then succeeds when granted.</summary>
    procedure Scenario_AC01_DirectoryCreate_MissingSetupRead()
    begin
        // #314 | Independent of WorkDate | One missing right at the public dispatcher.
        CheckStorage(Enum::"Message Type ori"::"Storage.Directory.Create");
    end;

    [Test]
    /// <summary>AC1/AC2/AC3: Directory.Delete refuses missing setup read before any data or effect, then succeeds when granted.</summary>
    procedure Scenario_AC01_DirectoryDelete_MissingSetupRead()
    begin
        // #314 | Independent of WorkDate | One missing right at the public dispatcher.
        CheckStorage(Enum::"Message Type ori"::"Storage.Directory.Delete");
    end;

    [Test]
    /// <summary>AC1/AC2/AC3: Directory.Exists refuses missing setup read before any data or effect, then succeeds when granted.</summary>
    procedure Scenario_AC01_DirectoryExists_MissingSetupRead()
    begin
        // #314 | Independent of WorkDate | One missing right at the public dispatcher.
        CheckStorage(Enum::"Message Type ori"::"Storage.Directory.Exists");
    end;

    [Test]
    /// <summary>AC1/AC2/AC3: Directory.List refuses missing setup read before any data or effect, then succeeds when granted.</summary>
    procedure Scenario_AC01_DirectoryList_MissingSetupRead()
    begin
        // #314 | Independent of WorkDate | One missing right at the public dispatcher.
        CheckStorage(Enum::"Message Type ori"::"Storage.Directory.List");
    end;

    [Test]
    /// <summary>AC1/AC2/AC3: File.Copy refuses missing setup read before any data or effect, then succeeds when granted.</summary>
    procedure Scenario_AC01_FileCopy_MissingSetupRead()
    begin
        // #314 | Independent of WorkDate | One missing right at the public dispatcher.
        CheckStorage(Enum::"Message Type ori"::"Storage.File.Copy");
    end;

    [Test]
    /// <summary>AC1/AC2/AC3: File.CopyToStaging refuses missing setup read before any data or effect, then succeeds when granted.</summary>
    procedure Scenario_AC01_FileCopyToStaging_MissingSetupRead()
    begin
        // #314 | Independent of WorkDate | One missing right at the public dispatcher.
        CheckStorage(Enum::"Message Type ori"::"Storage.File.CopyToStaging");
    end;

    [Test]
    /// <summary>AC1/AC2/AC3: File.Create refuses missing setup read before any data or effect, then succeeds when granted.</summary>
    procedure Scenario_AC01_FileCreate_MissingSetupRead()
    begin
        // #314 | Independent of WorkDate | One missing right at the public dispatcher.
        CheckStorage(Enum::"Message Type ori"::"Storage.File.Create");
    end;

    [Test]
    /// <summary>AC1/AC2/AC3: File.CreateFromStaging refuses missing setup read before any data or effect, then succeeds when granted.</summary>
    procedure Scenario_AC01_FileCreateFromStaging_MissingSetupRead()
    begin
        // #314 | Independent of WorkDate | One missing right at the public dispatcher.
        CheckStorage(Enum::"Message Type ori"::"Storage.File.CreateFromStaging");
    end;

    [Test]
    /// <summary>AC1/AC2/AC3: File.Delete refuses missing setup read before any data or effect, then succeeds when granted.</summary>
    procedure Scenario_AC01_FileDelete_MissingSetupRead()
    begin
        // #314 | Independent of WorkDate | One missing right at the public dispatcher.
        CheckStorage(Enum::"Message Type ori"::"Storage.File.Delete");
    end;

    [Test]
    /// <summary>AC1/AC2/AC3: File.Exists refuses missing setup read before any data or effect, then succeeds when granted.</summary>
    procedure Scenario_AC01_FileExists_MissingSetupRead()
    begin
        // #314 | Independent of WorkDate | One missing right at the public dispatcher.
        CheckStorage(Enum::"Message Type ori"::"Storage.File.Exists");
    end;

    [Test]
    /// <summary>AC1/AC2/AC3: File.Get refuses missing setup read before any data or effect, then succeeds when granted.</summary>
    procedure Scenario_AC01_FileGet_MissingSetupRead()
    begin
        // #314 | Independent of WorkDate | One missing right at the public dispatcher.
        CheckStorage(Enum::"Message Type ori"::"Storage.File.Get");
    end;

    [Test]
    /// <summary>AC1/AC2/AC3: File.List refuses missing setup read before any data or effect, then succeeds when granted.</summary>
    procedure Scenario_AC01_FileList_MissingSetupRead()
    begin
        // #314 | Independent of WorkDate | One missing right at the public dispatcher.
        CheckStorage(Enum::"Message Type ori"::"Storage.File.List");
    end;

    [Test]
    /// <summary>AC1/AC2/AC3: File.Move refuses missing setup read before any data or effect, then succeeds when granted.</summary>
    procedure Scenario_AC01_FileMove_MissingSetupRead()
    begin
        // #314 | Independent of WorkDate | One missing right at the public dispatcher.
        CheckStorage(Enum::"Message Type ori"::"Storage.File.Move");
    end;

    [Test]
    /// <summary>AC1/AC2/AC3: Upload.Begin refuses missing setup read before any data or effect, then succeeds when granted.</summary>
    procedure Scenario_AC01_UploadBegin_MissingSetupRead()
    begin
        // #314 | Independent of WorkDate | One missing right at the public dispatcher.
        CheckStorage(Enum::"Message Type ori"::"Storage.Upload.Begin");
    end;

    [Test]
    /// <summary>AC1/AC2/AC3: Upload.Commit refuses missing setup read before any data or effect, then succeeds when granted.</summary>
    procedure Scenario_AC01_UploadCommit_MissingSetupRead()
    begin
        // #314 | Independent of WorkDate | One missing right at the public dispatcher.
        CheckStorage(Enum::"Message Type ori"::"Storage.Upload.Commit");
    end;

    [Test]
    /// <summary>AC1/AC2/AC3: Definition.List checks Data Exch. Def outside the elevated query codeunit.</summary>
    procedure Scenario_AC01_DefinitionList_MissingDefRead()
    begin
        // #314 | Independent of WorkDate | Isolate every table used by this list.
        CheckList(Enum::"Message Type ori"::"DataExchange.Definition.List", 'Storage79 Def ori', Database::"Data Exch. Def");
    end;

    [Test]
    /// <summary>AC1/AC2/AC3: Definition.List checks Data Exch. Line Def outside the elevated query codeunit.</summary>
    procedure Scenario_AC01_DefinitionList_MissingLineRead()
    begin
        // #314 | Independent of WorkDate | Isolate every table used by this list.
        CheckList(Enum::"Message Type ori"::"DataExchange.Definition.List", 'Storage79 Line ori', Database::"Data Exch. Line Def");
    end;

    [Test]
    /// <summary>AC1/AC2/AC3: Definition.List checks Data Exch. Mapping outside the elevated query codeunit.</summary>
    procedure Scenario_AC01_DefinitionList_MissingMapRead()
    begin
        // #314 | Independent of WorkDate | Isolate every table used by this list.
        CheckList(Enum::"Message Type ori"::"DataExchange.Definition.List", 'Storage79 Map ori', Database::"Data Exch. Mapping");
    end;

    [Test]
    /// <summary>AC1/AC2/AC3: Definition.List checks Data Exchange Type outside the elevated query codeunit.</summary>
    procedure Scenario_AC01_DefinitionList_MissingTypeRead()
    begin
        // #314 | Independent of WorkDate | Isolate every table used by this list.
        CheckList(Enum::"Message Type ori"::"DataExchange.Definition.List", 'Storage79 Type ori', Database::"Data Exchange Type");
    end;

    [Test]
    /// <summary>AC1/AC2/AC3: Type.List checks Data Exchange Type outside the elevated query codeunit.</summary>
    procedure Scenario_AC01_TypeList_MissingTypeRead()
    begin
        // #314 | Independent of WorkDate | Isolate every table used by this list.
        CheckList(Enum::"Message Type ori"::"DataExchange.Type.List", 'Storage79 Type ori', Database::"Data Exchange Type");
    end;

    [Test]
    /// <summary>AC1/AC2/AC3: Type.List checks Data Exch. Def outside the elevated query codeunit.</summary>
    procedure Scenario_AC01_TypeList_MissingDefRead()
    begin
        // #314 | Independent of WorkDate | Isolate every table used by this list.
        CheckList(Enum::"Message Type ori"::"DataExchange.Type.List", 'Storage79 Def ori', Database::"Data Exch. Def");
    end;

    [Test]
    /// <summary>AC1/AC2/AC3: Entry.List checks Data Exch. outside the elevated query codeunit.</summary>
    procedure Scenario_AC01_EntryList_MissingEntryRead()
    begin
        // #314 | Independent of WorkDate | Isolate every table used by this list.
        CheckList(Enum::"Message Type ori"::"DataExchange.Entry.List", 'Storage79 Entry ori', Database::"Data Exch.");
    end;

    [Test]
    /// <summary>AC1/AC2/AC3: Entry.List checks Data Exch. Field outside the elevated query codeunit.</summary>
    procedure Scenario_AC01_EntryList_MissingFieldRead()
    begin
        // #314 | Independent of WorkDate | Isolate every table used by this list.
        CheckList(Enum::"Message Type ori"::"DataExchange.Entry.List", 'Storage79 Field ori', Database::"Data Exch. Field");
    end;

    [Test]
    /// <summary>AC1/AC2/AC3: Restore refuses link write while setup and target rights remain available.</summary>
    procedure Scenario_AC01_Restore_MissingLinkWrite()
    begin
        CheckRestoreWrite();
    end;

    [Test]
    /// <summary>AC6: read and write refusal and nextStep are English in 1033.</summary>
    procedure Scenario_AC06_ReadAndWrite_English()
    begin
        LanguageId := 1033;
        CheckStorage(Enum::"Message Type ori"::"Storage.File.Get");
        LanguageId := 1033;
        CheckRestoreWrite();
        LanguageId := 0;
    end;

    [Test]
    /// <summary>AC6: read and write refusal and nextStep are Icelandic in 1039.</summary>
    procedure Scenario_AC06_ReadAndWrite_Icelandic()
    begin
        LanguageId := 1039;
        CheckStorage(Enum::"Message Type ori"::"Storage.File.Get");
        LanguageId := 1039;
        CheckRestoreWrite();
        LanguageId := 0;
    end;

    [Test]
    /// <summary>AC4: Upload.Begin is open by design for an own session without the attachment role.</summary>
    procedure Scenario_AC04_UploadBegin_OpenByDesign()
    begin
        // #314 | Independent of WorkDate | No BIFROST Attach role or setup read.
        CheckOpenUpload(Enum::"Message Type ori"::"Storage.Upload.Begin");
    end;

    [Test]
    /// <summary>AC4: Upload.Append is open by design for an own session without the attachment role.</summary>
    procedure Scenario_AC04_UploadAppend_OpenByDesign()
    begin
        // #314 | Independent of WorkDate | No BIFROST Attach role or setup read.
        CheckOpenUpload(Enum::"Message Type ori"::"Storage.Upload.Append");
    end;

    [Test]
    /// <summary>AC4: Upload.Status is open by design for an own session without the attachment role.</summary>
    procedure Scenario_AC04_UploadStatus_OpenByDesign()
    begin
        // #314 | Independent of WorkDate | No BIFROST Attach role or setup read.
        CheckOpenUpload(Enum::"Message Type ori"::"Storage.Upload.Status");
    end;

    [Test]
    /// <summary>AC4: Upload.Abort is open by design for an own session without the attachment role.</summary>
    procedure Scenario_AC04_UploadAbort_OpenByDesign()
    begin
        // #314 | Independent of WorkDate | No BIFROST Attach role or setup read.
        CheckOpenUpload(Enum::"Message Type ori"::"Storage.Upload.Abort");
    end;

    [Test]
    /// <summary>AC4: Upload.CommitToStaging is open by design for an own session without the attachment role.</summary>
    procedure Scenario_AC04_UploadCommitToStaging_OpenByDesign()
    begin
        // #314 | Independent of WorkDate | No BIFROST Attach role or setup read.
        CheckOpenUpload(Enum::"Message Type ori"::"Storage.Upload.CommitToStaging");
    end;

    local procedure CheckStorage(MessageType: Enum "Message Type ori")
    var
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
    begin
        Initialize();
        if MessageType = MessageType::"Storage.Attachment.Restore" then
            OffloadAttachment();
        RequestJson := RequestFor(MessageType);
        Snapshot := CaptureState();
        LowerActor('Storage314 NoSet ori');
        AssertStorageRights(false, true);
        ResponseJson := Dispatch(MessageType, RequestJson);
        AssertRefusal(ResponseJson, 'PermissionDenied');
        AssertLocale(ResponseJson, false, Database::"Storage Setup ori");
        Observe();
        LibraryAssert.AreEqual(Snapshot, CaptureState(), 'Refusal must preserve every owned fixture and mock byte.');
        LowerActor('Storage314 NoSet ori');
        LowerPermissions.AddPermissionSet('BIFROST Attach ori');
        AssertStorageRights(true, true);
        ResponseJson := Dispatch(MessageType, RequestJson);
        Observe();
        AssertSuccess(ResponseJson);
        CleanupResponse(ResponseJson);
        Cleanup();
    end;

    local procedure CheckRestoreWrite()
    var
        Setup: Record "Storage Setup ori";
        Link: Record "Storage Attachment Link ori";
        Attachment: Record "Document Attachment";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
    begin
        Initialize();
        OffloadAttachment();
        RequestJson := AttachmentRequest(FixtureAttachmentId);
        Snapshot := CaptureState();
        LowerActor('Storage79 Link ori');
        LowerPermissions.AddPermissionSet('Storage79 Target ori');
        LowerPermissions.AddPermissionSet('Storage79 Source ori');
        LibraryAssert.IsTrue(Setup.ReadPermission(), 'Restore can read setup.');
        LibraryAssert.IsTrue(Link.ReadPermission(), 'Restore can read link.');
        LibraryAssert.IsFalse(Link.WritePermission(), 'Restore lacks only link write.');
        LibraryAssert.IsTrue(Attachment.WritePermission(), 'Restore can write native attachment.');
        ResponseJson := Dispatch(Enum::"Message Type ori"::"Storage.Attachment.Restore", RequestJson);
        AssertRefusal(ResponseJson, 'PermissionDenied');
        AssertLocale(ResponseJson, true, Database::"Storage Attachment Link ori");
        Observe();
        LibraryAssert.AreEqual(Snapshot, CaptureState(), 'Restore refusal preserves link, native content and provider file.');
        LowerActor('Storage79 Link ori');
        LowerPermissions.AddPermissionSet('Storage79 Target ori');
        LowerPermissions.AddPermissionSet('Storage79 Source ori');
        LowerPermissions.AddPermissionSet('BIFROST Attach ori');
        LibraryAssert.IsTrue(Link.WritePermission(), 'Grant exactly the formerly missing capability.');
        ResponseJson := Dispatch(Enum::"Message Type ori"::"Storage.Attachment.Restore", RequestJson);
        Observe();
        AssertSuccess(ResponseJson);
        Cleanup();
    end;

    local procedure CheckList(MessageType: Enum "Message Type ori"; RoleId: Code[20]; OmittedTableId: Integer)
    var
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
    begin
        Initialize();
        Snapshot := CaptureState();
        LowerActor(RoleId);
        AssertDiscoveryReads(OmittedTableId);
        ResponseJson := Dispatch(MessageType, RequestJson);
        AssertRefusal(ResponseJson, 'PermissionDenied');
        LibraryAssert.AreEqual(Format(OmittedTableId, 0, 9), ReadText(ResponseJson, 'received'), 'Refusal identifies the isolated missing table.');
        Observe();
        LibraryAssert.AreEqual(Snapshot, CaptureState(), 'Denied discovery returns no data and changes no owned fixture.');
        LowerActor(RoleId);
        LowerPermissions.AddPermissionSet('BIFROST DataExch ori');
        AssertDiscoveryReads(0);
        ResponseJson := Dispatch(MessageType, RequestJson);
        Observe();
        AssertSuccess(ResponseJson);
        Cleanup();
    end;

    local procedure CheckOpenUpload(MessageType: Enum "Message Type ori")
    var
        Setup: Record "Storage Setup ori";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
    begin
        Initialize();
        if MessageType <> MessageType::"Storage.Upload.Begin" then begin
            RequestJson := UploadRequest(CreateGuid());
            if MessageType = MessageType::"Storage.Upload.Append" then begin
                RequestJson.Add('sequence', 1);
                RequestJson.Add('contentBase64', Encode('X314 new bytes'));
            end;
            Snapshot := CaptureState();
            LowerActor('');
            LibraryAssert.IsFalse(Setup.ReadPermission(), 'Open flow caller has no attachment role or setup read.');
            ResponseJson := Dispatch(MessageType, RequestJson);
            AssertRefusal(ResponseJson, 'RecordNotFound');
            Observe();
            LibraryAssert.AreEqual(Snapshot, CaptureState(), 'Unknown upload id changes no own session or fixture.');
        end;
        Clear(RequestJson);
        if MessageType = MessageType::"Storage.Upload.Begin" then
            RequestJson.Add('fileName', StorageCode + '-open.txt')
        else
            RequestJson := UploadRequest(FixtureUploadId);
        if MessageType = MessageType::"Storage.Upload.Append" then begin
            RequestJson.Add('sequence', 2);
            RequestJson.Add('contentBase64', Encode('X314 new bytes'));
        end;
        LowerActor('');
        LibraryAssert.IsFalse(Setup.ReadPermission(), 'Own upload works without setup read.');
        ResponseJson := Dispatch(MessageType, RequestJson);
        Observe();
        AssertSuccess(ResponseJson);
        CleanupResponse(ResponseJson);
        Cleanup();
    end;

    local procedure AssertStorageRights(SetupRead: Boolean; LinkWrite: Boolean)
    var
        Setup: Record "Storage Setup ori";
        Link: Record "Storage Attachment Link ori";
        Attachment: Record "Document Attachment";
        Incoming: Record "Incoming Document";
        IncomingAttachment: Record "Incoming Document Attachment";
        Customer: Record Customer;
        Session: Record "Storage Upload Session ori";
        Chunk: Record "Storage Upload Chunk ori";
    begin
        LibraryAssert.AreEqual(SetupRead, Setup.ReadPermission(), 'Isolate Storage Setup read.');
        LibraryAssert.IsTrue(Link.ReadPermission(), 'Keep link read.');
        LibraryAssert.AreEqual(LinkWrite, Link.WritePermission(), 'Keep link write except its dedicated refusal.');
        LibraryAssert.IsTrue(Attachment.WritePermission(), 'Keep native attachment mutation.');
        LibraryAssert.IsTrue(Customer.ReadPermission(), 'Keep source record read.');
        LibraryAssert.IsTrue(Incoming.WritePermission(), 'Keep incoming document mutation.');
        LibraryAssert.IsTrue(IncomingAttachment.WritePermission(), 'Keep incoming attachment mutation.');
        LibraryAssert.IsTrue(Session.WritePermission(), 'Keep own session mutation.');
        LibraryAssert.IsTrue(Chunk.WritePermission(), 'Keep own chunk mutation.');
    end;

    local procedure Initialize()
    var
        Incoming: Record "Incoming Document";
        Setup: Record "Storage Setup ori";
        Customer: Record Customer;
    begin
        Observe();
        Cleanup();
        MockState.Reset();
        StorageCode := NewFixtureCode();
        CustomerNo := NewFixtureCode();
        DefinitionCode := NewFixtureCode();
        Setup.Init();
        Setup.Code := StorageCode;
        Setup.Description := 'X79 original setup';
        Setup."Storage Type" := Setup."Storage Type"::"Test Mock";
        Setup.Enabled := true;
        Setup.Insert(false);
        Customer.Init();
        Customer."No." := CustomerNo;
        Customer.Insert(false);
        MockState.PutFile('X314-source.txt', Encode('X314 secret bytes'));
        MockState.AddDirectory('X314-dir');
        Incoming.Init();
        Incoming.Description := StorageCode;
        Incoming.Insert(false);
        IncomingEntryNo := Incoming."Entry No.";
        SeedNativeAttachment(FixtureAttachmentId);
        StagingId := Stage();
        FixtureUploadId := BeginUpload(true);
        AppendUpload(FixtureUploadId, 1, 'X314 upload bytes');
        FixtureEntryNo := SeedDataExchange();
    end;

    local procedure Stage(): Guid
    var
        Blob: Codeunit "Temp Blob";
        Output: OutStream;
        Input: InStream;
    begin
        Blob.CreateOutStream(Output, TextEncoding::UTF8);
        Output.WriteText('X314 staged bytes');
        Blob.CreateInStream(Input);
        exit(Staging.Create(Input, 'X314-stage.txt', 'text/plain', 'Story 314'));
    end;

    local procedure OffloadAttachment()
    var
        RequestJson: JsonObject;
    begin
        RequestJson := AttachmentRequest(FixtureAttachmentId);
        RequestJson.Add('storageCode', StorageCode);
        RequestJson.Add('folderPath', 'X314-linked');
        AssertSuccess(Dispatch(Enum::"Message Type ori"::"Storage.Attachment.Offload", RequestJson));
    end;

    local procedure RequestFor(MessageType: Enum "Message Type ori") RequestJson: JsonObject
    begin
        case MessageType of
            MessageType::"Storage.Account.List":
                exit;
            MessageType::"Storage.Upload.Commit":
                exit(UploadRequest(FixtureUploadId));
            MessageType::"Storage.Upload.Begin":
                begin
                    RequestJson.Add('storageCode', StorageCode);
                    RequestJson.Add('fileName', StorageCode + '-new.txt');
                    exit;
                end;
            MessageType::"Storage.Attachment.Restore":
                exit(AttachmentRequest(FixtureAttachmentId));
            MessageType::"Storage.File.Copy", MessageType::"Storage.File.Move":
                exit(CopyRequest('X314-source.txt', 'X314-target.txt'));
        end;
        RequestJson := StorageRequest('X314-source.txt');
        case MessageType of
            MessageType::"Storage.Directory.Create":
                RequestJson := StorageRequest('X314-new-dir');
            MessageType::"Storage.Directory.Delete", MessageType::"Storage.Directory.Exists", MessageType::"Storage.Directory.List", MessageType::"Storage.File.List":
                RequestJson := StorageRequest('X314-dir');
            MessageType::"Storage.File.Create":
                begin
                    RequestJson := StorageRequest('X314-new.txt');
                    RequestJson.Add('contentBase64', Encode('X314 new bytes'));
                end;
            MessageType::"Storage.File.CreateFromStaging":
                begin
                    RequestJson := StorageRequest('X314-staged.txt');
                    RequestJson.Add('stagingId', Format(StagingId, 0, 4));
                end;
            MessageType::"Storage.Attachment.CreateFromStaging":
                begin
                    Clear(RequestJson);
                    RequestJson.Add('storageCode', StorageCode);
                    RequestJson.Add('stagingId', Format(StagingId, 0, 4));
                    RequestJson.Add('tableId', Database::Customer);
                    RequestJson.Add('no', CustomerNo);
                    RequestJson.Add('folderPath', 'X314-dir');
                end;
            MessageType::"Storage.Attachment.CreateLinked":
                begin
                    RequestJson.Add('fileName', 'X314-linked.txt');
                    RequestJson.Add('incomingDocumentEntryNo', IncomingEntryNo);
                end;
        end;
    end;

    local procedure AssertRefusal(ResponseJson: JsonObject; ExpectedCode: Text)
    var
        ResponseText: Text;
    begin
        AssertStructuredError(ResponseJson, ExpectedCode);
        LibraryAssert.IsFalse(ResponseJson.Contains('data'), 'A refusal must contain no data payload.');
        ResponseJson.WriteTo(ResponseText);
        LibraryAssert.IsFalse(ResponseText.Contains(StorageCode), 'No storage code leakage.');
        LibraryAssert.IsFalse(ResponseText.Contains(DefinitionCode), 'No definition code leakage.');
        LibraryAssert.IsFalse(ResponseText.Contains('X314-source'), 'No path leakage.');
        LibraryAssert.IsFalse(ResponseText.Contains('X314 secret bytes'), 'No content leakage.');
        LibraryAssert.IsFalse(ResponseText.Contains(Encode('X314 secret bytes')), 'No encoded content leakage.');
        LibraryAssert.IsFalse(ResponseText.Contains('"entryNo":' + Format(FixtureEntryNo, 0, 9)), 'No seeded entry payload.');
    end;

    local procedure AssertLocale(ResponseJson: JsonObject; WriteDenied: Boolean; TableId: Integer)
    var
        ExpectedError: Text;
        ExpectedNextStep: Text;
    begin
        if LanguageId = 0 then
            exit;
        if LanguageId = 1039 then begin
            if WriteDenied then
                ExpectedError := 'Þú hefur ekki heimild til að breyta töflu %1.'
            else
                ExpectedError := 'Þú hefur ekki heimild til að lesa töflu %1.';
            ExpectedNextStep := 'Biddu kerfisstjóra um aðgang að töflu %1 og sendu beiðnina svo aftur.';
        end else begin
            if WriteDenied then
                ExpectedError := 'You do not have permission to change table %1.'
            else
                ExpectedError := 'You do not have permission to read table %1.';
            ExpectedNextStep := 'Ask an administrator to grant access to table %1, then send the request again.';
        end;
        LibraryAssert.AreEqual(StrSubstNo(ExpectedError, TableId), ReadText(ResponseJson, 'error'), 'Read/write refusal language.');
        LibraryAssert.AreEqual(StrSubstNo(ExpectedNextStep, TableId), ReadText(ResponseJson, 'nextStep'), 'Actionable next step language.');
    end;

    local procedure CaptureState() State: Text
    var
        Incoming: Record "Incoming Document";
        IncomingAttachment: Record "Incoming Document Attachment";
        Setup: Record "Storage Setup ori";
        Attachment: Record "Document Attachment";
        Link: Record "Storage Attachment Link ori";
        Session: Record "Storage Upload Session ori";
        Chunk: Record "Storage Upload Chunk ori";
        DataExch: Record "Data Exch.";
        Field: Record "Data Exch. Field";
        RecRef: RecordRef;
        Json: JsonObject;
        Files: JsonObject;
        Directories: JsonArray;
        Path: Text;
    begin
        foreach Path in MockState.FilePaths() do
            Files.Add(Path, MockState.GetFileContent(Path));
        foreach Path in MockState.DirectoryPaths() do
            Directories.Add(Path);
        Json.Add('files', Files);
        Json.Add('directories', Directories);
        Setup.SetRange(Code, StorageCode);
        RecRef.GetTable(Setup);
        Json.Add('setup', RecordState(RecRef));
        Attachment.SetRange("Table ID", Database::Customer);
        Attachment.SetRange("No.", CustomerNo);
        RecRef.GetTable(Attachment);
        Json.Add('attachments', RecordState(RecRef));
        Attachment.GetBySystemId(FixtureAttachmentId);
        AssertOpenAttachmentBytes(Attachment, 'X79 inline bytes');
        Link.SetRange("Storage Code", StorageCode);
        RecRef.GetTable(Link);
        Json.Add('links', RecordState(RecRef));
        Session.SetRange("Upload Id", FixtureUploadId);
        RecRef.GetTable(Session);
        Json.Add('session', RecordState(RecRef));
        // Include all sessions owned by this fixture's unique file names, to catch a refused Begin insert.
        Session.Reset();
        Session.SetFilter("File Name", StorageCode + '*');
        RecRef.GetTable(Session);
        Json.Add('newSessions', RecordState(RecRef));
        Chunk.SetRange("Upload Id", FixtureUploadId);
        RecRef.GetTable(Chunk);
        Json.Add('chunks', RecordState(RecRef));
        Chunk.FindFirst();
        AssertChunkBytes(Chunk, 'X314 upload bytes');
        Json.Add('staged', Staging.Exists(StagingId));
        Incoming.SetRange("Entry No.", IncomingEntryNo);
        RecRef.GetTable(Incoming);
        Json.Add('incoming', RecordState(RecRef));
        IncomingAttachment.SetRange("Incoming Document Entry No.", IncomingEntryNo);
        RecRef.GetTable(IncomingAttachment);
        Json.Add('incomingAttachments', RecordState(RecRef));
        AssertDataExchangeUnchanged(FixtureEntryNo);
        DataExch.SetRange("Data Exch. Def Code", DefinitionCode);
        RecRef.GetTable(DataExch);
        Json.Add('entries', RecordState(RecRef));
        Field.SetRange("Data Exch. No.", FixtureEntryNo);
        RecRef.GetTable(Field);
        Json.Add('fields', RecordState(RecRef));
        Json.WriteTo(State);
    end;

    local procedure RecordState(var RecRef: RecordRef) State: Text
    var
        Field: FieldRef;
        Rows: JsonArray;
        Row: JsonObject;
        Index: Integer;
    begin
        if RecRef.FindSet() then
            repeat
                Clear(Row);
                for Index := 1 to RecRef.FieldCount() do begin
                    Field := RecRef.FieldIndex(Index);
                    if Field.Class = FieldClass::Normal then
                        if not (Field.Type in [FieldType::Blob, FieldType::Media, FieldType::MediaSet]) then
                            Row.Add(Format(Field.Number, 0, 9), Format(Field.Value, 0, 9));
                end;
                Rows.Add(Row);
            until RecRef.Next() = 0;
        Rows.WriteTo(State);
        RecRef.Close();
    end;

    local procedure CleanupResponse(ResponseJson: JsonObject)
    var
        Blob: Codeunit "Temp Blob";
        Data: JsonObject;
        Token: JsonToken;
        Id: Guid;
        RequestJson: JsonObject;
    begin
        if not ResponseJson.Get('data', Token) then
            exit;
        Data := Token.AsObject();
        if Data.Get('stagingId', Token) then
            if Evaluate(Id, Token.AsValue().AsText()) then
                Staging.Take(Id, Blob);
        if Data.Get('uploadId', Token) then
            if Evaluate(Id, Token.AsValue().AsText()) then begin
                RequestJson := UploadRequest(Id);
                Dispatch(Enum::"Message Type ori"::"Storage.Upload.Abort", RequestJson);
            end;
    end;

    local procedure Cleanup()
    var
        Incoming: Record "Incoming Document";
        IncomingAttachment: Record "Incoming Document Attachment";
        Setup: Record "Storage Setup ori";
        Customer: Record Customer;
        Attachment: Record "Document Attachment";
        Link: Record "Storage Attachment Link ori";
        Session: Record "Storage Upload Session ori";
        Chunk: Record "Storage Upload Chunk ori";
        DataExch: Record "Data Exch.";
        Definition: Record "Data Exch. Def";
        TypeRecord: Record "Data Exchange Type";
        Blob: Codeunit "Temp Blob";
    begin
        Observe();
        if StorageCode = '' then
            exit;
        if not IsNullGuid(StagingId) then
            if Staging.Exists(StagingId) then
                Staging.Take(StagingId, Blob);
        Chunk.SetRange("Upload Id", FixtureUploadId);
        Chunk.DeleteAll(true);
        Session.SetRange("Upload Id", FixtureUploadId);
        Session.DeleteAll(true);
        Session.Reset();
        Session.SetFilter("File Name", StorageCode + '*');
        Session.DeleteAll(true);
        Link.SetRange("Storage Code", StorageCode);
        Link.DeleteAll(false);
        IncomingAttachment.SetRange("Incoming Document Entry No.", IncomingEntryNo);
        IncomingAttachment.DeleteAll(false);
        if Incoming.Get(IncomingEntryNo) then
            Incoming.Delete(false);
        Attachment.SetRange("Table ID", Database::Customer);
        Attachment.SetRange("No.", CustomerNo);
        Attachment.DeleteAll(false);
        if Customer.Get(CustomerNo) then
            Customer.Delete(false);
        if Setup.Get(StorageCode) then
            Setup.Delete(false);
        DataExch.SetRange("Data Exch. Def Code", DefinitionCode);
        DataExch.DeleteAll(true);
        if TypeRecord.Get(DefinitionCode) then
            TypeRecord.Delete(false);
        if Definition.Get(DefinitionCode) then
            Definition.Delete(true);
        MockState.Reset();
        Commit();
        Clear(StorageCode);
    end;

    local procedure NewFixtureCode(): Code[20]
    begin
        exit(CopyStr('X79-' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, 20));
    end;


    local procedure LowerActor(RoleId: Code[20])
    var
        Customer: Record Customer;
        RequestJson: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        // SetExact avoids Microsoft's Set()/Push defaults: All Objects, Test Tables, D365 Basic.
        LowerPermissions.StopLoggingNAVPermissions();
        // Preserve the arranged database state before an expected platform error can roll it back.
        // This also commits seeded native content and upload chunks before a second lowering.
        Commit();
        LowerPermissions.StartLoggingNAVPermissions();
        LowerPermissions.SetExactPermissionSet('Storage79 Test ori');
        LowerPermissions.AddPermissionSet('BIFROST API ori');
        if RoleId <> '' then
            LowerPermissions.AddPermissionSet(RoleId);
        LibraryAssert.IsTrue(LowerPermissions.HasChangedPermissions(), 'Permission enforcement must be active, never silently no-op.');
        LibraryAssert.IsFalse(Customer.WritePermission(), 'Canary detects inherited broad tabledata rights before dispatch.');
        // Actual Foundation role owns table/codeunit wildcard X. Test fixtures add none.
        AssertSuccess(Dispatch(MessageType::"Help.WhoAmI.Get", RequestJson));
    end;


    local procedure Observe()
    begin
        LowerPermissions.StopLoggingNAVPermissions();
    end;


    local procedure AssertSuccess(ResponseJson: JsonObject)
    var
        CodeToken: JsonToken;
        ResponseCode: Text;
    begin
        // A failed role canary must expose its stable refusal code without logging identity or request data.
        if ResponseJson.Get('code', CodeToken) then
            if CodeToken.IsValue() then
                if not CodeToken.AsValue().IsNull() then
                    ResponseCode := CopyStr(CodeToken.AsValue().AsText(), 1, 100);
        LibraryAssert.AreEqual('Success', ReadText(ResponseJson, 'status'), 'Actual dispatched operation must succeed with its role and prerequisites. Response code: ' + ResponseCode);
    end;


    local procedure AssertStructuredError(ResponseJson: JsonObject; ExpectedCode: Text)
    begin
        LibraryAssert.AreEqual('Error', ReadText(ResponseJson, 'status'), 'The shipped operation must refuse this request.');
        LibraryAssert.AreEqual(ExpectedCode, ReadText(ResponseJson, 'code'), 'A license, missing input or earlier unrelated denial is not this test result.');
        LibraryAssert.AreNotEqual('', ReadText(ResponseJson, 'error'), 'Refusal must explain the reason.');
        LibraryAssert.AreNotEqual('', ReadText(ResponseJson, 'nextStep'), 'Refusal must provide an actionable next step.');
    end;


    local procedure ReadText(JsonObjectValue: JsonObject; PropertyName: Text): Text
    var
        PropertyToken: JsonToken;
    begin
        LibraryAssert.IsTrue(JsonObjectValue.Get(PropertyName, PropertyToken), 'Required response property is missing: ' + PropertyName);
        exit(PropertyToken.AsValue().AsText());
    end;


    local procedure ReadData(ResponseJson: JsonObject): JsonObject
    var
        DataToken: JsonToken;
    begin
        LibraryAssert.IsTrue(ResponseJson.Get('data', DataToken), 'Successful dispatch must contain data.');
        exit(DataToken.AsObject());
    end;


    local procedure Encode(ContentText: Text): Text
    var
        Base64Convert: Codeunit "Base64 Convert";
    begin
        exit(Base64Convert.ToBase64(ContentText));
    end;


    local procedure StorageRequest(StoragePath: Text) RequestJson: JsonObject
    begin
        RequestJson.Add('storageCode', StorageCode);
        RequestJson.Add('path', StoragePath);
    end;


    local procedure CopyRequest(SourcePath: Text; TargetPath: Text) RequestJson: JsonObject
    begin
        RequestJson.Add('storageCode', StorageCode);
        RequestJson.Add('sourcePath', SourcePath);
        RequestJson.Add('targetPath', TargetPath);
    end;


    local procedure BeginUpload(UseStorage: Boolean) UploadId: Guid
    var
        UploadIdText: Text;
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        if UseStorage then
            RequestJson.Add('storageCode', StorageCode);
        RequestJson.Add('fileName', StorageCode + '-upload.txt');
        ResponseJson := Dispatch(MessageType::"Storage.Upload.Begin", RequestJson);
        AssertSuccess(ResponseJson);
        UploadIdText := ReadText(ReadData(ResponseJson), 'uploadId');
        LibraryAssert.IsTrue(Evaluate(UploadId, UploadIdText), 'Begin returns an actual upload id.');
        LibraryAssert.IsFalse(IsNullGuid(UploadId), 'Upload id must be nonempty.');
    end;


    local procedure AppendUpload(UploadId: Guid;
        SequenceNo: Integer;
        ContentText: Text)
    var
        RequestJson: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        RequestJson := UploadRequest(UploadId);
        RequestJson.Add('sequence', SequenceNo);
        RequestJson.Add('contentBase64', Encode(ContentText));
        AssertSuccess(Dispatch(MessageType::"Storage.Upload.Append", RequestJson));
    end;


    local procedure UploadRequest(UploadId: Guid) RequestJson: JsonObject
    begin
        RequestJson.Add('uploadId', Format(UploadId, 0, 4));
    end;


    local procedure CreateAttachmentRequest() RequestJson: JsonObject
    begin
        RequestJson.Add('tableId', Database::Customer);
        RequestJson.Add('no', CustomerNo);
        RequestJson.Add('fileName', 'X79-inline.txt');
        RequestJson.Add('contentBase64', Encode('X79 inline bytes'));
    end;


    local procedure AttachmentRequest(AttachmentId: Guid) RequestJson: JsonObject
    begin
        RequestJson.Add('target', 'DocumentAttachment');
        RequestJson.Add('systemId', Format(AttachmentId, 0, 4));
    end;


    local procedure SeedNativeAttachment(var AttachmentId: Guid)
    var
        DocumentAttachment: Record "Document Attachment";
        MessageType: Enum "Message Type ori";
    begin
        AssertSuccess(Dispatch(MessageType::"Storage.Attachment.CreateForRecord", CreateAttachmentRequest()));
        DocumentAttachment.ReadIsolation := IsolationLevel::ReadCommitted;
        DocumentAttachment.SetRange("Table ID", Database::Customer);
        DocumentAttachment.SetRange("No.", CustomerNo);
        DocumentAttachment.SetRange("File Name", 'X79-inline');
        DocumentAttachment.FindFirst();
        AttachmentId := DocumentAttachment.SystemId;
    end;


    local procedure AssertOpenAttachmentBytes(var DocumentAttachment: Record "Document Attachment"; ExpectedContent: Text)
    var
        TempBlob: Codeunit "Temp Blob";
        Base64Convert: Codeunit "Base64 Convert";
        ContentInStream: InStream;
        ContentOutStream: OutStream;
    begin
        // Real base-app content export raises the shipped storage subscriber; no subscriber call.
        TempBlob.CreateOutStream(ContentOutStream);
        DocumentAttachment.ExportToStream(ContentOutStream);
        TempBlob.CreateInStream(ContentInStream);
        LibraryAssert.AreEqual(Encode(ExpectedContent), Base64Convert.ToBase64(ContentInStream), 'Native open must return exact persisted content.');
    end;


    local procedure AssertChunkBytes(var UploadChunk: Record "Storage Upload Chunk ori"; ExpectedContent: Text)
    var
        Base64Convert: Codeunit "Base64 Convert";
        ContentInStream: InStream;
    begin
        UploadChunk.CalcFields(Content);
        UploadChunk.Content.CreateInStream(ContentInStream);
        LibraryAssert.AreEqual(Encode(ExpectedContent), Base64Convert.ToBase64(ContentInStream), 'Denied write preserves persisted chunk bytes.');
    end;


    local procedure AssertDiscoveryReads(OmittedTableId: Integer)
    var
        DiscoveryRecordRef: RecordRef;
        TableIds: List of [Integer];
        TableId: Integer;
    begin
        TableIds.Add(Database::"Data Exch.");
        TableIds.Add(Database::"Data Exch. Column Def");
        TableIds.Add(Database::"Data Exch. Def");
        TableIds.Add(Database::"Data Exch. Field");
        TableIds.Add(Database::"Data Exch. Field Mapping");
        TableIds.Add(Database::"Data Exch. Line Def");
        TableIds.Add(Database::"Data Exch. Mapping");
        TableIds.Add(Database::"Data Exchange Type");
        foreach TableId in TableIds do begin
            DiscoveryRecordRef.Open(TableId);
            LibraryAssert.AreEqual(TableId <> OmittedTableId, DiscoveryRecordRef.ReadPermission(), 'Isolate exactly one effective read omission: ' + Format(TableId, 0, 9));
            LibraryAssert.IsFalse(DiscoveryRecordRef.WritePermission(), 'Discovery actors must have no mutation grant.');
            DiscoveryRecordRef.Close();
        end;
    end;


    local procedure SeedDataExchange(): Integer
    var
        DataExchDef: Record "Data Exch. Def";
        LineDef: Record "Data Exch. Line Def";
        ColumnDef: Record "Data Exch. Column Def";
        Mapping: Record "Data Exch. Mapping";
        FieldMapping: Record "Data Exch. Field Mapping";
        DataExchType: Record "Data Exchange Type";
        DataExch: Record "Data Exch.";
        DataExchField: Record "Data Exch. Field";
        DataExchFixture: Codeunit "DataExch Fixture ori";
        ContentOutStream: OutStream;
    begin
        DataExch.SetRange("Data Exch. Def Code", DefinitionCode);
        DataExch.DeleteAll(true);
        DataExch.Reset();
        if DataExchType.Get(DefinitionCode) then
            DataExchType.Delete(false);
        if DataExchDef.Get(DefinitionCode) then
            DataExchDef.Delete(true);
        DataExchDef.Init();
        DataExchDef.Code := DefinitionCode;
        DataExchDef.Name := 'X79 seeded definition';
        DataExchDef.Type := DataExchDef.Type::"Generic Import";
        DataExchDef."File Type" := DataExchDef."File Type"::"Variable Text";
        DataExchDef.Insert(false);
        LineDef.Init();
        LineDef."Data Exch. Def Code" := DefinitionCode;
        LineDef.Code := 'X79-LINE';
        LineDef."Column Count" := 1;
        LineDef.Insert(false);
        ColumnDef.Init();
        ColumnDef."Data Exch. Def Code" := DefinitionCode;
        ColumnDef."Data Exch. Line Def Code" := LineDef.Code;
        ColumnDef."Column No." := 1;
        ColumnDef.Name := 'X79 column';
        ColumnDef.Insert(false);
        Mapping.Init();
        Mapping."Data Exch. Def Code" := DefinitionCode;
        Mapping."Data Exch. Line Def Code" := LineDef.Code;
        Mapping."Table ID" := Database::Customer;
        Mapping.Insert(false);
        FieldMapping.Init();
        FieldMapping."Data Exch. Def Code" := DefinitionCode;
        FieldMapping."Data Exch. Line Def Code" := LineDef.Code;
        FieldMapping."Table ID" := Database::Customer;
        FieldMapping."Column No." := 1;
        FieldMapping."Field ID" := 1;
        FieldMapping.Insert(false);
        DataExchType.Init();
        DataExchType.Code := DefinitionCode;
        DataExchType.Description := 'X79 seeded type';
        DataExchType."Data Exch. Def. Code" := DefinitionCode;
        DataExchType.Insert(false);
        DataExch.Init();
        DataExch."Data Exch. Def Code" := DefinitionCode;
        DataExch."Data Exch. Line Def Code" := LineDef.Code;
        DataExch."File Name" := 'X79-entry.txt';
        DataExch."File Content".CreateOutStream(ContentOutStream, TextEncoding::UTF8);
        ContentOutStream.WriteText('X79 data exchange bytes');
        DataExch.Insert(false);
        DataExchFixture.MarkEntry(DataExch."Entry No.");
        DataExchField.Init();
        DataExchField."Data Exch. No." := DataExch."Entry No.";
        DataExchField."Line No." := 1;
        DataExchField."Column No." := 1;
        DataExchField.Value := CustomerNo;
        DataExchField.Insert(false);
        exit(DataExch."Entry No.");
    end;


    local procedure AssertDataExchangeUnchanged(EntryNo: Integer)
    var
        DataExchDef: Record "Data Exch. Def";
        LineDef: Record "Data Exch. Line Def";
        ColumnDef: Record "Data Exch. Column Def";
        Mapping: Record "Data Exch. Mapping";
        FieldMapping: Record "Data Exch. Field Mapping";
        DataExchType: Record "Data Exchange Type";
        DataExch: Record "Data Exch.";
        DataExchField: Record "Data Exch. Field";
        Base64Convert: Codeunit "Base64 Convert";
        ContentInStream: InStream;
    begin
        // Fresh observer records read every seeded graph component and the original blob.
        DataExchDef.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchDef.Get(DefinitionCode);
        LibraryAssert.AreEqual('X79 seeded definition', DataExchDef.Name, 'Definition persists unchanged.');
        LineDef.ReadIsolation := IsolationLevel::ReadCommitted;
        LineDef.Get(DefinitionCode, 'X79-LINE');
        LibraryAssert.AreEqual(1, LineDef."Column Count", 'Line definition persists unchanged.');
        ColumnDef.ReadIsolation := IsolationLevel::ReadCommitted;
        ColumnDef.Get(DefinitionCode, 'X79-LINE', 1);
        LibraryAssert.AreEqual('X79 column', ColumnDef.Name, 'Column persists unchanged.');
        Mapping.ReadIsolation := IsolationLevel::ReadCommitted;
        Mapping.Get(DefinitionCode, 'X79-LINE', Database::Customer);
        FieldMapping.ReadIsolation := IsolationLevel::ReadCommitted;
        FieldMapping.Get(DefinitionCode, 'X79-LINE', Database::Customer, 1, 1);
        DataExchType.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchType.Get(DefinitionCode);
        LibraryAssert.AreEqual(DefinitionCode, DataExchType."Data Exch. Def. Code", 'Type reference persists unchanged.');
        LibraryAssert.AreEqual('X79 seeded type', DataExchType.Description, 'Denied Type.Set cannot change the type description.');
        DataExch.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExch.SetRange("Data Exch. Def Code", DefinitionCode);
        LibraryAssert.AreEqual(1, DataExch.Count(), 'Denied entry writes must create no additional rows.');
        DataExch.Reset();
        DataExch.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExch.Get(EntryNo);
        DataExch.CalcFields("File Content");
        DataExch."File Content".CreateInStream(ContentInStream, TextEncoding::UTF8);
        LibraryAssert.AreEqual(Encode('X79 data exchange bytes'), Base64Convert.ToBase64(ContentInStream), 'Entry blob remains byte-for-byte intact.');
        DataExchField.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchField.Get(EntryNo, 1, 1, '');
        LibraryAssert.AreEqual(CustomerNo, DataExchField.Value, 'Entry field persists unchanged.');
    end;


    local procedure Dispatch(MessageType: Enum "Message Type ori"; RequestJson: JsonObject) ResponseJson: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        Confirmation: Codeunit "Storage Test Confirmation ori";
    begin
        ResponseJson := Confirmation.Dispatch(Dispatcher, MessageType, RequestJson, LanguageId, false);
    end;
}
