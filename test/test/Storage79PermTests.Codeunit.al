namespace Origo.Bifrost.Attachments.Test;

using Microsoft.Bank.Payment;
using Microsoft.Finance.GeneralLedger.Journal;
using Microsoft.Foundation.Attachment;
using Microsoft.EServices.EDocument;
using Microsoft.Purchases.Vendor;
using Microsoft.Sales.Customer;
using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.IO;
using System.Text;
using System.Utilities;

/// <summary>
/// Story79 supplemental AL permission regressions through shipped dispatcher and page surfaces.
/// Exact assignments contain no test-added wildcard. Mock storage and the current authenticated
/// identity are explicit limitations: these tests do not certify SaaS identities or provider access.
/// </summary>
codeunit 96218 "Storage 79 Perm Tests ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    var
        LibraryAssert: Codeunit System.TestLibraries.Utilities."Library Assert";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        StorageCode: Code[20];
        CustomerNo: Code[20];
        DefinitionCode: Code[20];

    [Test]
    /// <summary>Actual advertised storage role can open and change setup through its card.</summary>
    procedure Scenario_AC01_GrantedSetupCard_PersistsChange()
    var
        StorageSetup: Record "Storage Setup ori";
        StorageCard: TestPage "Storage Card ori";
    begin
        // Story79 AC01 | Time: independent of WorkDate | Risk: actual app-role union.
        Initialize();
        LowerStorageActor();
        LibraryAssert.IsTrue(StorageSetup.WritePermission(), 'Granted setup actor must be able to mutate setup.');
        StorageSetup.Get(StorageCode);
        StorageCard.OpenEdit();
        StorageCard.GoToRecord(StorageSetup);
        StorageCard.Description.SetValue('X79 changed through card');
        StorageCard.Close();
        Observe();
        Clear(StorageSetup);
        StorageSetup.ReadIsolation := IsolationLevel::ReadCommitted;
        StorageSetup.Get(StorageCode);
        LibraryAssert.AreEqual('X79 changed through card', StorageSetup.Description, 'Read back the persisted page effect.');
    end;

    [Test]
    /// <summary>Read-only setup card refuses a field change and leaves persisted values intact.</summary>
    procedure Scenario_AC02_ReadOnlySetupCard_RefusesChange()
    var
        StorageSetup: Record "Storage Setup ori";
        StorageCard: TestPage "Storage Card ori";
    begin
        // Story79 AC02 | Time: independent of WorkDate | Risk: page editability and permission union.
        Initialize();
        LowerActor('Storage79 Setup ori');
        LibraryAssert.IsTrue(StorageSetup.ReadPermission(), 'Read-only setup must remain reachable.');
        LibraryAssert.IsFalse(StorageSetup.WritePermission(), 'Actor must lack setup mutation before opening the card.');
        StorageSetup.Get(StorageCode);
        StorageCard.OpenEdit();
        StorageCard.GoToRecord(StorageSetup);
        StorageCard.Description.SetValue('X79 forbidden card change');
        // Field assignment stays in the page buffer. Closing writes the record, and the read-only role must refuse that write.
        asserterror StorageCard.Close();
        LibraryAssert.AreNotEqual('', GetLastErrorText(), 'Refused page edit must explain the failure.');
        Observe();
        AssertSetupUnchanged();
    end;

    [Test]
    /// <summary>Setup insertion is denied under the read-only role, with fresh persisted readback.</summary>
    procedure Scenario_AC02_MissingSetupInsert_LeavesNoRow()
    var
        StorageSetup: Record "Storage Setup ori";
        SavedLanguageId: Integer;
        EnglishErrorCode: Text;
    begin
        // Story79 AC02 | Time: independent of WorkDate | Risk: actual I permission.
        Initialize();
        LowerActor('Storage79 Setup ori');
        AssertReadOnlySetup();
        StorageSetup.Init();
        StorageSetup.Code := 'X79-DENIED';
        SavedLanguageId := GlobalLanguage();
        GlobalLanguage(1033);
        asserterror StorageSetup.Insert(true);
        AssertPlatformPermissionError();
        EnglishErrorCode := GetLastErrorCode();
        GlobalLanguage(1039);
        asserterror StorageSetup.Insert(true);
        LibraryAssert.AreEqual(EnglishErrorCode, GetLastErrorCode(), 'The Icelandic session must be refused for the same reason.');
        GlobalLanguage(SavedLanguageId);
        Observe();
        Clear(StorageSetup);
        StorageSetup.ReadIsolation := IsolationLevel::ReadCommitted;
        LibraryAssert.IsFalse(StorageSetup.Get('X79-DENIED'), 'Denied insertion must leave no row.');
        AssertSetupUnchanged();
    end;

    [Test]
    /// <summary>Setup modification is denied without changing connection fields.</summary>
    procedure Scenario_AC02_MissingSetupModify_PreservesRow()
    var
        StorageSetup: Record "Storage Setup ori";
        SavedLanguageId: Integer;
        EnglishErrorCode: Text;
    begin
        // Story79 AC02 | Time: independent of WorkDate | Risk: actual M permission.
        Initialize();
        LowerActor('Storage79 Setup ori');
        AssertReadOnlySetup();
        StorageSetup.Get(StorageCode);
        StorageSetup.Description := 'X79 forbidden modification';
        StorageSetup.Enabled := false;
        SavedLanguageId := GlobalLanguage();
        GlobalLanguage(1033);
        asserterror StorageSetup.Modify(true);
        AssertPlatformPermissionError();
        EnglishErrorCode := GetLastErrorCode();
        GlobalLanguage(1039);
        asserterror StorageSetup.Modify(true);
        LibraryAssert.AreEqual(EnglishErrorCode, GetLastErrorCode(), 'The Icelandic session must be refused for the same reason.');
        GlobalLanguage(SavedLanguageId);
        Observe();
        AssertSetupUnchanged();
    end;

    [Test]
    /// <summary>Setup deletion is denied and the original row remains usable.</summary>
    procedure Scenario_AC02_MissingSetupDelete_PreservesRow()
    var
        StorageSetup: Record "Storage Setup ori";
        SavedLanguageId: Integer;
        EnglishErrorCode: Text;
    begin
        // Story79 AC02 | Time: independent of WorkDate | Risk: actual D permission.
        Initialize();
        LowerActor('Storage79 Setup ori');
        AssertReadOnlySetup();
        StorageSetup.Get(StorageCode);
        SavedLanguageId := GlobalLanguage();
        GlobalLanguage(1033);
        asserterror StorageSetup.Delete(true);
        AssertPlatformPermissionError();
        EnglishErrorCode := GetLastErrorCode();
        GlobalLanguage(1039);
        asserterror StorageSetup.Delete(true);
        LibraryAssert.AreEqual(EnglishErrorCode, GetLastErrorCode(), 'The Icelandic session must be refused for the same reason.');
        GlobalLanguage(SavedLanguageId);
        Observe();
        AssertSetupUnchanged();
    end;

    [Test]
    /// <summary>Actual app roles dispatch shared contract discovery without experimental execute patches.</summary>
    procedure Scenario_AC01_ActualRoles_DispatchSharedHelp()
    var
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        // Story79 AC01 | Time: independent of WorkDate | Risk: Foundation API owns codeunit wildcard.
        Initialize();
        LowerStorageActor();
        ResponseJson := Dispatch(MessageType::"Help.Storage.Get", RequestJson);
        AssertSuccess(ResponseJson);
        RequestJson.Add('messageTypes', MessageNames('Storage.File.Create'));
        ResponseJson := Dispatch(MessageType::"Help.Implementation.Get", RequestJson);
        AssertSuccess(ResponseJson);
        AssertSetupUnchangedAsActor();
    end;

    [Test]
    /// <summary>Account discovery returns the configured storage row under the advertised roles.</summary>
    procedure Scenario_AC01_GrantedAccountList_ReturnsConfiguredRow()
    var
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        DataJson: JsonObject;
        AccountJson: JsonObject;
        AccountsToken: JsonToken;
        AccountToken: JsonToken;
        Accounts: JsonArray;
        FoundStorageCode: Boolean;
        MessageType: Enum "Message Type ori";
    begin
        // Story79 AC01 | Time: independent of WorkDate | Risk: discovery is not provider account selection.
        Initialize();
        LowerStorageActor();
        ResponseJson := Dispatch(MessageType::"Storage.Account.List", RequestJson);
        AssertSuccess(ResponseJson);
        DataJson := ReadData(ResponseJson);
        LibraryAssert.IsTrue(DataJson.Get('accounts', AccountsToken), 'Account discovery returns accounts.');
        Accounts := AccountsToken.AsArray();
        foreach AccountToken in Accounts do begin
            AccountJson := AccountToken.AsObject();
            if ReadText(AccountJson, 'code') = StorageCode then begin
                FoundStorageCode := true;
                LibraryAssert.AreEqual('X79 original setup', ReadText(AccountJson, 'description'), 'Configured account description.');
                LibraryAssert.AreEqual('X79-root', ReadText(AccountJson, 'basePath'), 'Configured account base path.');
            end;
        end;
        LibraryAssert.IsTrue(FoundStorageCode, 'The actor actually reached its seeded storage connection.');
        Observe();
        AssertSetupUnchanged();
    end;

    [Test]
    /// <summary>File create/get/copy/move/delete and directory operations use the actual app-role union.</summary>
    procedure Scenario_AC01_GrantedFilesAndDirectories_Roundtrip()
    var
        MockState: Codeunit "Storage Mock State";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        // Story79 AC01 | Time: independent of WorkDate | Risk: mock backend only; provider proof held.
        Initialize();
        LowerStorageActor();
        RequestJson := StorageRequest('X79-dir');
        AssertSuccess(Dispatch(MessageType::"Storage.Directory.Create", RequestJson));
        AssertSuccess(Dispatch(MessageType::"Storage.Directory.Exists", RequestJson));
        RequestJson := StorageRequest('X79-dir/X79-file.txt');
        RequestJson.Add('contentBase64', Encode('X79 original bytes'));
        AssertSuccess(Dispatch(MessageType::"Storage.File.Create", RequestJson));
        RequestJson := StorageRequest('X79-dir/X79-file.txt');
        ResponseJson := Dispatch(MessageType::"Storage.File.Get", RequestJson);
        AssertSuccess(ResponseJson);
        LibraryAssert.AreEqual(Encode('X79 original bytes'), ReadText(ReadData(ResponseJson), 'contentBase64'), 'Actor reads the uploaded bytes.');
        AssertSuccess(Dispatch(MessageType::"Storage.File.Exists", RequestJson));
        RequestJson := CopyRequest('X79-dir/X79-file.txt', 'X79-dir/X79-copy.txt');
        AssertSuccess(Dispatch(MessageType::"Storage.File.Copy", RequestJson));
        RequestJson := CopyRequest('X79-dir/X79-copy.txt', 'X79-dir/X79-moved.txt');
        AssertSuccess(Dispatch(MessageType::"Storage.File.Move", RequestJson));
        RequestJson := StorageRequest('X79-dir');
        AssertSuccess(Dispatch(MessageType::"Storage.File.List", RequestJson));
        AssertSuccess(Dispatch(MessageType::"Storage.Directory.List", RequestJson));
        RequestJson := StorageRequest('X79-dir/X79-moved.txt');
        AssertSuccess(Dispatch(MessageType::"Storage.File.Delete", RequestJson));
        RequestJson := StorageRequest('X79-dir/X79-file.txt');
        AssertSuccess(Dispatch(MessageType::"Storage.File.Delete", RequestJson));
        RequestJson := StorageRequest('X79-dir');
        AssertSuccess(Dispatch(MessageType::"Storage.Directory.Delete", RequestJson));
        Observe();
        LibraryAssert.AreEqual(0, MockState.FilePaths().Count(), 'Read back deletion of every created mock file.');
        LibraryAssert.IsFalse(MockState.HasDirectory('X79-dir'), 'Read back directory deletion.');
        AssertSetupUnchanged();
    end;

    [Test]
    /// <summary>A malformed file request must fail before the mock backend or database changes.</summary>
    procedure Scenario_AC02_InvalidFileInput_PreservesState()
    var
        MockState: Codeunit "Storage Mock State";
        RequestJson: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        // Story79 AC02 | Time: independent of WorkDate | Risk: validate before connector write.
        Initialize();
        LowerStorageActor();
        RequestJson := StorageRequest('X79-invalid.txt');
        AssertStructuredError(Dispatch(MessageType::"Storage.File.Create", RequestJson), 'MissingParameter');
        Observe();
        LibraryAssert.AreEqual(0, MockState.FilePaths().Count(), 'Missing content must create no file.');
        AssertSetupUnchanged();
    end;

    [Test]
    /// <summary>Granted upload Begin/Append/Status/Commit writes exact bytes and clears persisted chunks.</summary>
    procedure Scenario_AC01_GrantedUpload_StoresBytesAndClearsChunks()
    var
        UploadSession: Record "Storage Upload Session ori";
        UploadChunk: Record "Storage Upload Chunk ori";
        MockState: Codeunit "Storage Mock State";
        UploadId: Guid;
        ResponseJson: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        // Story79 AC01 | Time: independent of WorkDate | Risk: inherent upload grants; one real session.
        Initialize();
        LowerStorageActor();
        UploadId := BeginUpload(true);
        AppendUpload(UploadId, 1, 'X79 first ');
        AppendUpload(UploadId, 2, 'second');
        ResponseJson := Dispatch(MessageType::"Storage.Upload.Status", UploadRequest(UploadId));
        AssertSuccess(ResponseJson);
        LibraryAssert.AreEqual(2, ReadInteger(ReadData(ResponseJson), 'chunkCount'), 'Status must see both actor chunks.');
        AssertSuccess(Dispatch(MessageType::"Storage.Upload.Commit", UploadRequest(UploadId)));
        Observe();
        UploadSession.ReadIsolation := IsolationLevel::ReadCommitted;
        UploadSession.Get(UploadId);
        LibraryAssert.AreEqual(UploadSession.Status::Committed, UploadSession.Status, 'Persisted session is committed.');
        UploadChunk.ReadIsolation := IsolationLevel::ReadCommitted;
        UploadChunk.SetRange("Upload Id", UploadId);
        LibraryAssert.IsTrue(UploadChunk.IsEmpty(), 'Committed chunks are cleared.');
        LibraryAssert.AreEqual(Encode('X79 first second'), MockState.GetFileContent(StoredMockPath(UploadSession."Target Path")), 'Mock readback verifies byte order.');
    end;

    [Test]
    /// <summary>An empty upload cannot commit; subsequent actual-role abort removes its chunks.</summary>
    procedure Scenario_AC02_EmptyUpload_RefusesCommitThenAborts()
    var
        UploadSession: Record "Storage Upload Session ori";
        UploadChunk: Record "Storage Upload Chunk ori";
        MockState: Codeunit "Storage Mock State";
        UploadId: Guid;
        MessageType: Enum "Message Type ori";
    begin
        // Story79 AC02 | Time: independent of WorkDate | Risk: no empty-upload mutation.
        Initialize();
        LowerStorageActor();
        UploadId := BeginUpload(true);
        // The refusal rolls the open transaction back. Persist the session first so the row remains.
        Commit();
        AssertStructuredError(Dispatch(MessageType::"Storage.Upload.Commit", UploadRequest(UploadId)), 'PreconditionFailed');
        Observe();
        UploadSession.ReadIsolation := IsolationLevel::ReadCommitted;
        UploadSession.Get(UploadId);
        LibraryAssert.AreEqual(UploadSession.Status::Open, UploadSession.Status, 'Denied empty commit keeps the session open.');
        LibraryAssert.AreEqual(0, MockState.FilePaths().Count(), 'Empty commit creates no file.');
        LowerStorageActor();
        AppendUpload(UploadId, 1, 'X79 abort bytes');
        AssertSuccess(Dispatch(MessageType::"Storage.Upload.Abort", UploadRequest(UploadId)));
        Observe();
        Clear(UploadSession);
        UploadSession.ReadIsolation := IsolationLevel::ReadCommitted;
        LibraryAssert.IsFalse(UploadSession.Get(UploadId), 'Abort discards the session.');
        UploadChunk.ReadIsolation := IsolationLevel::ReadCommitted;
        UploadChunk.SetRange("Upload Id", UploadId);
        LibraryAssert.IsTrue(UploadChunk.IsEmpty(), 'Abort clears its persisted chunks.');
        LibraryAssert.AreEqual(0, MockState.FilePaths().Count(), 'Abort writes no mock file.');
    end;

    [Test]
    /// <summary>Issue 313: with the shipped role only, a storageCode of the wrong type is refused and creates nothing.</summary>
    procedure Scenario_313_WrongTypeStorageCode_CreatesNothing()
    var
        RequestJson: JsonObject;
        WrongValue: JsonObject;
        ResponseJson: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        Initialize();
        WrongValue.Add('bad', true);
        RequestJson := CreateAttachmentRequest();
        RequestJson.Add('storageCode', WrongValue);
        LowerNativeActor(true);
        ResponseJson := Dispatch(MessageType::"Storage.Attachment.CreateForRecord", RequestJson);
        Observe();
        AssertStructuredError(ResponseJson, 'InvalidParameterFormat');
        LibraryAssert.AreEqual('storageCode', ReadText(ResponseJson, 'parameter'), 'The refusal must name storageCode.');
        AssertNativeAttachments(0);
    end;

    [Test]
    /// <summary>Granted CommitToRecord and CreateForRecord produce native attachments with actual persisted content.</summary>
    procedure Scenario_AC01_GrantedNativeTarget_PersistsContent()
    var
        UploadId: Guid;
        RequestJson: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        // Story79 AC01 | Time: independent of WorkDate | Risk: enumerated native baseline only.
        Initialize();
        LowerNativeActor(true);
        UploadId := BeginUpload(false);
        AppendUpload(UploadId, 1, 'X79 buffered bytes');
        RequestJson := NativeRequest(UploadId);
        AssertSuccess(Dispatch(MessageType::"Storage.Upload.CommitToRecord", RequestJson));
        RequestJson := CreateAttachmentRequest();
        AssertSuccess(Dispatch(MessageType::"Storage.Attachment.CreateForRecord", RequestJson));
        Observe();
        AssertNativeAttachments(2);
        AssertAttachmentBytes('X79-upload', 'X79 buffered bytes');
        AssertAttachmentBytes('X79-inline', 'X79 inline bytes');
    end;

    [Test]
    /// <summary>Missing Customer read is denied at the genuine source table before a target attachment is inserted.</summary>
    procedure Scenario_AC02_MissingSourceRead_CreatesNothing()
    var
        Customer: Record Customer;
        DocumentAttachment: Record "Document Attachment";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        // Story79 AC02 | Time: independent of WorkDate | Risk: isolate source read from target mutation.
        Initialize();
        LowerStorageActor();
        LowerPermissions.AddPermissionSet('Storage79 Source ori');
        LibraryAssert.IsFalse(Customer.ReadPermission(), 'The actual actor must lack Customer read.');
        LibraryAssert.IsTrue(DocumentAttachment.WritePermission(), 'Target mutation must be granted to isolate source denial.');
        RequestJson := CreateAttachmentRequest();
        ResponseJson := Dispatch(MessageType::"Storage.Attachment.CreateForRecord", RequestJson);
        Observe();
        AssertNativeAttachments(0);
        AssertSetupUnchanged();
        AssertStructuredError(ResponseJson, 'PermissionDenied');
    end;

    [Test]
    /// <summary>Missing native mutation cannot consume a buffered session or its persisted chunk.</summary>
    procedure Scenario_AC02_MissingTargetWrite_PreservesUpload()
    var
        Customer: Record Customer;
        DocumentAttachment: Record "Document Attachment";
        UploadSession: Record "Storage Upload Session ori";
        UploadChunk: Record "Storage Upload Chunk ori";
        UploadId: Guid;
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        // Story79 AC02 | Time: independent of WorkDate | Risk: prevent denied commit from consuming chunks.
        Initialize();
        LowerNativeActor(true);
        UploadId := BeginUpload(false);
        AppendUpload(UploadId, 1, 'X79 retained bytes');
        Observe();
        LowerNativeActor(false);
        LibraryAssert.IsTrue(Customer.ReadPermission(), 'Source table remains readable.');
        LibraryAssert.IsTrue(DocumentAttachment.ReadPermission(), 'Native target remains readable.');
        LibraryAssert.IsFalse(DocumentAttachment.WritePermission(), 'Native target mutation must actually be absent.');
        RequestJson := NativeRequest(UploadId);
        ResponseJson := Dispatch(MessageType::"Storage.Upload.CommitToRecord", RequestJson);
        Observe();
        AssertNativeAttachments(0);
        UploadSession.ReadIsolation := IsolationLevel::ReadCommitted;
        UploadSession.Get(UploadId);
        LibraryAssert.AreEqual(UploadSession.Status::Open, UploadSession.Status, 'Denied target write keeps the session open.');
        LibraryAssert.AreEqual(1, UploadSession."Chunk Count", 'Denied target write preserves chunk metadata.');
        UploadChunk.ReadIsolation := IsolationLevel::ReadCommitted;
        UploadChunk.Get(UploadId, 1);
        LibraryAssert.AreEqual(18, UploadChunk.Size, 'Denied target write preserves chunk byte size.');
        AssertChunkBytes(UploadChunk, 'X79 retained bytes');
        AssertStructuredError(ResponseJson, 'PermissionDenied');
    end;

    [Test]
    /// <summary>Granted offload, transparent open and restore preserve the native content roundtrip.</summary>
    procedure Scenario_AC01_GrantedOffloadOpenRestore_Roundtrips()
    var
        DocumentAttachment: Record "Document Attachment";
        AttachmentLink: Record "Storage Attachment Link ori";
        MockState: Codeunit "Storage Mock State";
        AttachmentId: Guid;
        StoragePath: Text;
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        // Story79 AC01 | Time: offload timestamp not asserted | Risk: #11 native contract hold remains.
        Initialize();
        SeedNativeAttachment(AttachmentId);
        LowerNativeActor(true);
        RequestJson := AttachmentRequest(AttachmentId);
        RequestJson.Add('storageCode', StorageCode);
        ResponseJson := Dispatch(MessageType::"Storage.Attachment.Offload", RequestJson);
        AssertSuccess(ResponseJson);
        Observe();
        AttachmentLink.ReadIsolation := IsolationLevel::ReadCommitted;
        AttachmentLink.Get(Database::"Document Attachment", AttachmentId);
        StoragePath := AttachmentLink."Storage Path";
        LibraryAssert.AreEqual(Encode('X79 inline bytes'), MockState.GetFileContent(StoredMockPath(StoragePath)), 'Offload writes exact mock bytes.');
        LowerNativeActor(true);
        DocumentAttachment.GetBySystemId(AttachmentId);
        AssertOpenAttachmentBytes(DocumentAttachment, 'X79 inline bytes');
        RequestJson := AttachmentRequest(AttachmentId);
        AssertSuccess(Dispatch(MessageType::"Storage.Attachment.Restore", RequestJson));
        Observe();
        Clear(AttachmentLink);
        AttachmentLink.ReadIsolation := IsolationLevel::ReadCommitted;
        LibraryAssert.IsFalse(AttachmentLink.Get(Database::"Document Attachment", AttachmentId), 'Restore removes the persisted link.');
        LibraryAssert.IsFalse(MockState.HasFile(StoragePath), 'Restore removes the mock remote copy.');
        Clear(DocumentAttachment);
        DocumentAttachment.ReadIsolation := IsolationLevel::ReadCommitted;
        DocumentAttachment.GetBySystemId(AttachmentId);
        AssertOpenAttachmentBytes(DocumentAttachment, 'X79 inline bytes');
    end;

    [Test]
    /// <summary>Link mutation denial occurs before clearing the native blob or writing mock storage.</summary>
    procedure Scenario_AC02_MissingLinkWrite_PreservesNativeAndStorage()
    var
        DocumentAttachment: Record "Document Attachment";
        AttachmentLink: Record "Storage Attachment Link ori";
        MockState: Codeunit "Storage Mock State";
        AttachmentId: Guid;
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        // Story79 AC02 | Time: independent of WorkDate | Risk: app-only omission fixture.
        Initialize();
        SeedNativeAttachment(AttachmentId);
        LowerActor('Storage79 Link ori');
        AddNativeBaseline();
        LibraryAssert.IsTrue(AttachmentLink.ReadPermission(), 'Link read must remain granted.');
        LibraryAssert.IsFalse(AttachmentLink.WritePermission(), 'Link mutation must actually be absent.');
        LibraryAssert.IsTrue(DocumentAttachment.WritePermission(), 'Native write remains granted to isolate link denial.');
        RequestJson := AttachmentRequest(AttachmentId);
        RequestJson.Add('storageCode', StorageCode);
        ResponseJson := Dispatch(MessageType::"Storage.Attachment.Offload", RequestJson);
        Observe();
        AttachmentLink.ReadIsolation := IsolationLevel::ReadCommitted;
        LibraryAssert.IsFalse(AttachmentLink.Get(Database::"Document Attachment", AttachmentId), 'Denied offload creates no link.');
        DocumentAttachment.ReadIsolation := IsolationLevel::ReadCommitted;
        DocumentAttachment.GetBySystemId(AttachmentId);
        AssertOpenAttachmentBytes(DocumentAttachment, 'X79 inline bytes');
        LibraryAssert.AreEqual(0, MockState.FilePaths().Count(), 'Denied offload never reaches remote mutation.');
        AssertStructuredError(ResponseJson, 'PermissionDenied');
    end;

    [Test]
    /// <summary>Actual Data Exchange discovery role can retrieve a fully seeded definition and entry.</summary>
    procedure Scenario_AC01_GrantedDataExchange_ReadsSeededGraph()
    var
        EntryNo: Integer;
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        // Story79 AC01 | Time: independent of WorkDate | Risk: shipped discovery only.
        Initialize();
        EntryNo := SeedDataExchange();
        LowerActor('BIFROST DataExch ori');
        AssertDiscoveryReads(0);
        RequestJson.Add('code', DefinitionCode);
        ResponseJson := Dispatch(MessageType::"DataExchange.Definition.Get", RequestJson);
        AssertSuccess(ResponseJson);
        LibraryAssert.AreEqual(DefinitionCode, ReadText(ReadData(ResponseJson), 'code'), 'The seeded definition was actually reached.');
        ResponseJson := Dispatch(MessageType::"DataExchange.Definition.Export", RequestJson);
        AssertSuccess(ResponseJson);
        LibraryAssert.AreEqual(DefinitionCode, ReadText(ReadData(ResponseJson), 'code'), 'Header export reaches the same seeded definition.');
        LibraryAssert.AreEqual('X79 seeded definition', ReadText(ReadData(ResponseJson), 'name'), 'Header export returns the persisted name.');
        Clear(RequestJson);
        AssertSuccess(Dispatch(MessageType::"DataExchange.Definition.List", RequestJson));
        AssertSuccess(Dispatch(MessageType::"DataExchange.Type.List", RequestJson));
        AssertSuccess(Dispatch(MessageType::"DataExchange.Entry.List", RequestJson));
        RequestJson.Add('entryNo', EntryNo);
        RequestJson.Add('includeFields', true);
        RequestJson.Add('includeFileContent', true);
        ResponseJson := Dispatch(MessageType::"DataExchange.Entry.Get", RequestJson);
        AssertSuccess(ResponseJson);
        LibraryAssert.AreEqual(Encode('X79 data exchange bytes'), ReadText(ReadData(ResponseJson), 'contentBase64'), 'Actor sees exact persisted entry bytes.');
        Observe();
        AssertDataExchangeUnchanged(EntryNo);
    end;

    [Test]
    /// <summary>Registered Type.Set cannot modify a type under the advertised read-only discovery role.</summary>
    procedure Scenario_AC02_ReadOnlyTypeSet_PreservesGraph()
    var
        MessageType: Enum "Message Type ori";
    begin
        // Story79 AC02 | Time: independent of WorkDate | Risk: #82 owns structured refusal implementation.
        AssertDataExchangeWriteDenial(MessageType::"DataExchange.Type.Set", false);
    end;

    [Test]
    /// <summary>Registered Import.Run cannot insert an entry under the discovery role.</summary>
    procedure Scenario_AC02_ReadOnlyImportRun_CreatesNoEntry()
    var
        MessageType: Enum "Message Type ori";
    begin
        // Story79 AC02 | Time: independent of WorkDate | Risk: valid input must reach permission boundary.
        AssertDataExchangeWriteDenial(MessageType::"DataExchange.Import.Run", false);
    end;

    [Test]
    /// <summary>Registered Export.Run cannot insert an entry for a valid export definition under the discovery role.</summary>
    procedure Scenario_AC02_ReadOnlyExportRun_CreatesNoEntry()
    var
        MessageType: Enum "Message Type ori";
    begin
        // Story79 AC02 | Time: independent of WorkDate | Risk: actual export type; no input-error substitute.
        AssertDataExchangeWriteDenial(MessageType::"DataExchange.Export.Run", true);
    end;

    [Test]
    /// <summary>Definition export refuses a missing header read without modifying the seeded graph.</summary>
    procedure Scenario_AC02_ExportMissingRead_PreservesGraph()
    var
        EntryNo: Integer;
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        // Story79 AC02 | Time: none | Risk: the query codeunit must not mask an omitted caller grant.
        Initialize();
        EntryNo := SeedDataExchange();
        LowerActor('Storage79 Def ori');
        AssertDiscoveryReads(Database::"Data Exch. Def");
        RequestJson.Add('code', DefinitionCode);
        ResponseJson := Dispatch(MessageType::"DataExchange.Definition.Export", RequestJson);
        Observe();
        AssertDataExchangeUnchanged(EntryNo);
        AssertStructuredError(ResponseJson, 'PermissionDenied');
        LibraryAssert.AreEqual(Format(Database::"Data Exch. Def", 0, 9), ReadText(ResponseJson, 'received'), 'The denial must identify the omitted definition read.');
    end;

    // Each omission exercises the real seeded query graph, not an IsEnabled helper.
    [Test]
    /// <summary>Entry read omission preserves the seeded entry and its content.</summary>
    procedure Scenario_AC02_MissingEntryRead_PreservesGraph()
    begin
        // Story79 AC02 | Time: independent of WorkDate | Risk: exact read omission.
        AssertDiscoveryDenial('Storage79 Entry ori', Database::"Data Exch.", true);
    end;

    [Test]
    /// <summary>Column read omission cannot produce an incomplete successful definition.</summary>
    procedure Scenario_AC02_MissingColumnRead_PreservesGraph()
    begin
        // Story79 AC02 | Time: independent of WorkDate | Risk: nested query read.
        AssertDiscoveryDenial('Storage79 Column ori', Database::"Data Exch. Column Def", false);
    end;

    [Test]
    /// <summary>Definition read omission is isolated from every other discovery prerequisite.</summary>
    procedure Scenario_AC02_MissingDefinitionRead_PreservesGraph()
    begin
        // Story79 AC02 | Time: independent of WorkDate | Risk: exact read omission.
        AssertDiscoveryDenial('Storage79 Def ori', Database::"Data Exch. Def", false);
    end;

    [Test]
    /// <summary>Field read omission refuses a seeded entry with fields requested.</summary>
    procedure Scenario_AC02_MissingFieldRead_PreservesGraph()
    begin
        // Story79 AC02 | Time: independent of WorkDate | Risk: nested field read.
        AssertDiscoveryDenial('Storage79 Field ori', Database::"Data Exch. Field", true);
    end;

    [Test]
    /// <summary>Field mapping omission is denied on the actual definition graph.</summary>
    procedure Scenario_AC02_MissingFieldMappingRead_PreservesGraph()
    begin
        // Story79 AC02 | Time: independent of WorkDate | Risk: nested mapping read.
        AssertDiscoveryDenial('Storage79 FldMap ori', Database::"Data Exch. Field Mapping", false);
    end;

    [Test]
    /// <summary>Line definition omission cannot silently produce an empty graph.</summary>
    procedure Scenario_AC02_MissingLineRead_PreservesGraph()
    begin
        // Story79 AC02 | Time: independent of WorkDate | Risk: nested line read.
        AssertDiscoveryDenial('Storage79 Line ori', Database::"Data Exch. Line Def", false);
    end;

    [Test]
    /// <summary>Mapping omission is denied rather than returning partial definition data.</summary>
    procedure Scenario_AC02_MissingMappingRead_PreservesGraph()
    begin
        // Story79 AC02 | Time: independent of WorkDate | Risk: nested mapping read.
        AssertDiscoveryDenial('Storage79 Map ori', Database::"Data Exch. Mapping", false);
    end;

    [Test]
    /// <summary>Type read omission is isolated and preserves the definition graph.</summary>
    procedure Scenario_AC02_MissingTypeRead_PreservesGraph()
    begin
        // Story79 AC02 | Time: independent of WorkDate | Risk: used-by type read.
        AssertDiscoveryDenial('Storage79 Type ori', Database::"Data Exchange Type", false);
    end;

    // #150 pipeline types. Each refusal sends a complete, valid request so the permission boundary is what refuses it.
    [Test]
    /// <summary>Entry.Process under the Data Exchange role refuses a mapping target the caller cannot write and changes nothing.</summary>
    procedure Scenario_AC02_ProcessWithoutTargetWrite_PreservesEntry()
    var
        EntryLink: Record "DataExch Entry Link ori";
        EntryNo: Integer;
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        // Story79 AC02 | Time: none | Risk: the target-table check must refuse before any mapping runs.
        Initialize();
        EntryNo := SeedDataExchange();
        LowerActor('BIFROST DataExch ori');
        AssertDiscoveryReads(0);
        RequestJson.Add('entryNo', EntryNo);
        ResponseJson := Dispatch(MessageType::"DataExchange.Entry.Process", RequestJson);
        Observe();
        AssertDataExchangeUnchanged(EntryNo);
        EntryLink.ReadIsolation := IsolationLevel::ReadCommitted;
        // #276: the seeded entry carries the Bifröst marker; a refused process must leave it unprocessed.
        LibraryAssert.IsTrue(EntryLink.Get(EntryNo), 'The seeded entry marker stays.');
        LibraryAssert.IsFalse(EntryLink.Processed, 'A refused process does not mark the entry processed.');
        AssertStructuredError(ResponseJson, 'PermissionDenied');
        LibraryAssert.AreEqual(Format(EntryNo, 0, 9), ReadText(ResponseJson, 'received'), 'The denial identifies the supplied entry whose mapping the actor cannot write.');
    end;

    [Test]
    /// <summary>Entry.Process succeeds with the Data Exchange role plus write on the mapping target table, without any Data Exchange table mutation.</summary>
    procedure Scenario_AC01_ProcessWithTargetWrite_WritesTargetRows()
    var
        DataExch: Record "Data Exch.";
        EntryLink: Record "DataExch Entry Link ori";
        Fixture: Codeunit "DataExch Fixture ori";
        ImportDefinitionCode: Code[20];
        EntryNo: Integer;
        RequestJson: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        // Story79 AC01 | Time: none | Risk: the entry marker is written through its inherent permissions only.
        Initialize();
        ImportDefinitionCode := Fixture.CreateImportDefinition(0);
        EntryNo := ImportFixtureEntry(ImportDefinitionCode);
        LowerActor('BIFROST DataExch ori');
        LowerPermissions.AddPermissionSet('DX Test Target ori');
        LibraryAssert.IsFalse(DataExch.WritePermission(), 'The actor holds no Data Exch. mutation.');
        RequestJson.Add('entryNo', EntryNo);
        RequestJson.Add('mappingLineDef', 'LINES');
        AssertSuccess(Dispatch(MessageType::"DataExchange.Entry.Process", RequestJson));
        Observe();
        LibraryAssert.AreEqual(2, Fixture.TargetCount(EntryNo), 'Both parsed lines reach the mapping target.');
        EntryLink.ReadIsolation := IsolationLevel::ReadCommitted;
        EntryLink.Get(EntryNo);
        LibraryAssert.IsTrue(EntryLink.Processed, 'The processed entry is marked processed.');
    end;

    [Test]
    /// <summary>A line run records its completion with only the Data Exchange role and write on the mapping target.</summary>
    procedure Scenario_AC17_RestrictedUser_RecordsLine()
    var
        DataExch: Record "Data Exch.";
        EntryLine: Record "DataExch Entry Line ori";
        Fixture: Codeunit "DataExch Fixture ori";
        ImportDefinitionCode: Code[20];
        EntryNo: Integer;
        RequestJson: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        // Story320 AC17 | Time: none | Risk: the completion row is written through inherent permissions only.
        Initialize();
        ImportDefinitionCode := Fixture.CreateImportDefinition(0);
        EntryNo := ImportFixtureEntry(ImportDefinitionCode);
        LowerActor('BIFROST DataExch ori');
        LowerPermissions.AddPermissionSet('DX Test Target ori');
        LibraryAssert.IsFalse(DataExch.WritePermission(), 'The actor holds no Data Exch. mutation.');
        RequestJson.Add('entryNo', EntryNo);
        RequestJson.Add('mappingLineDef', 'LINES');
        AssertSuccess(Dispatch(MessageType::"DataExchange.Entry.Process", RequestJson));
        Observe();
        EntryLine.ReadIsolation := IsolationLevel::ReadCommitted;
        LibraryAssert.IsTrue(EntryLine.Get(EntryNo, 'LINES'), 'Line A is recorded as completed.');
    end;

    [Test]
    /// <summary>Entry.Delete under the read-only Data Exchange role refuses before deleting the entry or its fields.</summary>
    procedure Scenario_AC02_ReadOnlyEntryDelete_PreservesEntry()
    var
        EntryNo: Integer;
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        // Story79 AC02 | Time: none | Risk: the Data Exch. mutation check must come before the lookup and the delete.
        Initialize();
        EntryNo := SeedDataExchange();
        LowerActor('BIFROST DataExch ori');
        AssertDiscoveryReads(0);
        RequestJson.Add('entryNo', EntryNo);
        ResponseJson := Dispatch(MessageType::"DataExchange.Entry.Delete", RequestJson);
        Observe();
        AssertDataExchangeUnchanged(EntryNo);
        AssertStructuredError(ResponseJson, 'PermissionDenied');
        LibraryAssert.AreEqual(Format(Database::"Data Exch.", 0, 9), ReadText(ResponseJson, 'received'), 'The denial names the missing Data Exch. mutation.');
    end;

    [Test]
    /// <summary>Entry.Delete with Data Exch. mutation but no Data Exch. Field mutation refuses before the cascading delete.</summary>
    procedure Scenario_AC02_EntryDeleteWithoutFieldWrite_PreservesEntry()
    var
        DataExch: Record "Data Exch.";
        DataExchField: Record "Data Exch. Field";
        EntryNo: Integer;
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        // Story79 AC02 | Time: none | Risk: the trigger deletes the fields, so their mutation is checked first.
        Initialize();
        EntryNo := SeedDataExchange();
        LowerActor('BIFROST DataExch ori');
        LowerPermissions.AddPermissionSet('Storage79 DxWr ori');
        LibraryAssert.IsTrue(DataExch.WritePermission(), 'The entry mutation is granted to isolate the field check.');
        LibraryAssert.IsFalse(DataExchField.WritePermission(), 'The field mutation must be absent.');
        RequestJson.Add('entryNo', EntryNo);
        ResponseJson := Dispatch(MessageType::"DataExchange.Entry.Delete", RequestJson);
        Observe();
        AssertDataExchangeUnchanged(EntryNo);
        AssertStructuredError(ResponseJson, 'PermissionDenied');
        LibraryAssert.AreEqual(Format(Database::"Data Exch. Field", 0, 9), ReadText(ResponseJson, 'received'), 'The denial names the missing Data Exch. Field mutation.');
    end;

    [Test]
    /// <summary>Entry.Delete succeeds with the Data Exchange role plus the standard entry and field mutation, and leaves the definition.</summary>
    procedure Scenario_AC01_EntryDeleteWithRowWrite_DeletesEntry()
    var
        DataExch: Record "Data Exch.";
        DataExchField: Record "Data Exch. Field";
        DataExchDef: Record "Data Exch. Def";
        EntryNo: Integer;
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        // Story79 AC01 | Time: none | Risk: minimum documented grant; definition tables stay read-only.
        Initialize();
        EntryNo := SeedDataExchange();
        LowerActor('BIFROST DataExch ori');
        LowerPermissions.AddPermissionSet('Storage79 DxRows ori');
        LibraryAssert.IsFalse(DataExchDef.WritePermission(), 'The actor holds no definition mutation.');
        RequestJson.Add('entryNo', EntryNo);
        ResponseJson := Dispatch(MessageType::"DataExchange.Entry.Delete", RequestJson);
        AssertSuccess(ResponseJson);
        LibraryAssert.AreEqual(1, ReadInteger(ReadData(ResponseJson), 'deletedFieldCount'), 'The response counts the seeded field.');
        Observe();
        DataExch.ReadIsolation := IsolationLevel::ReadCommitted;
        LibraryAssert.IsFalse(DataExch.Get(EntryNo), 'The entry is deleted.');
        DataExchField.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchField.SetRange("Data Exch. No.", EntryNo);
        LibraryAssert.IsTrue(DataExchField.IsEmpty(), 'The entry fields are deleted with it.');
        DataExchDef.ReadIsolation := IsolationLevel::ReadCommitted;
        LibraryAssert.IsTrue(DataExchDef.Get(DefinitionCode), 'The definition stays.');
    end;

    [Test]
    /// <summary>Definition.Import under the read-only Data Exchange role refuses a valid definition XML and installs nothing.</summary>
    procedure Scenario_AC02_ReadOnlyDefinitionImport_InstallsNothing()
    var
        DataExchDef: Record "Data Exch. Def";
        LineDef: Record "Data Exch. Line Def";
        EntryNo: Integer;
        NewCode: Code[20];
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        // Story79 AC02 | Time: none | Risk: the five definition write checks run before the XML is read or installed.
        Initialize();
        EntryNo := SeedDataExchange();
        NewCode := NewFixtureCode();
        RequestJson := DefinitionImportRequest(NewCode);
        LowerActor('BIFROST DataExch ori');
        AssertDiscoveryReads(0);
        ResponseJson := Dispatch(MessageType::"DataExchange.Definition.Import", RequestJson);
        Observe();
        AssertDataExchangeUnchanged(EntryNo);
        DataExchDef.ReadIsolation := IsolationLevel::ReadCommitted;
        LibraryAssert.IsFalse(DataExchDef.Get(NewCode), 'A refused import installs no definition.');
        LineDef.ReadIsolation := IsolationLevel::ReadCommitted;
        LineDef.SetRange("Data Exch. Def Code", NewCode);
        LibraryAssert.IsTrue(LineDef.IsEmpty(), 'A refused import installs no line definition.');
        AssertStructuredError(ResponseJson, 'PermissionDenied');
        LibraryAssert.AreEqual(Format(Database::"Data Exch. Def", 0, 9), ReadText(ResponseJson, 'received'), 'The denial names the missing definition mutation.');
    end;

    [Test]
    /// <summary>Definition.Import succeeds with the Data Exchange role plus the standard definition-table mutation.</summary>
    procedure Scenario_AC01_DefinitionImportWithDefWrite_InstallsCopy()
    var
        DataExchDef: Record "Data Exch. Def";
        LineDef: Record "Data Exch. Line Def";
        Mapping: Record "Data Exch. Mapping";
        DataExch: Record "Data Exch.";
        EntryNo: Integer;
        NewCode: Code[20];
        RequestJson: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        // Story79 AC01 | Time: none | Risk: minimum documented grant; entry tables stay read-only.
        Initialize();
        EntryNo := SeedDataExchange();
        NewCode := NewFixtureCode();
        RequestJson := DefinitionImportRequest(NewCode);
        LowerActor('BIFROST DataExch ori');
        LowerPermissions.AddPermissionSet('Storage79 DxDef ori');
        LibraryAssert.IsFalse(DataExch.WritePermission(), 'The actor holds no entry mutation.');
        AssertSuccess(Dispatch(MessageType::"DataExchange.Definition.Import", RequestJson));
        Observe();
        DataExchDef.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchDef.Get(NewCode);
        LibraryAssert.AreEqual('X79 seeded definition', DataExchDef.Name, 'The copy carries the exported name.');
        LineDef.ReadIsolation := IsolationLevel::ReadCommitted;
        LibraryAssert.IsTrue(LineDef.Get(NewCode, 'X79-LINE'), 'The copy carries the line definition.');
        Mapping.ReadIsolation := IsolationLevel::ReadCommitted;
        LibraryAssert.IsTrue(Mapping.Get(NewCode, 'X79-LINE', Database::Customer), 'The copy carries the mapping.');
        AssertDataExchangeUnchanged(EntryNo);
    end;

    [Test]
    /// <summary>#369 AC06: without template read rights, retain the structured batch refusal.</summary>
    procedure Scenario_AC06_NoTemplateRead_KeepsBatchAnswer()
    var
        GenJournalTemplate: Record "Gen. Journal Template";
        GenJournalBatch: Record "Gen. Journal Batch";
        GenJournalLine: Record "Gen. Journal Line";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        TemplateName: Code[10];
        BatchName: Code[10];
    begin
        Initialize();
        SeedPaymentJournal(TemplateName, BatchName);
        LowerActor('Att369 Batch ori');
        LibraryAssert.IsFalse(GenJournalTemplate.ReadPermission(), 'AC06 must exercise the no-template-read branch.');
        LibraryAssert.IsTrue(GenJournalBatch.ReadPermission(), 'Batch lookup remains available.');
        RequestJson.Add('journalTemplate', NewJournalCode());
        RequestJson.Add('journalBatch', BatchName);
        RequestJson.Add('inline', true);

        ResponseJson := Dispatch("Message Type ori"::"DataExchange.PaymentExport.Run", RequestJson);

        AssertStructuredError(ResponseJson, 'RecordNotFound');
        LibraryAssert.AreEqual('journalBatch', ReadText(ResponseJson, 'parameter'), 'AC06 preserves the batch answer.');
        LibraryAssert.AreEqual(BatchName, ReadText(ResponseJson, 'received'), 'AC06 preserves the batch received value.');
        Observe();
        GenJournalLine.SetRange("Journal Template Name", TemplateName);
        GenJournalLine.SetRange("Journal Batch Name", BatchName);
        GenJournalLine.DeleteAll(false);
        GenJournalBatch.Get(TemplateName, BatchName);
        GenJournalBatch.Delete(false);
        GenJournalTemplate.Get(TemplateName);
        GenJournalTemplate.Delete(false);
    end;

    [Test]
    /// <summary>PaymentExport.Run under the Data Exchange role refuses a valid journal request and leaves the journal and registers untouched.</summary>
    procedure Scenario_AC02_ReadOnlyPaymentExport_PreservesJournal()
    var
        GenJournalLine: Record "Gen. Journal Line";
        TemplateName: Code[10];
        BatchName: Code[10];
        DataExchCount: Integer;
        RegisterCount: Integer;
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        // Story79 AC02 | Time: none | Risk: the journal mutation check must come before the base-app export marks lines.
        Initialize();
        SeedPaymentJournal(TemplateName, BatchName);
        DataExchCount := CountDataExchEntries();
        RegisterCount := CountTransferRegisters();
        LowerActor('BIFROST DataExch ori');
        LibraryAssert.IsFalse(GenJournalLine.WritePermission(), 'The journal mutation must be absent.');
        RequestJson.Add('journalTemplate', TemplateName);
        RequestJson.Add('journalBatch', BatchName);
        RequestJson.Add('inline', true);
        ResponseJson := Dispatch(MessageType::"DataExchange.PaymentExport.Run", RequestJson);
        Observe();
        GenJournalLine.ReadIsolation := IsolationLevel::ReadCommitted;
        GenJournalLine.Get(TemplateName, BatchName, 10000);
        LibraryAssert.IsFalse(GenJournalLine."Exported to Payment File", 'A refused export does not mark the line exported.');
        LibraryAssert.AreEqual(0, GenJournalLine."Data Exch. Entry No.", 'A refused export links no entry to the line.');
        LibraryAssert.AreEqual(DataExchCount, CountDataExchEntries(), 'A refused export creates no Data Exch. entry.');
        LibraryAssert.AreEqual(RegisterCount, CountTransferRegisters(), 'A refused export creates no credit transfer register.');
        AssertStructuredError(ResponseJson, 'PermissionDenied');
        LibraryAssert.AreEqual(Format(Database::"Gen. Journal Line", 0, 9), ReadText(ResponseJson, 'received'), 'The denial names the missing journal mutation.');
    end;

    [Test]
    /// <summary>CommitToDataExchange with both product roles but no Data Exch. mutation keeps the upload session and its bytes.</summary>
    procedure Scenario_AC02_ReadOnlyCommitToDataExchange_PreservesUpload()
    var
        EntryNo: Integer;
        UploadId: Guid;
        ResponseJson: JsonObject;
    begin
        // Story79 AC02 | Time: none | Risk: a denied commit must not consume the session or its chunks.
        Initialize();
        EntryNo := SeedDataExchange();
        UploadId := ArrangeUpload('X79 retained import bytes');
        LowerActor('BIFROST DataExch ori');
        LowerPermissions.AddPermissionSet('BIFROST Attach ori');
        AssertDiscoveryReads(0);
        ResponseJson := Dispatch("Message Type ori"::"Storage.Upload.CommitToDataExchange", CommitToDataExchangeRequest(UploadId, DefinitionCode));
        Observe();
        AssertDataExchangeUnchanged(EntryNo);
        AssertUploadRetained(UploadId, 'X79 retained import bytes');
        AssertStructuredError(ResponseJson, 'PermissionDenied');
        LibraryAssert.AreEqual(Format(Database::"Data Exch.", 0, 9), ReadText(ResponseJson, 'received'), 'The denial names the missing Data Exch. mutation.');
    end;

    [Test]
    /// <summary>CommitToDataExchange with Data Exch. mutation but no Data Exch. Field mutation keeps the upload session and its bytes.</summary>
    procedure Scenario_AC02_CommitToDataExchangeWithoutFieldWrite_PreservesUpload()
    var
        DataExchField: Record "Data Exch. Field";
        EntryNo: Integer;
        UploadId: Guid;
        ResponseJson: JsonObject;
    begin
        // Story79 AC02 | Time: none | Risk: the reader writes the fields, so their mutation is checked before the entry insert.
        Initialize();
        EntryNo := SeedDataExchange();
        UploadId := ArrangeUpload('X79 retained import bytes');
        LowerActor('BIFROST DataExch ori');
        LowerPermissions.AddPermissionSet('BIFROST Attach ori');
        LowerPermissions.AddPermissionSet('Storage79 DxWr ori');
        LibraryAssert.IsFalse(DataExchField.WritePermission(), 'The field mutation must be absent.');
        ResponseJson := Dispatch("Message Type ori"::"Storage.Upload.CommitToDataExchange", CommitToDataExchangeRequest(UploadId, DefinitionCode));
        Observe();
        AssertDataExchangeUnchanged(EntryNo);
        AssertUploadRetained(UploadId, 'X79 retained import bytes');
        AssertStructuredError(ResponseJson, 'PermissionDenied');
        LibraryAssert.AreEqual(Format(Database::"Data Exch. Field", 0, 9), ReadText(ResponseJson, 'received'), 'The denial names the missing Data Exch. Field mutation.');
    end;

    [Test]
    /// <summary>CommitToDataExchange succeeds with both product roles plus the standard entry and field mutation.</summary>
    procedure Scenario_AC01_CommitToDataExchangeWithRowWrite_ImportsUpload()
    var
        DataExch: Record "Data Exch.";
        DataExchField: Record "Data Exch. Field";
        DataExchDef: Record "Data Exch. Def";
        UploadSession: Record "Storage Upload Session ori";
        UploadChunk: Record "Storage Upload Chunk ori";
        Fixture: Codeunit "DataExch Fixture ori";
        ImportDefinitionCode: Code[20];
        UploadId: Guid;
        EntryNo: Integer;
        ResponseJson: JsonObject;
    begin
        // Story79 AC01 | Time: none | Risk: minimum documented grant; definition tables stay read-only.
        Initialize();
        ImportDefinitionCode := Fixture.CreateImportDefinition(0);
        UploadId := ArrangeUpload(Fixture.TwoLineCsv(false));
        LowerActor('BIFROST DataExch ori');
        LowerPermissions.AddPermissionSet('BIFROST Attach ori');
        LowerPermissions.AddPermissionSet('Storage79 DxRows ori');
        LibraryAssert.IsFalse(DataExchDef.WritePermission(), 'The actor holds no definition mutation.');
        ResponseJson := Dispatch("Message Type ori"::"Storage.Upload.CommitToDataExchange", CommitToDataExchangeRequest(UploadId, ImportDefinitionCode));
        AssertSuccess(ResponseJson);
        EntryNo := ReadInteger(ReadData(ResponseJson), 'entryNo');
        Observe();
        DataExch.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExch.Get(EntryNo);
        LibraryAssert.AreEqual(ImportDefinitionCode, DataExch."Data Exch. Def Code", 'The entry uses the requested definition.');
        DataExchField.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchField.SetRange("Data Exch. No.", EntryNo);
        LibraryAssert.AreEqual(ReadInteger(ReadData(ResponseJson), 'fieldCount'), DataExchField.Count(), 'The persisted fields match the response.');
        LibraryAssert.IsFalse(DataExchField.IsEmpty(), 'The reader parsed the uploaded lines.');
        UploadSession.ReadIsolation := IsolationLevel::ReadCommitted;
        UploadSession.Get(UploadId);
        LibraryAssert.AreEqual(UploadSession.Status::Committed, UploadSession.Status, 'The session is committed.');
        UploadChunk.ReadIsolation := IsolationLevel::ReadCommitted;
        UploadChunk.SetRange("Upload Id", UploadId);
        LibraryAssert.IsTrue(UploadChunk.IsEmpty(), 'The committed chunks are cleared.');
    end;

    [Test]
    /// <summary>Non-empty vendorNo requires Vendor read; omitting or clearing it needs no Vendor grant.</summary>
    procedure Vendor362_ReadPermissionRefusal()
    var
        SavedLanguage: Integer;
    begin
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        AssertVendorReadPermission362(true, false);
        AssertVendorReadPermission362(false, false);
        AssertVendorReadPermission362(true, true);
        AssertVendorReadPermission362(false, true);
        GlobalLanguage(1039);
        AssertVendorReadPermission362(true, false);
        AssertVendorReadPermission362(false, false);
        AssertVendorReadPermission362(true, true);
        AssertVendorReadPermission362(false, true);
        GlobalLanguage(SavedLanguage);
    end;

    local procedure AssertVendorReadPermission362(Linked: Boolean; EmptyVendor: Boolean)
    var
        Vendor: Record Vendor;
        IncomingDocument: Record "Incoming Document";
        Attachment: Record "Incoming Document Attachment";
        Link: Record "Storage Attachment Link ori";
        Session: Record "Storage Upload Session ori";
        StorageSetup: Record "Storage Setup ori";
        MockState: Codeunit "Storage Mock State";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        MessageType: Enum "Message Type ori";
        UploadId: Guid;
        EntryNo: Integer;
        BeforeDocuments: Integer;
        BeforeAttachments: Integer;
        BeforeLinks: Integer;
    begin
        Initialize();
        StorageSetup.Get(StorageCode);
        StorageSetup."Base Path" := '';
        StorageSetup.Modify(false);
        EntryNo := IncomingDocument.CreateIncomingDocument('X362 permissions', '');
        RequestJson.Add('incomingDocumentEntryNo', EntryNo);
        RequestJson.Add('vendorNo', 'X362-NOT-FOUND');
        if Linked then begin
            MockState.PutFile('X362.txt', Encode('X362 content'));
            RequestJson.Add('storageCode', StorageCode);
            RequestJson.Add('path', 'X362.txt');
            RequestJson.Add('fileName', 'X362.txt');
            MessageType := MessageType::"Storage.Attachment.CreateLinked";
        end else begin
            UploadId := BeginUpload(false);
            AppendUpload(UploadId, 1, 'X362 content');
            RequestJson.Add('uploadId', Format(UploadId, 0, 4));
            RequestJson.Add('target', 'IncomingDocument');
            MessageType := MessageType::"Storage.Upload.CommitToRecord";
        end;
        BeforeDocuments := IncomingDocument.Count();
        BeforeAttachments := Attachment.Count();
        BeforeLinks := Link.Count();
        LowerStorageActor();
        LowerPermissions.AddPermissionSet('Storage314 NoSet ori');
        LibraryAssert.IsFalse(Vendor.ReadPermission(), 'The actor has no Vendor read permission.');
        ResponseJson := DispatchVendor362(MessageType, RequestJson);
        AssertStructuredError(ResponseJson, 'PermissionDenied');
        if GlobalLanguage() = 1039 then
            LibraryAssert.IsTrue(ReadText(ResponseJson, 'nextStep').StartsWith('Biddu kerfisstjóra'), 'Permission next step is Icelandic.')
        else
            LibraryAssert.IsTrue(ReadText(ResponseJson, 'nextStep').StartsWith('Ask an administrator'), 'Permission next step is English.');
        LibraryAssert.AreEqual('vendorNo', ReadText(ResponseJson, 'parameter'), 'Vendor denial names its parameter.');
        LibraryAssert.AreEqual('X362-NOT-FOUND', ReadText(ResponseJson, 'received'), 'Vendor denial preserves input.');
        Observe();
        LibraryAssert.AreEqual(BeforeDocuments, IncomingDocument.Count(), 'Vendor denial creates no document.');
        LibraryAssert.AreEqual(BeforeAttachments, Attachment.Count(), 'Vendor denial creates no attachment.');
        LibraryAssert.AreEqual(BeforeLinks, Link.Count(), 'Vendor denial creates no link.');
        IncomingDocument.Get(EntryNo);
        LibraryAssert.AreEqual('', IncomingDocument."Vendor No.", 'Vendor denial changes no existing vendor.');
        if not Linked then
            AssertUploadRetained(UploadId, 'X362 content');
        if EmptyVendor then
            RequestJson.Replace('vendorNo', '')
        else
            RequestJson.Remove('vendorNo');
        LowerStorageActor();
        LowerPermissions.AddPermissionSet('Storage314 NoSet ori');
        LibraryAssert.IsFalse(Vendor.ReadPermission(), 'No-vendor call still has no Vendor read permission.');
        AssertSuccess(DispatchVendor362(MessageType, RequestJson));
        Observe();
        IncomingDocument.Get(EntryNo);
        IncomingDocument.Delete(true);
        if not Linked then begin
            Session.Get(UploadId);
            Session.Delete(true);
        end;
        StorageSetup.Get(StorageCode);
        StorageSetup.Delete(false);
    end;

    local procedure DispatchVendor362(MessageType: Enum "Message Type ori"; RequestJson: JsonObject): JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        TestConfirmation: Codeunit "Storage Test Confirmation ori";
    begin
        exit(TestConfirmation.Dispatch(Dispatcher, MessageType, RequestJson, GlobalLanguage(), false));
    end;

    local procedure Initialize()
    var
        StorageSetup: Record "Storage Setup ori";
        Customer: Record Customer;
        DocumentAttachment: Record "Document Attachment";
        AttachmentLink: Record "Storage Attachment Link ori";
        UploadSession: Record "Storage Upload Session ori";
        MockState: Codeunit "Storage Mock State";
    begin
        // Setup/observer phases restore the runner's original grants, never claim actor authority.
        LowerPermissions.StopLoggingNAVPermissions();
        MockState.Reset();
        // Each method owns fresh company-local keys; committed fixtures cannot leak into the next method.
        StorageCode := NewFixtureCode();
        CustomerNo := NewFixtureCode();
        DefinitionCode := NewFixtureCode();
        UploadSession.SetRange("File Name", 'X79-upload.txt');
        UploadSession.DeleteAll(true);
        DocumentAttachment.SetRange("Table ID", Database::Customer);
        DocumentAttachment.SetRange("No.", CustomerNo);
        DocumentAttachment.DeleteAll(false);
        AttachmentLink.SetRange("Storage Code", StorageCode);
        AttachmentLink.DeleteAll(false);
        if StorageSetup.Get(StorageCode) then
            StorageSetup.Delete(false);
        StorageSetup.Init();
        StorageSetup.Code := StorageCode;
        StorageSetup.Description := 'X79 original setup';
        StorageSetup."Storage Type" := StorageSetup."Storage Type"::"Test Mock";
        StorageSetup."Base Path" := 'X79-root';
        StorageSetup.Enabled := true;
        StorageSetup.Insert(false);
        if not Customer.Get(CustomerNo) then begin
            Customer.Init();
            Customer."No." := CustomerNo;
            Customer.Insert(false);
        end;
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
        LowerPermissions.AddPermissionSet(RoleId);
        LibraryAssert.IsTrue(LowerPermissions.HasChangedPermissions(), 'Permission enforcement must be active, never silently no-op.');
        LibraryAssert.IsFalse(Customer.WritePermission(), 'Canary detects inherited broad tabledata rights before dispatch.');
        // Actual Foundation role owns table/codeunit wildcard X. Test fixtures add none.
        AssertSuccess(Dispatch(MessageType::"Help.WhoAmI.Get", RequestJson));
    end;

    local procedure LowerStorageActor()
    begin
        LowerActor('BIFROST Attach ori');
    end;

    local procedure LowerNativeActor(AllowMutation: Boolean)
    begin
        LowerStorageActor();
        LowerPermissions.AddPermissionSet('Storage79 Target ori');
        if AllowMutation then
            LowerPermissions.AddPermissionSet('Storage79 Source ori');
    end;

    local procedure AddNativeBaseline()
    begin
        LowerPermissions.AddPermissionSet('Storage79 Source ori');
        LowerPermissions.AddPermissionSet('Storage79 Target ori');
    end;

    local procedure Observe()
    begin
        LowerPermissions.StopLoggingNAVPermissions();
    end;

    local procedure AssertReadOnlySetup()
    var
        StorageSetup: Record "Storage Setup ori";
    begin
        LibraryAssert.IsTrue(StorageSetup.ReadPermission(), 'Setup read remains granted.');
        LibraryAssert.IsFalse(StorageSetup.WritePermission(), 'Setup mutation must be absent before the attempt.');
    end;

    local procedure AssertSetupUnchangedAsActor()
    begin
        Observe();
        AssertSetupUnchanged();
    end;

    local procedure AssertSetupUnchanged()
    var
        StorageSetup: Record "Storage Setup ori";
    begin
        StorageSetup.ReadIsolation := IsolationLevel::ReadCommitted;
        StorageSetup.Get(StorageCode);
        LibraryAssert.AreEqual('X79 original setup', StorageSetup.Description, 'Description must remain unchanged.');
        LibraryAssert.AreEqual('X79-root', StorageSetup."Base Path", 'Base path must remain unchanged.');
        LibraryAssert.IsTrue(StorageSetup.Enabled, 'Enabled state must remain unchanged.');
        LibraryAssert.IsTrue(IsNullGuid(StorageSetup."File Account Id"), 'No file account may be selected by a refused call.');
    end;

    local procedure AssertPlatformPermissionError()
    begin
        // Platform permission errors follow the session language, including Icelandic.
        LibraryAssert.IsTrue(
            LowerCase(GetLastErrorText()).Contains('permission') or LowerCase(GetLastErrorText()).Contains('heimild'),
            'Failure must identify a genuine platform permission denial: ' + GetLastErrorText());
    end;

    local procedure Dispatch(MessageType: Enum "Message Type ori"; RequestJson: JsonObject) ResponseJson: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        TestConfirmation: Codeunit "Storage Test Confirmation ori";
    begin
        // Public dispatcher only. Do not insert or call internal Foundation argument objects.
        ResponseJson := TestConfirmation.Dispatch(Dispatcher, MessageType, RequestJson, 0, false);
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

    local procedure ReadInteger(JsonObjectValue: JsonObject; PropertyName: Text): Integer
    var
        PropertyToken: JsonToken;
    begin
        LibraryAssert.IsTrue(JsonObjectValue.Get(PropertyName, PropertyToken), 'Required response property is missing: ' + PropertyName);
        exit(PropertyToken.AsValue().AsInteger());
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

    local procedure MessageNames(MessageTypeName: Text) RequestedNames: JsonArray
    begin
        RequestedNames.Add(MessageTypeName);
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
        RequestJson.Add('fileName', 'X79-upload.txt');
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

    local procedure NativeRequest(UploadId: Guid) RequestJson: JsonObject
    begin
        RequestJson := UploadRequest(UploadId);
        RequestJson.Add('tableId', Database::Customer);
        RequestJson.Add('no', CustomerNo);
    end;

    local procedure CreateAttachmentRequest() RequestJson: JsonObject
    begin
        RequestJson.Add('tableId', Database::Customer);
        RequestJson.Add('no', CustomerNo);
        RequestJson.Add('fileName', 'X79-inline.txt');
        RequestJson.Add('contentBase64', Encode('X79 inline bytes'));
    end;

    local procedure StoredMockPath(RelativePath: Text): Text
    begin
        // The mock connector stores the connection base path in front of the relative address.
        exit('X79-root/' + RelativePath.TrimStart('/').TrimEnd('/'));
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

    local procedure AssertNativeAttachments(ExpectedCount: Integer)
    var
        DocumentAttachment: Record "Document Attachment";
        Customer: Record Customer;
    begin
        Customer.ReadIsolation := IsolationLevel::ReadCommitted;
        Customer.Get(CustomerNo);
        LibraryAssert.AreEqual(CustomerNo, Customer."No.", 'Refused writes preserve the source record.');
        DocumentAttachment.ReadIsolation := IsolationLevel::ReadCommitted;
        DocumentAttachment.SetRange("Table ID", Database::Customer);
        DocumentAttachment.SetRange("No.", CustomerNo);
        LibraryAssert.AreEqual(ExpectedCount, DocumentAttachment.Count(), 'Fresh readback verifies actual native target rows.');
    end;

    local procedure AssertAttachmentBytes(FileName: Text; ContentText: Text)
    var
        DocumentAttachment: Record "Document Attachment";
    begin
        DocumentAttachment.ReadIsolation := IsolationLevel::ReadCommitted;
        DocumentAttachment.SetRange("Table ID", Database::Customer);
        DocumentAttachment.SetRange("No.", CustomerNo);
        DocumentAttachment.SetRange("File Name", FileName);
        DocumentAttachment.FindFirst();
        AssertOpenAttachmentBytes(DocumentAttachment, ContentText);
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

    local procedure AssertDiscoveryDenial(RoleId: Code[20];
        OmittedTableId: Integer;
        UseEntry: Boolean)
    var
        EntryNo: Integer;
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        Initialize();
        EntryNo := SeedDataExchange();
        LowerActor(RoleId);
        AssertDiscoveryReads(OmittedTableId);
        if UseEntry then begin
            RequestJson.Add('entryNo', EntryNo);
            RequestJson.Add('includeFields', true);
            ResponseJson := Dispatch(MessageType::"DataExchange.Entry.Get", RequestJson);
        end else begin
            RequestJson.Add('code', DefinitionCode);
            ResponseJson := Dispatch(MessageType::"DataExchange.Definition.Get", RequestJson);
        end;
        Observe();
        AssertDataExchangeUnchanged(EntryNo);
        AssertStructuredError(ResponseJson, 'PermissionDenied');
    end;

    local procedure AssertDataExchangeWriteDenial(MessageType: Enum "Message Type ori"; UseExportDefinition: Boolean)
    var
        DataExchDef: Record "Data Exch. Def";
        MockState: Codeunit "Storage Mock State";
        EntryNo: Integer;
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
    begin
        Initialize();
        EntryNo := SeedDataExchange();
        if UseExportDefinition then begin
            DataExchDef.Get(DefinitionCode);
            DataExchDef.Type := DataExchDef.Type::"Generic Export";
            DataExchDef.Modify(false);
        end;
        MockState.PutFile('X79-input.txt', Encode('X79 import bytes'));
        LowerActor('BIFROST DataExch ori');
        LowerPermissions.AddPermissionSet('BIFROST Attach ori');
        AssertDiscoveryReads(0);
        RequestJson.Add('dataExchDefCode', DefinitionCode);
        case MessageType of
            MessageType::"DataExchange.Type.Set":
                begin
                    RequestJson.Add('code', DefinitionCode);
                    RequestJson.Add('description', 'X79 forbidden type modification');
                end;
            MessageType::"DataExchange.Import.Run":
                begin
                    RequestJson.Add('storageCode', StorageCode);
                    RequestJson.Add('path', 'X79-input.txt');
                end;
            MessageType::"DataExchange.Export.Run":
                begin
                    RequestJson.Add('fileName', 'X79-export.txt');
                    RequestJson.Add('tableId', Database::Customer);
                    RequestJson.Add('inline', true);
                end;
        end;
        ResponseJson := Dispatch(MessageType, RequestJson);
        Observe();
        AssertDataExchangeUnchanged(EntryNo);
        LibraryAssert.AreEqual(Encode('X79 import bytes'), MockState.GetFileContent('X79-input.txt'), 'Refused execution preserves the mock source bytes.');
        LibraryAssert.IsFalse(MockState.HasFile('X79-export.txt'), 'Refused execution creates no mock export file.');
        AssertStructuredError(ResponseJson, 'PermissionDenied');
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

    local procedure ImportFixtureEntry(ImportDefinitionCode: Code[20]): Integer
    var
        Fixture: Codeunit "DataExch Fixture ori";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        // Arrangement with the runner's grants; the actor under test only processes the entry.
        RequestJson.Add('dataExchDefCode', ImportDefinitionCode);
        RequestJson.Add('contentBase64', Fixture.Encode(Fixture.TwoLineCsv(false)));
        RequestJson.Add('fileName', 'X79-process.csv');
        ResponseJson := Dispatch(MessageType::"DataExchange.Import.Run", RequestJson);
        LibraryAssert.AreEqual('Success', ReadText(ResponseJson, 'status'), 'The arranged import must succeed.');
        exit(ReadInteger(Fixture.Data(ResponseJson), 'entryNo'));
    end;

    local procedure DefinitionImportRequest(NewCode: Code[20]) RequestJson: JsonObject
    var
        ExportRequestJson: JsonObject;
        ResponseJson: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        // The seeded definition's own XML, exported with the runner's grants, is a valid import payload.
        ExportRequestJson.Add('code', DefinitionCode);
        ExportRequestJson.Add('inline', true);
        ResponseJson := Dispatch(MessageType::"DataExchange.Definition.Export", ExportRequestJson);
        AssertSuccess(ResponseJson);
        RequestJson.Add('contentBase64', ReadText(ReadData(ResponseJson), 'contentBase64'));
        RequestJson.Add('newCode', NewCode);
    end;

    local procedure SeedPaymentJournal(var TemplateName: Code[10]; var BatchName: Code[10])
    var
        GenJournalTemplate: Record "Gen. Journal Template";
        GenJournalBatch: Record "Gen. Journal Batch";
        GenJournalLine: Record "Gen. Journal Line";
    begin
        TemplateName := NewJournalCode();
        BatchName := NewJournalCode();
        GenJournalTemplate.Init();
        GenJournalTemplate.Name := TemplateName;
        GenJournalTemplate.Type := GenJournalTemplate.Type::Payments;
        GenJournalTemplate.Insert(false);
        GenJournalBatch.Init();
        GenJournalBatch."Journal Template Name" := TemplateName;
        GenJournalBatch.Name := BatchName;
        GenJournalBatch.Insert(false);
        GenJournalLine.Init();
        GenJournalLine."Journal Template Name" := TemplateName;
        GenJournalLine."Journal Batch Name" := BatchName;
        GenJournalLine."Line No." := 10000;
        GenJournalLine.Description := 'X79 payment line';
        GenJournalLine.Insert(false);
    end;

    local procedure NewJournalCode(): Code[10]
    begin
        exit(CopyStr('X79' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, 10));
    end;

    local procedure CountDataExchEntries(): Integer
    var
        DataExch: Record "Data Exch.";
    begin
        DataExch.ReadIsolation := IsolationLevel::ReadCommitted;
        exit(DataExch.Count());
    end;

    local procedure CountTransferRegisters(): Integer
    var
        CreditTransferRegister: Record "Credit Transfer Register";
    begin
        CreditTransferRegister.ReadIsolation := IsolationLevel::ReadCommitted;
        exit(CreditTransferRegister.Count());
    end;

    local procedure ArrangeUpload(ContentText: Text) UploadId: Guid
    begin
        // The storage role opens and fills the session; the next lowering commits it before the attempt.
        LowerStorageActor();
        UploadId := BeginUpload(false);
        AppendUpload(UploadId, 1, ContentText);
        Observe();
    end;

    local procedure CommitToDataExchangeRequest(UploadId: Guid; ImportDefinitionCode: Code[20]) RequestJson: JsonObject
    begin
        RequestJson := UploadRequest(UploadId);
        RequestJson.Add('dataExchDefCode', ImportDefinitionCode);
    end;

    local procedure AssertUploadRetained(UploadId: Guid; ExpectedContent: Text)
    var
        UploadSession: Record "Storage Upload Session ori";
        UploadChunk: Record "Storage Upload Chunk ori";
        EntryLink: Record "DataExch Entry Link ori";
    begin
        UploadSession.ReadIsolation := IsolationLevel::ReadCommitted;
        UploadSession.Get(UploadId);
        LibraryAssert.AreEqual(UploadSession.Status::Open, UploadSession.Status, 'A refused commit keeps the session open.');
        LibraryAssert.AreEqual(1, UploadSession."Chunk Count", 'A refused commit keeps the chunk metadata.');
        UploadChunk.ReadIsolation := IsolationLevel::ReadCommitted;
        UploadChunk.Get(UploadId, 1);
        AssertChunkBytes(UploadChunk, ExpectedContent);
        EntryLink.ReadIsolation := IsolationLevel::ReadCommitted;
        EntryLink.SetRange("Upload Id", UploadId);
        LibraryAssert.IsTrue(EntryLink.IsEmpty(), 'A refused commit creates no entry marker.');
    end;
}
