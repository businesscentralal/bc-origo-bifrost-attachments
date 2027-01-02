namespace Origo.Bifrost.Attachments.Test;

using Microsoft.Foundation.Attachment;
using Microsoft.Sales.Customer;
using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.ExternalFileStorage;
using System.Text;

/// <summary>
/// #330: Delete, Copy, Move and Directory.Delete of something that does not exist give the same RecordNotFound answer as
/// Storage.File.Get. The product Mock connection is used because it writes inside the transaction, unlike the test mock.
/// </summary>
codeunit 96253 "Storage Mock Missing 330 ori"
{
    Subtype = Test;
    TestPermissions = Disabled;
    RequiredTestIsolation = Function;

    var
        LibraryAssert: Codeunit System.TestLibraries.Utilities."Library Assert";
        FilePathTok: Label 'Xdir/Xfile.txt', Locked = true;
        FolderPathTok: Label 'Xdir', Locked = true;
        MissingPathTok: Label '/Xnone/Xmissing.txt/', Locked = true;
        MockCodeTok: Label 'X330MOCK', Locked = true;
        SourcePathTok: Label 'Xsource.txt', Locked = true;
        TargetPathTok: Label 'Xtarget.txt', Locked = true;

    /// <summary>AC1, AC2: a missing path is answered like Storage.File.Get answers it, in English.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC1_MissingPath_English_SameAnswerAsFileGet()
    begin
        CheckMissingPath(1033, 'The storage file or folder "/Xnone/Xmissing.txt/" was not found.');
    end;

    /// <summary>AC1, AC2: a missing path is answered like Storage.File.Get answers it, in Icelandic.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC1_MissingPath_Icelandic_SameAnswerAsFileGet()
    begin
        CheckMissingPath(1039, 'Geymsluskráin eða mappan "/Xnone/Xmissing.txt/" fannst ekki.');
    end;

    /// <summary>AC1: a folder sent as a file, and a file sent as a folder, are also not found.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC1_OtherKindOfEntry_IsNotFound()
    var
        MessageType: Enum "Message Type ori";
        LanguageId: Integer;
    begin
        // [GIVEN] A folder with one file on a Mock connection.
        Initialize();
        PutFile(FilePathTok);
        foreach LanguageId in Languages() do begin
            // [WHEN] The path names the other kind of entry. [THEN] It is not found.
            AssertNotFound(MessageType::"Storage.File.Delete", PathRequest(FolderPathTok), 'path', FolderPathTok, LanguageId);
            AssertNotFound(MessageType::"Storage.File.Copy", TransferRequest(FolderPathTok, TargetPathTok), 'sourcePath', FolderPathTok, LanguageId);
            AssertNotFound(MessageType::"Storage.File.Move", TransferRequest(FolderPathTok, TargetPathTok), 'sourcePath', FolderPathTok, LanguageId);
            AssertNotFound(MessageType::"Storage.Directory.Delete", PathRequest(FilePathTok), 'path', FilePathTok, LanguageId);
        end;
        LibraryAssert.IsTrue(EntryExists("Message Type ori"::"Storage.File.Exists", FilePathTok), 'The file must be unchanged.');
        LibraryAssert.IsFalse(EntryExists("Message Type ori"::"Storage.File.Exists", TargetPathTok), 'A refused transfer must not write the target.');
        Cleanup();
    end;

    /// <summary>AC2: a refused move of a linked file whose content is gone leaves the attachment link as it was.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC2_MoveOfLostLinkedFile_LeavesLinkUnchanged()
    var
        MockEntry: Record "Storage Mock Entry ori";
        MessageType: Enum "Message Type ori";
        Response: JsonObject;
        AttachmentId: Guid;
    begin
        // [GIVEN] An attachment linked to a file that has disappeared from the storage.
        Initialize();
        PutFile(FilePathTok);
        Response := Execute(MessageType::"Storage.Attachment.CreateForRecord", RecordRequest(FilePathTok), 1033);
        AssertSuccess(Response);
        Evaluate(AttachmentId, DataText(Response, 'systemId'));
        MockEntry.Get(MockCodeTok, FilePathTok);
        MockEntry.Delete();
        Commit();
        // [WHEN] The file is moved. [THEN] It is not found and the link still names the old path.
        AssertNotFound(MessageType::"Storage.File.Move", TransferRequest(FilePathTok, TargetPathTok), 'sourcePath', FilePathTok, 1033);
        AssertLinkPath(AttachmentId, FilePathTok);
        AssertNotFound(MessageType::"Storage.File.Move", TransferRequest(FilePathTok, TargetPathTok), 'sourcePath', FilePathTok, 1039);
        AssertLinkPath(AttachmentId, FilePathTok);
        Cleanup();
    end;

    /// <summary>AC3: the same calls succeed when the entry exists, for a user with only the permission sets of the app and the API.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC3_ExistingPath_SucceedsWithAppPermissionSets()
    var
        Customer: Record Customer;
        LowerPermissions: Codeunit "Library - Lower Permissions";
        MessageType: Enum "Message Type ori";
        CanWriteCustomer: Boolean;
        CopyResponse: JsonObject;
        DeleteResponse: JsonObject;
        FolderResponse: JsonObject;
        MissingResponse: JsonObject;
        MoveResponse: JsonObject;
    begin
        // [GIVEN] A file, an empty folder and a user without other rights.
        Initialize();
        PutFile(SourcePathTok);
        AssertSuccess(Execute(MessageType::"Storage.Directory.Create", PathRequest(FolderPathTok), 1033));
        LowerPermissions.StartLoggingNAVPermissions();
        LowerPermissions.SetExactPermissionSet('Storage Iface ori');
        CanWriteCustomer := Customer.WritePermission();
        // [WHEN] The user copies, moves and deletes them, and then deletes a file that is gone.
        CopyResponse := Execute(MessageType::"Storage.File.Copy", TransferRequest(SourcePathTok, 'Xcopy.txt'), 1033);
        MoveResponse := Execute(MessageType::"Storage.File.Move", TransferRequest('Xcopy.txt', TargetPathTok), 1033);
        DeleteResponse := Execute(MessageType::"Storage.File.Delete", PathRequest(SourcePathTok), 1033);
        MissingResponse := Execute(MessageType::"Storage.File.Delete", PathRequest(SourcePathTok), 1033);
        FolderResponse := Execute(MessageType::"Storage.Directory.Delete", PathRequest(FolderPathTok), 1033);
        LowerPermissions.SetOutsideO365Scope();
        LowerPermissions.StopLoggingNAVPermissions();
        // [THEN] The valid calls succeed and change the storage; the last file call is not found.
        LibraryAssert.IsFalse(CanWriteCustomer, 'The user of this test must not have broad rights.');
        AssertSuccess(CopyResponse);
        AssertSuccess(MoveResponse);
        AssertSuccess(DeleteResponse);
        AssertSuccess(FolderResponse);
        LibraryAssert.AreEqual('RecordNotFound', ReadText(MissingResponse, 'code'), 'A deleted file is no longer found.');
        LibraryAssert.IsTrue(EntryExists(MessageType::"Storage.File.Exists", TargetPathTok), 'The moved file must be at the target.');
        LibraryAssert.IsFalse(EntryExists(MessageType::"Storage.File.Exists", SourcePathTok), 'The deleted file must be gone.');
        LibraryAssert.IsFalse(EntryExists(MessageType::"Storage.File.Exists", 'Xcopy.txt'), 'The moved file must be gone from the old path.');
        LibraryAssert.IsFalse(EntryExists(MessageType::"Storage.Directory.Exists", FolderPathTok), 'The deleted folder must be gone.');
        Cleanup();
    end;

    /// <summary>AC3: refusals and failures with another reason do not become RecordNotFound.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC3_OtherReasons_KeepTheirAnswer()
    var
        MessageType: Enum "Message Type ori";
        LanguageId: Integer;
        TooLongPath: Text;
    begin
        // [GIVEN] A folder that is not empty, and a path that is longer than the Mock storage can hold.
        Initialize();
        PutFile(FilePathTok);
        PutFile(SourcePathTok);
        TooLongPath := PadStr('X', 251, 'x');
        foreach LanguageId in Languages() do begin
            // [WHEN] The calls run. [THEN] Each keeps its own answer.
            AssertCode(MessageType::"Storage.Directory.Delete", PathRequest(FolderPathTok), 'PreconditionFailed', LanguageId);
            AssertCode(MessageType::"Storage.File.Copy", TransferRequest('Xmissing.txt', SourcePathTok), 'PreconditionFailed', LanguageId);
            AssertCode(MessageType::"Storage.File.Move", TransferRequest('Xmissing.txt', SourcePathTok), 'PreconditionFailed', LanguageId);
            AssertRaised(MessageType::"Storage.File.Delete", PathRequest(TooLongPath), TooLongError(LanguageId), LanguageId);
            AssertRaised(MessageType::"Storage.File.Copy", TransferRequest(TooLongPath, TargetPathTok), TooLongError(LanguageId), LanguageId);
            AssertRaised(MessageType::"Storage.File.Move", TransferRequest(TooLongPath, TargetPathTok), TooLongError(LanguageId), LanguageId);
            AssertCode(MessageType::"Storage.Directory.Delete", PathRequest(TooLongPath), 'BusinessCentralError', LanguageId);
        end;
        LibraryAssert.IsTrue(EntryExists(MessageType::"Storage.File.Exists", FilePathTok), 'The file in the folder must be unchanged.');
        LibraryAssert.IsFalse(EntryExists(MessageType::"Storage.File.Exists", TargetPathTok), 'A failed transfer must not write the target.');
        Cleanup();
    end;

    /// <summary>AC1, AC3: Move on External File Storage answers a missing source, and a failed check leaves the outcome to the move.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC1_ExternalMove_MissingSourceAndFailedCheck()
    var
        PlatformFake: Codeunit "Storage Platform Fake ori";
        MockState: Codeunit "Storage Mock State";
        MessageType: Enum "Message Type ori";
        WriteCalls: Integer;
        LanguageId: Integer;
    begin
        // [GIVEN] An External File Storage connection on the in-memory platform connector.
        Initialize();
        UseExternalFileStorage();
        WriteCalls := MockState.GetWriteCalls();
        // [WHEN] The source is missing. [THEN] It is not found and the connector is not asked to move.
        foreach LanguageId in Languages() do
            AssertNotFound(MessageType::"Storage.File.Move", TransferRequest(MissingPathTok, TargetPathTok), 'sourcePath', MissingPathTok, LanguageId);
        LibraryAssert.AreEqual(WriteCalls, MockState.GetWriteCalls(), 'A missing source must not reach the move of the connector.');
        // [WHEN] The check of the source fails. [THEN] The connector decides: missing stays an error, existing is moved.
        PlatformFake.SetFailExistencePath(SourcePathTok);
        AssertRaised(MessageType::"Storage.File.Move", TransferRequest(SourcePathTok, TargetPathTok), 'Response Code: 404', 1033);
        PlatformFake.SetFailExistencePath('');
        PutFile(SourcePathTok);
        PlatformFake.SetFailExistencePath(SourcePathTok);
        AssertSuccess(Execute(MessageType::"Storage.File.Move", TransferRequest(SourcePathTok, TargetPathTok), 1033));
        PlatformFake.SetFailExistencePath('');
        LibraryAssert.IsTrue(EntryExists(MessageType::"Storage.File.Exists", TargetPathTok), 'The file must be at the target.');
        LibraryAssert.IsFalse(EntryExists(MessageType::"Storage.File.Exists", SourcePathTok), 'The file must be gone from the source.');
        Cleanup();
    end;

    /// <summary>AC4: the help of Move lists RecordNotFound, does not promise a translated provider error, and explains the source.</summary>
    [Test]
    procedure AC4_MoveHelp_ListsRecordNotFound()
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
        Guide: Codeunit "Storage Contract Guide ori";
        MoveErrors: Text;
        CopyErrors: Text;
        Notes: Text;
        LanguageId: Integer;
        PriorLanguage: Integer;
    begin
        PriorLanguage := GlobalLanguage();
        foreach LanguageId in Languages() do begin
            // [WHEN] The chapters are read. [THEN] They are in English and name the missing source.
            GlobalLanguage(LanguageId);
            ContractParts.GetErrors('Storage.File.Move').WriteTo(MoveErrors);
            ContractParts.GetErrors('Storage.File.Copy').WriteTo(CopyErrors);
            LibraryAssert.IsTrue(MoveErrors.Contains('A missing storage file or folder returns RecordNotFound on path or sourcePath'), 'Move must list the missing source.');
            LibraryAssert.IsTrue(CopyErrors.Contains('Other storage provider failures return BusinessCentralError'), 'Copy keeps the provider entry.');
            LibraryAssert.IsFalse(MoveErrors.Contains('Other storage provider failures return BusinessCentralError'), 'Move must not promise a translated provider error.');
            LibraryAssert.IsTrue(Guide.GetNotes('Storage.File.Move', Notes), 'Move must have notes.');
            LibraryAssert.IsTrue(Notes.Contains('A source that does not exist is answered RecordNotFound on `sourcePath`.'), 'The notes must explain a missing source.');
        end;
        GlobalLanguage(PriorLanguage);
    end;

    /// <summary>#359 AC1/AC2: missing stored content is actionable and creates no attachment, link or capture detail.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure CreateForRecord359_MissingPath_NoWrites()
    var
        Request: JsonObject;
        LanguageId: Integer;
    begin
        foreach LanguageId in Languages() do begin
            Initialize();
            Request := RecordRequest(MissingPathTok);
            Request.Add('kind', 'photo');
            Request.Add('caption', 'X359 capture');
            AssertCreateRefusalWithoutWrites(Request, 'RecordNotFound', LanguageId);
            AssertNotFound("Message Type ori"::"Storage.Attachment.CreateForRecord", Request, 'path', MissingPathTok, LanguageId);
            Cleanup();
        end;
    end;

    /// <summary>#359 AC1/AC2: the production adapter uses the same missing-file answer through the platform fake.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure CreateForRecord359_ExternalMissingPath()
    var
        Request: JsonObject;
        LanguageId: Integer;
    begin
        foreach LanguageId in Languages() do begin
            Initialize();
            UseExternalFileStorage();
            Request := RecordRequest(MissingPathTok);
            AssertCreateRefusalWithoutWrites(Request, 'RecordNotFound', LanguageId);
            AssertNotFound("Message Type ori"::"Storage.Attachment.CreateForRecord", Request, 'path', MissingPathTok, LanguageId);
            Cleanup();
        end;
    end;

    /// <summary>#359 clarification 2: read failure with an existing file or a failed existence probe stays a safe provider failure.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure CreateForRecord359_ExternalProviderFailures()
    var
        StorageSetup: Record "Storage Setup ori";
        MockState: Codeunit "Storage Mock State";
        PlatformFake: Codeunit "Storage Platform Fake ori";
        Request: JsonObject;
        Reference: JsonObject;
        Actual: JsonObject;
        PropertyName: Text;
        LanguageId: Integer;
        ProbeMode: Integer;
    begin
        foreach LanguageId in Languages() do
            for ProbeMode := 0 to 1 do begin
                Initialize();
                UseExternalFileStorage();
                // Invalid stored bytes make the read fail while FileExists still succeeds.
                StorageSetup.Get(MockCodeTok);
                MockState.PutFile(Format(StorageSetup."File Account Id", 0, 4) + '/Xbroken.txt', 'not base64!');
                PlatformFake.SetFailExistenceCheck(ProbeMode = 1);
                Request := RecordRequest('Xbroken.txt');
                Reference := Execute("Message Type ori"::"Storage.File.Get", PathRequest('Xbroken.txt'), LanguageId);
                LibraryAssert.AreEqual('BusinessCentralError', ReadText(Reference, 'code'), 'The reference must be a provider failure.');
                AssertCreateRefusalWithoutWrites(Request, 'BusinessCentralError', LanguageId);
                Actual := Execute("Message Type ori"::"Storage.Attachment.CreateForRecord", Request, LanguageId);
                foreach PropertyName in ComparedProperties() do
                    if PropertyName <> 'expected' then
                        LibraryAssert.AreEqual(ReadText(Reference, PropertyName), ReadText(Actual, PropertyName), PropertyName + ' must match File.Get.');
                LibraryAssert.AreEqual(Reference.Contains('expected'), Actual.Contains('expected'), 'The empty expected value is omitted consistently.');
                LibraryAssert.AreEqual(ReadText(Reference, 'error'), ReadText(Actual, 'error'), 'The provider error must be translated and safe.');
                LibraryAssert.AreEqual('Xbroken.txt', ReadText(Actual, 'received'), 'The caller path is retained.');
                Cleanup();
            end;
    end;

    /// <summary>#359 clarification 3: an existing zero-byte file keeps the previous refusal for both attachment types.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure CreateForRecord359_EmptyFile_Unchanged()
    var
        StorageSetup: Record "Storage Setup ori";
        MockState: Codeunit "Storage Mock State";
        Request: JsonObject;
        Reference: JsonObject;
        Actual: JsonObject;
        PropertyName: Text;
        LanguageId: Integer;
    begin
        foreach LanguageId in Languages() do begin
            Initialize();
            StorageSetup.Get(MockCodeTok);
            StorageSetup."Storage Type" := StorageSetup."Storage Type"::"Test Mock";
            StorageSetup.Modify();
            MockState.PutFile('Xempty.txt', '');
            Request := RecordRequest('Xempty.txt');
            AssertCreateRefusalWithoutWrites(Request, 'RecordNotFound', LanguageId);
            Actual := Execute("Message Type ori"::"Storage.Attachment.CreateForRecord", Request, LanguageId);
            Request := PathRequest('Xempty.txt');
            Request.Add('fileName', 'Xempty.txt');
            Reference := Execute("Message Type ori"::"Storage.Attachment.CreateLinked", Request, LanguageId);
            foreach PropertyName in ComparedProperties() do
                if PropertyName <> 'expected' then
                    LibraryAssert.AreEqual(ReadText(Reference, PropertyName), ReadText(Actual, PropertyName), 'Empty file: ' + PropertyName);
            LibraryAssert.AreEqual(ReadText(Reference, 'error'), ReadText(Actual, 'error'), 'The empty-file answer stays identical to CreateLinked.');
            LibraryAssert.IsFalse(ReadText(Actual, 'error').Contains('storage file or folder'), 'The missing-path wording must not replace the empty-file wording.');
            Cleanup();
        end;
    end;

    /// <summary>#359 AC3: linked and orphan refusals precede the read, while validation precedes both.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure CreateForRecord359_ExistingFileAndRefusalOrder()
    var
        Link: Record "Storage Attachment Link ori";
        StorageSetup: Record "Storage Setup ori";
        MockState: Codeunit "Storage Mock State";
        Request: JsonObject;
        Response: JsonObject;
        LinkedResponse: JsonObject;
        AttachmentId: Guid;
        LanguageId: Integer;
    begin
        foreach LanguageId in Languages() do begin
            Initialize();
            UseExternalFileStorage();
            StorageSetup.Get(MockCodeTok);
            MockState.PutFile(Format(StorageSetup."File Account Id", 0, 4) + '/Xstored.txt', 'eA==');
            Request := RecordRequest('Xstored.txt');
            Response := Execute("Message Type ori"::"Storage.Attachment.CreateForRecord", Request, LanguageId);
            AssertSuccess(Response);
            Evaluate(AttachmentId, DataText(Response, 'systemId'));
            AssertLinkPath(AttachmentId, 'Xstored.txt');
            LinkedResponse := Execute("Message Type ori"::"Storage.Attachment.CreateForRecord", Request, LanguageId);
            LibraryAssert.AreEqual('PreconditionFailed', ReadText(LinkedResponse, 'code'), 'An already linked file is refused.');
            MockState.Reset();
            Response := Execute("Message Type ori"::"Storage.Attachment.CreateForRecord", Request, LanguageId);
            LibraryAssert.AreEqual(ReadText(LinkedResponse, 'error'), ReadText(Response, 'error'), 'The linked refusal precedes a read of the missing file.');
            Request.Replace('tableId', 'Customer');
            Response := Execute("Message Type ori"::"Storage.Attachment.CreateForRecord", Request, LanguageId);
            LibraryAssert.AreEqual('Error', ReadText(Response, 'status'), 'A malformed table id is refused.');
            LibraryAssert.AreEqual('InvalidParameterFormat', ReadText(Response, 'code'), 'Table id validation precedes the linked-file refusal.');
            LibraryAssert.AreEqual('tableId', ReadText(Response, 'parameter'), 'The validation refusal names the malformed table id.');
            Request.Replace('tableId', Database::Customer);
            Link.Get(Database::"Document Attachment", AttachmentId);
            Link."Storage Code" := 'X359GONE';
            Link.Modify();
            AssertCreateRefusalWithoutWrites(Request, 'PreconditionFailed', LanguageId);
            Link."Storage Code" := MockCodeTok;
            Link.Modify();
            Cleanup();
        end;
    end;

    /// <summary>#359 AC4: dispatcher help lists the same English missing-path and provider-failure entries as CreateLinked.</summary>
    [Test]
    procedure CreateForRecord359_HelpEntries_EnglishInBothLocales()
    var
        Dispatcher: Codeunit "Dispatcher ori";
        TestConfirmation: Codeunit "Storage Test Confirmation ori";
        Request: JsonObject;
        Response: JsonObject;
        Names: JsonArray;
        Chapters: JsonArray;
        Token: JsonToken;
        Rows: JsonArray;
        Entry: JsonToken;
        ReferenceEntries: JsonArray;
        ActualEntries: JsonArray;
        ReferenceText: Text;
        ActualText: Text;
        LanguageId: Integer;
        Matched: Integer;
    begin
        Names.Add('Storage.Attachment.CreateLinked');
        Names.Add('Storage.Attachment.CreateForRecord');
        Chapters.Add('errors');
        Request.Add('messageTypes', Names);
        Request.Add('chapters', Chapters);
        foreach LanguageId in Languages() do begin
            Response := TestConfirmation.Dispatch(Dispatcher, "Message Type ori"::"Help.Implementation.Get", Request, LanguageId, false);
            AssertSuccess(Response);
            Response.Get('result', Token);
            Rows := Token.AsArray();
            Rows.Get(0, Token);
            Token.AsObject().Get('errors', Token);
            ReferenceEntries := Token.AsArray();
            Rows.Get(1, Token);
            Token.AsObject().Get('errors', Token);
            ActualEntries := Token.AsArray();
            ActualEntries.WriteTo(ActualText);
            Matched := 0;
            foreach Entry in ReferenceEntries do begin
                Entry.WriteTo(ReferenceText);
                if ReferenceText.Contains('A missing storage file or folder returns RecordNotFound') or ReferenceText.Contains('Other storage provider failures return BusinessCentralError') then begin
                    LibraryAssert.IsTrue(ActualText.Contains(ReferenceText), 'CreateForRecord must list the identical English entry: ' + ReferenceText);
                    Matched += 1;
                end;
            end;
            LibraryAssert.AreEqual(2, Matched, 'Both English reference entries must be checked.');
        end;
    end;

    local procedure AssertCreateRefusalWithoutWrites(Request: JsonObject; ExpectedCode: Text; LanguageId: Integer)
    var
        Attachment: Record "Document Attachment";
        Link: Record "Storage Attachment Link ori";
        Meta: Record "Storage Attach. Meta ori";
        AttachmentCount: Integer;
        LinkCount: Integer;
        MetaCount: Integer;
    begin
        AttachmentCount := Attachment.Count();
        LinkCount := Link.Count();
        MetaCount := Meta.Count();
        AssertCode("Message Type ori"::"Storage.Attachment.CreateForRecord", Request, ExpectedCode, LanguageId);
        LibraryAssert.AreEqual(AttachmentCount, Attachment.Count(), 'A refusal must not create a Document Attachment.');
        LibraryAssert.AreEqual(LinkCount, Link.Count(), 'A refusal must not create a storage link.');
        LibraryAssert.AreEqual(MetaCount, Meta.Count(), 'A refusal must not create capture details.');
    end;

    local procedure CheckMissingPath(LanguageId: Integer; ExpectedError: Text)
    var
        MessageType: Enum "Message Type ori";
    begin
        // [GIVEN] A Mock connection that does not hold the path.
        Initialize();
        // [WHEN] Each type gets the path. [THEN] The answer is the one Storage.File.Get gives.
        LibraryAssert.AreEqual(ExpectedError, ReadText(Execute(MessageType::"Storage.File.Get", PathRequest(MissingPathTok), LanguageId), 'error'), 'The reference answer must be translated.');
        AssertNotFound(MessageType::"Storage.File.Delete", PathRequest(MissingPathTok), 'path', MissingPathTok, LanguageId);
        AssertNotFound(MessageType::"Storage.File.Copy", TransferRequest(MissingPathTok, TargetPathTok), 'sourcePath', MissingPathTok, LanguageId);
        AssertNotFound(MessageType::"Storage.File.Move", TransferRequest(MissingPathTok, TargetPathTok), 'sourcePath', MissingPathTok, LanguageId);
        AssertNotFound(MessageType::"Storage.Directory.Delete", PathRequest(MissingPathTok), 'path', MissingPathTok, LanguageId);
        LibraryAssert.IsFalse(EntryExists(MessageType::"Storage.File.Exists", TargetPathTok), 'A refused transfer must not write the target.');
        Cleanup();
    end;

    local procedure AssertNotFound(MessageType: Enum "Message Type ori"; Request: JsonObject; ParameterName: Text; Path: Text; LanguageId: Integer)
    var
        Actual: JsonObject;
        Reference: JsonObject;
        PropertyName: Text;
    begin
        // A path that never exists gives the reference texts; only the path in them differs.
        Reference := Execute(Enum::"Message Type ori"::"Storage.File.Get", PathRequest('Xreference'), LanguageId);
        Actual := Execute(MessageType, Request, LanguageId);
        LibraryAssert.AreEqual('Error', ReadText(Actual, 'status'), Format(MessageType) + ' must be refused.');
        LibraryAssert.AreEqual('RecordNotFound', ReadText(Actual, 'code'), Format(MessageType) + ': ' + ReadText(Actual, 'error'));
        LibraryAssert.AreEqual(ParameterName, ReadText(Actual, 'parameter'), Format(MessageType) + ' must name the parameter.');
        LibraryAssert.AreEqual(Path, ReadText(Actual, 'received'), Format(MessageType) + ' must return the path as it was sent.');
        LibraryAssert.AreEqual(ReadText(Reference, 'error').Replace('Xreference', Path), ReadText(Actual, 'error'), Format(MessageType) + ' must use the text of Storage.File.Get.');
        foreach PropertyName in ComparedProperties() do
            LibraryAssert.AreEqual(ReadText(Reference, PropertyName), ReadText(Actual, PropertyName), Format(MessageType) + ' must give the same ' + PropertyName + ' as Storage.File.Get.');
    end;

    local procedure ComparedProperties() Result: List of [Text]
    begin
        Result.Add('code');
        Result.Add('expected');
        Result.Add('nextStep');
    end;

    local procedure AssertCode(MessageType: Enum "Message Type ori"; Request: JsonObject; ExpectedCode: Text; LanguageId: Integer)
    var
        Response: JsonObject;
    begin
        Response := Execute(MessageType, Request, LanguageId);
        LibraryAssert.AreEqual('Error', ReadText(Response, 'status'), Format(MessageType) + ' must be refused.');
        LibraryAssert.AreEqual(ExpectedCode, ReadText(Response, 'code'), Format(MessageType) + ': ' + ReadText(Response, 'error'));
    end;

    /// <summary>A connector error during the operation is raised to the caller, so that the whole call rolls back.</summary>
    local procedure AssertRaised(MessageType: Enum "Message Type ori"; Request: JsonObject; ExpectedError: Text; LanguageId: Integer)
    begin
        Commit();
        asserterror Execute(MessageType, Request, LanguageId);
        LibraryAssert.IsTrue(GetLastErrorText().Contains(ExpectedError), Format(MessageType) + ' must raise the connector error: ' + GetLastErrorText());
        ClearLastError();
    end;

    local procedure TooLongError(LanguageId: Integer): Text
    begin
        if LanguageId = 1039 then
            exit('Slóð prófunargeymslu er ógild eða lengri en 250 stafir.');
        exit('The Mock storage path is invalid or longer than 250 characters.');
    end;

    local procedure AssertSuccess(Response: JsonObject)
    var
        ResponseText: Text;
    begin
        Response.WriteTo(ResponseText);
        LibraryAssert.AreEqual('Success', ReadText(Response, 'status'), 'The call must succeed: ' + CopyStr(ResponseText, 1, 1000));
    end;

    local procedure AssertLinkPath(AttachmentId: Guid; ExpectedPath: Text)
    var
        Link: Record "Storage Attachment Link ori";
    begin
        LibraryAssert.IsTrue(Link.Get(Database::Microsoft.Foundation.Attachment."Document Attachment", AttachmentId), 'The link must still exist.');
        LibraryAssert.AreEqual(ExpectedPath, Link."Storage Path", 'The path of the link must be unchanged.');
    end;

    local procedure Initialize()
    var
        StorageSetup: Record "Storage Setup ori";
    begin
        Cleanup();
        StorageSetup.Code := MockCodeTok;
        StorageSetup."Storage Type" := StorageSetup."Storage Type"::Mock;
        StorageSetup.Enabled := true;
        StorageSetup.Insert();
        Commit();
    end;

    local procedure UseExternalFileStorage()
    var
        StorageSetup: Record "Storage Setup ori";
    begin
        StorageSetup.Get(MockCodeTok);
        StorageSetup."Storage Type" := StorageSetup."Storage Type"::"External File Storage";
        StorageSetup.Connector := Enum::"Ext. File Storage Connector"::"Interface Test ori";
        StorageSetup."File Account Id" := CreateGuid();
        StorageSetup.Modify();
        Commit();
    end;

    local procedure Cleanup()
    var
        Customer: Record Customer;
        MockEntry: Record "Storage Mock Entry ori";
        Fixture: Codeunit "DataExch Fixture ori";
        MockState: Codeunit "Storage Mock State";
        PlatformFake: Codeunit "Storage Platform Fake ori";
    begin
        Fixture.CleanupStorage(MockCodeTok);
        MockEntry.SetRange("Storage Code", MockCodeTok);
        MockEntry.DeleteAll();
        if Customer.Get(MockCodeTok) then
            Customer.Delete();
        MockState.Reset();
        PlatformFake.SetFailExistencePath('');
        PlatformFake.SetFailExistenceCheck(false);
        PlatformFake.SetFoldedPaths(false);
        Commit();
    end;

    local procedure Languages() Result: List of [Integer]
    begin
        Result.Add(1033);
        Result.Add(1039);
    end;

    local procedure PutFile(Path: Text)
    var
        Base64Convert: Codeunit "Base64 Convert";
        Request: JsonObject;
    begin
        Request := PathRequest(Path);
        Request.Add('contentBase64', Base64Convert.ToBase64('Xcontent'));
        AssertSuccess(Execute("Message Type ori"::"Storage.File.Create", Request, 1033));
    end;

    local procedure EntryExists(MessageType: Enum "Message Type ori"; Path: Text): Boolean
    var
        Response: JsonObject;
    begin
        Response := Execute(MessageType, PathRequest(Path), 1033);
        AssertSuccess(Response);
        exit(DataText(Response, 'exists') = 'true');
    end;

    local procedure PathRequest(Path: Text) Request: JsonObject
    begin
        Request.Add('storageCode', MockCodeTok);
        Request.Add('path', Path);
    end;

    local procedure TransferRequest(SourcePath: Text; TargetPath: Text) Request: JsonObject
    begin
        Request.Add('storageCode', MockCodeTok);
        Request.Add('sourcePath', SourcePath);
        Request.Add('targetPath', TargetPath);
    end;

    local procedure RecordRequest(Path: Text) Request: JsonObject
    var
        Customer: Record Customer;
    begin
        Customer."No." := MockCodeTok;
        Customer.Insert();
        Request := PathRequest(Path);
        Request.Add('fileName', 'Xfile.txt');
        Request.Add('tableId', Database::Customer);
        Request.Add('no', Customer."No.");
    end;

    local procedure Execute(MessageType: Enum "Message Type ori"; Request: JsonObject; LanguageId: Integer): JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        TestConfirmation: Codeunit "Storage Test Confirmation ori";
    begin
        exit(TestConfirmation.Dispatch(Dispatcher, MessageType, Request, LanguageId, true));
    end;

    local procedure ReadText(ValueObject: JsonObject; PropertyName: Text): Text
    var
        Token: JsonToken;
    begin
        LibraryAssert.IsTrue(ValueObject.Get(PropertyName, Token), 'Expected response property: ' + PropertyName);
        exit(Token.AsValue().AsText());
    end;

    local procedure DataText(Response: JsonObject; PropertyName: Text): Text
    var
        Token: JsonToken;
    begin
        LibraryAssert.IsTrue(Response.Get('data', Token), 'A success response must contain data.');
        exit(ReadText(Token.AsObject(), PropertyName));
    end;
}
