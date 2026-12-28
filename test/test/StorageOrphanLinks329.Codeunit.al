namespace Origo.Bifrost.Attachments.Test;

using Microsoft.Foundation.Attachment;
using Microsoft.Sales.Customer;
using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.Text;

/// <summary>
/// #329: a connection that attachments keep their content in cannot be deleted or renamed, and an attachment link whose
/// connection no longer exists does not stop file calls on other connections. The orphan links here are made by deleting
/// the connection without its trigger, because the delete itself is now refused.
/// </summary>
codeunit 96252 "Storage Orphan Links 329 ori"
{
    Subtype = Test;
    TestPermissions = Disabled;
    RequiredTestIsolation = Function;

    var
        LibraryAssert: Codeunit System.TestLibraries.Utilities."Library Assert";
        FilePathTok: Label 'Xdir/Xfile.txt', Locked = true;
        LinkedCodeTok: Label 'X329LINK', Locked = true;
        OtherCodeTok: Label 'X329OTHER', Locked = true;
        RenamedCodeTok: Label 'X329NEW', Locked = true;
        SourcePathTok: Label 'Xsource.txt', Locked = true;

    /// <summary>AC1, AC6: the delete is refused in English and Icelandic, with the number of attachments, and changes nothing.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC1_DeleteWithLinks_RefusedAndNothingChanged()
    var
        English: Text;
        Icelandic: Text;
    begin
        // [GIVEN] A Mock connection that holds the content of two attachments.
        Initialize();
        CreateMockSetup(LinkedCodeTok);
        CreateLinkedFile(LinkedCodeTok, FilePathTok);
        CreateLinkedFile(LinkedCodeTok, 'Xdir/Xsecond.txt');
        // [GIVEN] An attachment on another connection, which must not be counted.
        CreateMockSetup(OtherCodeTok);
        CreateLinkedFile(OtherCodeTok, 'Xdir/Xother.txt');
        // [WHEN] The connection is deleted.
        English := DeleteError(1033);
        Icelandic := DeleteError(1039);
        // [THEN] The message names the connection, the number of attachments and the way out, in the user's language.
        AssertInUseText(English, 2);
        AssertInUseText(Icelandic, 2);
        AssertInUseWording(English, 1033);
        AssertInUseWording(Icelandic, 1039);
        LibraryAssert.AreNotEqual(English, Icelandic, 'The message must be translated.');
        // [THEN] The connection, both links and the content are unchanged.
        AssertConnectionUnchanged(2);
        Cleanup();
    end;

    /// <summary>AC1: a disabled connection is protected too, and the message then also says to enable it.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC1_DeleteDisabledWithLinks_SaysEnableFirst()
    var
        StorageSetup: Record "Storage Setup ori";
        EnabledText: Text;
        DisabledText: Text;
        LanguageId: Integer;
    begin
        Initialize();
        CreateMockSetup(LinkedCodeTok);
        CreateLinkedFile(LinkedCodeTok, FilePathTok);
        foreach LanguageId in Languages() do begin
            SetEnabled(StorageSetup, true);
            EnabledText := DeleteError(LanguageId);
            SetEnabled(StorageSetup, false);
            DisabledText := DeleteError(LanguageId);
            AssertInUseText(DisabledText, 1);
            LibraryAssert.IsTrue(DisabledText.StartsWith(EnabledText + ' '), 'The disabled connection must give the same message with an addition: ' + DisabledText);
        end;
        SetEnabled(StorageSetup, true);
        AssertConnectionUnchanged(1);
        Cleanup();
    end;

    /// <summary>AC1: a user who has no right on the attachment links gets the same refusal, not a permission error.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC1_DeleteWithoutLinkRights_SameRefusal()
    var
        StorageSetup: Record "Storage Setup ori";
        Link: Record "Storage Attachment Link ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        CanReadLinks: Boolean;
        ErrorText: Text;
    begin
        Initialize();
        CreateMockSetup(LinkedCodeTok);
        CreateLinkedFile(LinkedCodeTok, FilePathTok);
        Commit();
        // [GIVEN] A user who may delete connections but has no right on the link table.
        LowerPermissions.StartLoggingNAVPermissions();
        LowerPermissions.SetExactPermissionSet('Att329 SetupOnly ori');
        CanReadLinks := Link.ReadPermission();
        // [WHEN] That user deletes the connection.
        StorageSetup.Get(LinkedCodeTok);
        asserterror StorageSetup.Delete(true);
        ErrorText := GetLastErrorText();
        LowerPermissions.SetOutsideO365Scope();
        LowerPermissions.StopLoggingNAVPermissions();
        // [THEN] The refusal counts the attachments.
        LibraryAssert.IsFalse(CanReadLinks, 'The user of this test must lack the right to read links.');
        AssertInUseText(ErrorText, 1);
        AssertConnectionUnchanged(1);
        Cleanup();
    end;

    /// <summary>AC2: when the last attachment is restored the connection and its Mock content can be deleted.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC2_DeleteAfterRestore_Succeeds()
    var
        Request: JsonObject;
        AttachmentId: Guid;
    begin
        Initialize();
        CreateMockSetup(LinkedCodeTok);
        AttachmentId := CreateLinkedFile(LinkedCodeTok, FilePathTok);
        Request.Add('target', 'DocumentAttachment');
        Request.Add('systemId', Format(AttachmentId, 0, 4));
        AssertSuccess(Execute(Enum::"Message Type ori"::"Storage.Attachment.Restore", Request, 1033));
        AssertDeleteSucceeds();
        DeleteAttachment(AttachmentId);
        Cleanup();
    end;

    /// <summary>AC2: when the last attachment is deleted the connection can be deleted.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC2_DeleteAfterAttachmentDeleted_Succeeds()
    begin
        Initialize();
        CreateMockSetup(LinkedCodeTok);
        DeleteAttachment(CreateLinkedFile(LinkedCodeTok, FilePathTok));
        AssertDeleteSucceeds();
        Cleanup();
    end;

    /// <summary>AC3: an orphan link does not stop file and folder calls on a Mock connection, not even on the same path.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC3_MockConnection_OrphanLinkIsSkipped()
    var
        Request: JsonObject;
        AttachmentId: Guid;
        LanguageId: Integer;
    begin
        // [GIVEN] A link whose connection is gone and another Mock connection.
        Initialize();
        CreateMockSetup(OtherCodeTok);
        AttachmentId := CreateOrphan(FilePathTok);
        foreach LanguageId in Languages() do begin
            // [WHEN] Every write is called on the other connection with the path of the orphan link.
            // [THEN] All succeed.
            AssertSuccess(Execute(Enum::"Message Type ori"::"Storage.File.Create", ContentRequest(OtherCodeTok, FilePathTok, 'first'), LanguageId));
            Request := ContentRequest(OtherCodeTok, FilePathTok, 'second');
            Request.Add('overwrite', true);
            AssertSuccess(Execute(Enum::"Message Type ori"::"Storage.File.Create", Request, LanguageId));
            AssertSuccess(Execute(Enum::"Message Type ori"::"Storage.File.Copy", TransferRequest(FilePathTok, 'Xcopy.txt'), LanguageId));
            AssertSuccess(Execute(Enum::"Message Type ori"::"Storage.File.Move", TransferRequest(FilePathTok, 'Xmoved.txt'), LanguageId));
            AssertSuccess(Execute(Enum::"Message Type ori"::"Storage.File.Move", TransferRequest('Xmoved.txt', FilePathTok), LanguageId));
            LibraryAssert.AreEqual('second', StoredText(OtherCodeTok, FilePathTok), 'The moved file must keep its content.');
            AssertSuccess(Execute(Enum::"Message Type ori"::"Storage.File.Delete", PathRequest(OtherCodeTok, FilePathTok), LanguageId));
            AssertSuccess(Execute(Enum::"Message Type ori"::"Storage.File.Delete", PathRequest(OtherCodeTok, 'Xcopy.txt'), LanguageId));
            AssertSuccess(Execute(Enum::"Message Type ori"::"Storage.Directory.Create", PathRequest(OtherCodeTok, 'Xempty'), LanguageId));
            AssertSuccess(Execute(Enum::"Message Type ori"::"Storage.Directory.Delete", PathRequest(OtherCodeTok, 'Xempty'), LanguageId));
        end;
        AssertLink(AttachmentId, LinkedCodeTok, FilePathTok);
        Cleanup();
    end;

    /// <summary>AC4, AC6: every change of a file that may hold the content of the orphan link is refused and changes nothing.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC4_ExternalConnection_PossibleMatchIsRefused()
    var
        MessageType: Enum "Message Type ori";
        Overwrite: JsonObject;
        AttachmentId: Guid;
        LanguageId: Integer;
    begin
        // [GIVEN] An orphan link and an external connection with a file that has the same path.
        Initialize();
        CreateExternalSetup(OtherCodeTok, '');
        PutFile(FilePathTok, 'original');
        PutFile(SourcePathTok, 'source');
        AttachmentId := CreateOrphan(FilePathTok);
        foreach LanguageId in Languages() do begin
            // [WHEN] The file is deleted, overwritten, moved, replaced or linked.
            // [THEN] Each call is refused on the parameter that holds the path.
            AssertOrphanRefusal(MessageType::"Storage.File.Delete", PathRequest(OtherCodeTok, FilePathTok), 'path', LanguageId);
            Overwrite := ContentRequest(OtherCodeTok, FilePathTok, 'replacement');
            Overwrite.Add('overwrite', true);
            AssertOrphanRefusal(MessageType::"Storage.File.Create", Overwrite, 'path', LanguageId);
            AssertOrphanRefusal(MessageType::"Storage.File.Move", TransferRequest(FilePathTok, 'Xmoved.txt'), 'sourcePath', LanguageId);
            AssertOrphanRefusal(MessageType::"Storage.Attachment.CreateLinked", LinkRequest(OtherCodeTok, FilePathTok), 'path', LanguageId);
            AssertOrphanRefusal(MessageType::"Storage.Attachment.CreateForRecord", RecordRequest(OtherCodeTok, FilePathTok), 'path', LanguageId);
        end;
        // [THEN] The files and the link are unchanged, and the file can still be read and copied.
        LibraryAssert.AreEqual('original', StoredText(OtherCodeTok, FilePathTok), 'The protected file must be unchanged.');
        LibraryAssert.IsFalse(HasFile('Xmoved.txt'), 'A refused move must not write the target.');
        AssertLink(AttachmentId, LinkedCodeTok, FilePathTok);
        AssertSuccess(Execute(MessageType::"Storage.File.Copy", TransferRequest(FilePathTok, 'Xcopy.txt'), 1033));
        Cleanup();
    end;

    /// <summary>AC4: a copy or move onto the possible path of the orphan link is refused on targetPath, also when no file is there.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC4_ExternalConnection_TransferTargetIsRefused()
    var
        MessageType: Enum "Message Type ori";
        AttachmentId: Guid;
        LanguageId: Integer;
    begin
        Initialize();
        CreateExternalSetup(OtherCodeTok, '');
        PutFile(SourcePathTok, 'source');
        AttachmentId := CreateOrphan(FilePathTok);
        foreach LanguageId in Languages() do begin
            AssertOrphanRefusal(MessageType::"Storage.File.Copy", TransferRequest(SourcePathTok, FilePathTok), 'targetPath', LanguageId);
            AssertOrphanRefusal(MessageType::"Storage.File.Move", TransferRequest(SourcePathTok, FilePathTok), 'targetPath', LanguageId);
        end;
        LibraryAssert.AreEqual('source', StoredText(OtherCodeTok, SourcePathTok), 'A refused transfer must keep the source.');
        LibraryAssert.IsFalse(HasFile(FilePathTok), 'A refused transfer must not write the target.');
        AssertLink(AttachmentId, LinkedCodeTok, FilePathTok);
        Cleanup();
    end;

    /// <summary>AC4: only a full path that equals the link path or ends with a slash and the link path is protected.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC4_ExternalConnection_PathRule()
    var
        AttachmentMgt: Codeunit "Storage Attachment Mgt ori";
    begin
        Initialize();
        CreateExternalSetup(OtherCodeTok, '');
        CreateOrphan(FilePathTok);
        LibraryAssert.IsTrue(AttachmentMgt.IsStorageFileLinked(OtherCodeTok, FilePathTok), 'The same path is protected.');
        LibraryAssert.IsTrue(AttachmentMgt.IsStorageFileLinked(OtherCodeTok, '/' + FilePathTok + '/'), 'Outer slashes do not change the path.');
        LibraryAssert.IsTrue(AttachmentMgt.IsStorageFileLinked(OtherCodeTok, 'archive/' + FilePathTok), 'The deleted connection can have had the base path archive.');
        LibraryAssert.IsFalse(AttachmentMgt.IsStorageFileLinked(OtherCodeTok, 'archive' + FilePathTok), 'A longer folder name is another file.');
        LibraryAssert.IsFalse(AttachmentMgt.IsStorageFileLinked(OtherCodeTok, 'Xfile.txt'), 'A shorter path is another file.');
        LibraryAssert.IsFalse(AttachmentMgt.IsStorageFileLinked(OtherCodeTok, 'Xdir/XFILE.txt'), 'The comparison is case-sensitive.');
        LibraryAssert.IsFalse(AttachmentMgt.IsStorageFileLinked(OtherCodeTok, FilePathTok + '/more.txt'), 'A file below the path is another file.');
        LibraryAssert.IsFalse(AttachmentMgt.IsStorageDirectoryLinked(OtherCodeTok, 'Xdir'), 'A folder delete skips orphan links; it deletes empty folders only.');
        // The base path of the called connection is part of the full path.
        CreateExternalSetup(OtherCodeTok, 'Xdir');
        LibraryAssert.IsTrue(AttachmentMgt.IsStorageFileLinked(OtherCodeTok, 'Xfile.txt'), 'The base path completes the path of the link.');
        LibraryAssert.IsFalse(AttachmentMgt.IsStorageFileLinked(OtherCodeTok, 'Xother.txt'), 'Another file in the same folder is not protected.');
        Cleanup();
    end;

    /// <summary>AC4: writes to other paths on an external connection succeed, and an empty folder can be deleted.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC4_ExternalConnection_OtherPathIsSkipped()
    var
        MessageType: Enum "Message Type ori";
        AttachmentId: Guid;
    begin
        Initialize();
        CreateExternalSetup(OtherCodeTok, '');
        AttachmentId := CreateOrphan(FilePathTok);
        AssertSuccess(Execute(MessageType::"Storage.File.Create", ContentRequest(OtherCodeTok, SourcePathTok, 'source'), 1033));
        AssertSuccess(Execute(MessageType::"Storage.File.Copy", TransferRequest(SourcePathTok, 'Xcopy.txt'), 1033));
        AssertSuccess(Execute(MessageType::"Storage.File.Move", TransferRequest(SourcePathTok, 'Xmoved.txt'), 1033));
        AssertSuccess(Execute(MessageType::"Storage.File.Delete", PathRequest(OtherCodeTok, 'Xmoved.txt'), 1033));
        AssertSuccess(Execute(MessageType::"Storage.Directory.Create", PathRequest(OtherCodeTok, 'Xempty'), 1033));
        AssertSuccess(Execute(MessageType::"Storage.Directory.Delete", PathRequest(OtherCodeTok, 'Xempty'), 1033));
        AssertLink(AttachmentId, LinkedCodeTok, FilePathTok);
        Cleanup();
    end;

    /// <summary>AC4: when a live link and orphan links match the same file, the answer for a live link is given, in any table order.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC4_LiveAndOrphanMatch_LiveAnswerWins()
    var
        MessageType: Enum "Message Type ori";
        Response: JsonObject;
        AttachmentId: Guid;
        FirstOrphanId: Guid;
        LastOrphanId: Guid;
    begin
        // [GIVEN] A live link with an orphan link before it and one after it in the table.
        Initialize();
        CreateExternalSetup(OtherCodeTok, '');
        AttachmentId := CreateLinkedFile(OtherCodeTok, FilePathTok);
        FirstOrphanId := InsertOrphanLink(1, FilePathTok);
        LastOrphanId := InsertOrphanLink(1999999999, FilePathTok);
        // [WHEN] The file is deleted.
        Response := Execute(MessageType::"Storage.File.Delete", PathRequest(OtherCodeTok, FilePathTok), 1033);
        // [THEN] The answer is the one for a live link.
        AssertRefusal(Response, 'path');
        LibraryAssert.IsFalse(ReadText(Response, 'error').Contains(LinkedCodeTok), 'The live answer must not name the deleted connection.');
        LibraryAssert.IsTrue(ReadText(Response, 'nextStep').Contains('Storage.Attachment.Restore'), 'The live answer says to restore the attachment.');
        LibraryAssert.AreEqual('original', StoredText(OtherCodeTok, FilePathTok), 'The file must be unchanged.');
        // [THEN] A move updates the live link only, as before.
        AssertSuccess(Execute(MessageType::"Storage.File.Move", TransferRequest(FilePathTok, 'Xmoved.txt'), 1033));
        AssertLink(AttachmentId, OtherCodeTok, 'Xmoved.txt');
        AssertLinkOfTable(1, FirstOrphanId);
        AssertLinkOfTable(1999999999, LastOrphanId);
        Cleanup();
    end;

    /// <summary>AC4: a direct AL caller cannot move a file that may back an orphan link.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC4_DirectMoveOfPossibleMatch_RaisesError()
    var
        AttachmentMgt: Codeunit "Storage Attachment Mgt ori";
        AttachmentId: Guid;
    begin
        Initialize();
        CreateExternalSetup(OtherCodeTok, '');
        AttachmentId := CreateOrphan(FilePathTok);
        Commit();
        asserterror AttachmentMgt.UpdateMovedStorageFile(OtherCodeTok, FilePathTok, 'Xmoved.txt');
        AssertRaisedRefusal();
        AssertLink(AttachmentId, LinkedCodeTok, FilePathTok);
        Cleanup();
    end;

    /// <summary>AC4: the next step works. After the connection is created again as Mock, the other connection is free.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC4_ConnectionCreatedAgain_EndsRefusal()
    begin
        Initialize();
        CreateExternalSetup(OtherCodeTok, '');
        PutFile(FilePathTok, 'original');
        CreateOrphan(FilePathTok);
        AssertOrphanRefusal(Enum::"Message Type ori"::"Storage.File.Delete", PathRequest(OtherCodeTok, FilePathTok), 'path', 1033);
        CreateMockSetup(LinkedCodeTok);
        AssertSuccess(Execute(Enum::"Message Type ori"::"Storage.File.Delete", PathRequest(OtherCodeTok, FilePathTok), 1033));
        Cleanup();
    end;

    /// <summary>AC5, AC6: the code of a connection with links cannot be changed, in English and Icelandic.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC5_RenameWithLinks_RefusedAndNothingChanged()
    var
        StorageSetup: Record "Storage Setup ori";
        RenameText: array[2] of Text;
        PreviousLanguage: Integer;
        LanguageId: Integer;
        Index: Integer;
    begin
        Initialize();
        CreateMockSetup(LinkedCodeTok);
        CreateLinkedFile(LinkedCodeTok, FilePathTok);
        CreateMockSetup(OtherCodeTok);
        CreateLinkedFile(OtherCodeTok, 'Xdir/Xother.txt');
        Commit();
        PreviousLanguage := GlobalLanguage();
        foreach LanguageId in Languages() do begin
            Index += 1;
            StorageSetup.Get(LinkedCodeTok);
            GlobalLanguage(LanguageId);
            asserterror StorageSetup.Rename(RenamedCodeTok);
            RenameText[Index] := GetLastErrorText();
            GlobalLanguage(PreviousLanguage);
            AssertInUseText(RenameText[Index], 1);
            AssertInUseWording(RenameText[Index], LanguageId);
        end;
        LibraryAssert.AreNotEqual(RenameText[1], RenameText[2], 'The message must be translated.');
        LibraryAssert.AreNotEqual(DeleteError(1033), RenameText[1], 'The rename has its own message.');
        LibraryAssert.IsFalse(StorageSetup.Get(RenamedCodeTok), 'A refused rename must not create the new code.');
        AssertConnectionUnchanged(1);
        Cleanup();
    end;

    /// <summary>AC5: without links the rename works and the Mock content follows.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC5_RenameWithoutLinks_MockContentFollows()
    var
        StorageSetup: Record "Storage Setup ori";
    begin
        Initialize();
        CreateMockSetup(LinkedCodeTok);
        AssertSuccess(Execute(Enum::"Message Type ori"::"Storage.File.Create", ContentRequest(LinkedCodeTok, FilePathTok, 'original'), 1033));
        StorageSetup.Get(LinkedCodeTok);
        StorageSetup.Rename(RenamedCodeTok);
        Commit();
        LibraryAssert.IsFalse(StorageSetup.Get(LinkedCodeTok), 'The old code must be gone.');
        LibraryAssert.AreEqual('original', StoredText(RenamedCodeTok, FilePathTok), 'The Mock content must follow the new code.');
        Cleanup();
    end;

    local procedure Initialize()
    begin
        Cleanup();
    end;

    local procedure Cleanup()
    var
        Link: Record "Storage Attachment Link ori";
        MockEntry: Record "Storage Mock Entry ori";
        Customer: Record Customer;
        Fixture: Codeunit "DataExch Fixture ori";
        MockState: Codeunit "Storage Mock State";
        OwnCode: Code[20];
    begin
        Link.SetRange("Storage Code", LinkedCodeTok);
        Link.SetFilter("Table ID", '1|1999999999');
        Link.DeleteAll();
        foreach OwnCode in OwnCodes() do begin
            Fixture.CleanupStorage(OwnCode);
            MockEntry.SetRange("Storage Code", OwnCode);
            MockEntry.DeleteAll();
        end;
        if Customer.Get(LinkedCodeTok) then
            Customer.Delete();
        MockState.Reset();
        Commit();
    end;

    local procedure OwnCodes() Result: List of [Code[20]]
    begin
        Result.Add(LinkedCodeTok);
        Result.Add(OtherCodeTok);
        Result.Add(RenamedCodeTok);
    end;

    local procedure Languages() Result: List of [Integer]
    begin
        Result.Add(1033);
        Result.Add(1039);
    end;

    local procedure CreateMockSetup(StorageCode: Code[20])
    var
        StorageSetup: Record "Storage Setup ori";
    begin
        StorageSetup.Code := StorageCode;
        StorageSetup."Storage Type" := StorageSetup."Storage Type"::Mock;
        StorageSetup.Enabled := true;
        StorageSetup.Insert();
    end;

    local procedure CreateExternalSetup(StorageCode: Code[20]; BasePath: Text[250])
    var
        StorageSetup: Record "Storage Setup ori";
    begin
        if not StorageSetup.Get(StorageCode) then begin
            StorageSetup.Code := StorageCode;
            StorageSetup.Insert();
        end;
        StorageSetup."Storage Type" := StorageSetup."Storage Type"::"Test Mock";
        StorageSetup."Base Path" := BasePath;
        StorageSetup.Enabled := true;
        StorageSetup.Modify();
    end;

    local procedure SetEnabled(var StorageSetup: Record "Storage Setup ori"; NewEnabled: Boolean)
    begin
        StorageSetup.Get(LinkedCodeTok);
        StorageSetup.Enabled := NewEnabled;
        StorageSetup.Modify();
    end;

    local procedure CreateLinkedFile(StorageCode: Code[20]; Path: Text) AttachmentId: Guid
    var
        Response: JsonObject;
    begin
        AssertSuccess(Execute(Enum::"Message Type ori"::"Storage.File.Create", ContentRequest(StorageCode, Path, 'original'), 1033));
        Response := Execute(Enum::"Message Type ori"::"Storage.Attachment.CreateForRecord", RecordRequest(StorageCode, Path), 1033);
        AssertSuccess(Response);
        Evaluate(AttachmentId, DataText(Response, 'systemId'));
    end;

    /// <summary>Links an attachment on a Mock connection and removes that connection without its trigger.</summary>
    local procedure CreateOrphan(Path: Text) AttachmentId: Guid
    var
        StorageSetup: Record "Storage Setup ori";
    begin
        CreateMockSetup(LinkedCodeTok);
        AttachmentId := CreateLinkedFile(LinkedCodeTok, Path);
        StorageSetup.Get(LinkedCodeTok);
        StorageSetup.Delete(false);
        AssertLink(AttachmentId, LinkedCodeTok, Path);
    end;

    local procedure InsertOrphanLink(TableId: Integer; Path: Text[2048]) RecordId: Guid
    var
        Link: Record "Storage Attachment Link ori";
    begin
        RecordId := CreateGuid();
        Link."Table ID" := TableId;
        Link."Record System Id" := RecordId;
        Link."Storage Code" := LinkedCodeTok;
        Link."Storage Path" := Path;
        Link.Insert();
    end;

    local procedure DeleteAttachment(AttachmentId: Guid)
    var
        DocumentAttachment: Record "Document Attachment";
    begin
        DocumentAttachment.GetBySystemId(AttachmentId);
        DocumentAttachment.Delete(true);
    end;

    local procedure DeleteError(LanguageId: Integer) ErrorText: Text
    var
        StorageSetup: Record "Storage Setup ori";
        PreviousLanguage: Integer;
    begin
        Commit();
        PreviousLanguage := GlobalLanguage();
        StorageSetup.Get(LinkedCodeTok);
        GlobalLanguage(LanguageId);
        asserterror StorageSetup.Delete(true);
        ErrorText := GetLastErrorText();
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure AssertDeleteSucceeds()
    var
        StorageSetup: Record "Storage Setup ori";
        MockEntry: Record "Storage Mock Entry ori";
    begin
        StorageSetup.Get(LinkedCodeTok);
        StorageSetup.Delete(true);
        LibraryAssert.IsFalse(StorageSetup.Get(LinkedCodeTok), 'The connection must be deleted.');
        MockEntry.SetRange("Storage Code", LinkedCodeTok);
        LibraryAssert.IsTrue(MockEntry.IsEmpty(), 'The Mock content must be deleted with the connection.');
    end;

    local procedure AssertInUseText(ErrorText: Text; ExpectedCount: Integer)
    begin
        LibraryAssert.IsTrue(ErrorText.Contains('"' + LinkedCodeTok + '"'), 'The message must name the connection: ' + ErrorText);
        LibraryAssert.IsTrue(ErrorText.Contains(': ' + Format(ExpectedCount) + '.'), 'The message must give the number of attachments: ' + ErrorText);
        // A person on the page cannot run a message type, so the text names none.
        LibraryAssert.IsFalse(ErrorText.Contains('Storage.'), 'The page message must not name a message type: ' + ErrorText);
    end;

    local procedure AssertInUseWording(ErrorText: Text; LanguageId: Integer)
    var
        EnglishWayOutTok: Label 'Restore or delete these attachments first. An approved assistant can restore them.', Locked = true;
        IcelandicWayOutTok: Label 'Endurheimtu þessi viðhengi eða eyddu þeim fyrst. Samþykktur aðstoðarmaður getur endurheimt þau.', Locked = true;
        WayOut: Text;
    begin
        if LanguageId = 1039 then
            WayOut := IcelandicWayOutTok
        else
            WayOut := EnglishWayOutTok;
        LibraryAssert.IsTrue(ErrorText.Contains(WayOut), 'The message must say what the person can do: ' + ErrorText);
    end;

    local procedure AssertConnectionUnchanged(ExpectedLinks: Integer)
    var
        StorageSetup: Record "Storage Setup ori";
        Link: Record "Storage Attachment Link ori";
    begin
        LibraryAssert.IsTrue(StorageSetup.Get(LinkedCodeTok), 'The connection must still exist.');
        Link.SetRange("Storage Code", LinkedCodeTok);
        LibraryAssert.AreEqual(ExpectedLinks, Link.Count(), 'The links must be unchanged.');
        LibraryAssert.AreEqual('original', StoredText(LinkedCodeTok, FilePathTok), 'The content must be unchanged.');
    end;

    local procedure AssertLink(AttachmentId: Guid; ExpectedCode: Code[20]; ExpectedPath: Text)
    var
        Link: Record "Storage Attachment Link ori";
    begin
        LibraryAssert.IsTrue(Link.Get(Database::"Document Attachment", AttachmentId), 'The link must still exist.');
        LibraryAssert.AreEqual(ExpectedCode, Link."Storage Code", 'The connection of the link must be as expected.');
        LibraryAssert.AreEqual(ExpectedPath, Link."Storage Path", 'The path of the link must be as expected.');
    end;

    local procedure AssertLinkOfTable(TableId: Integer; RecordId: Guid)
    var
        Link: Record "Storage Attachment Link ori";
    begin
        LibraryAssert.IsTrue(Link.Get(TableId, RecordId), 'The orphan link must still exist.');
        LibraryAssert.AreEqual(FilePathTok, Link."Storage Path", 'The orphan link must be unchanged.');
    end;

    local procedure AssertOrphanRefusal(MessageType: Enum "Message Type ori"; Request: JsonObject; ParameterName: Text; LanguageId: Integer)
    var
        Response: JsonObject;
        EnglishResponse: JsonObject;
    begin
        Response := Execute(MessageType, Request, LanguageId);
        AssertRefusal(Response, ParameterName);
        LibraryAssert.IsTrue(ReadText(Response, 'error').Contains('"' + LinkedCodeTok + '"'), 'The refusal must name the deleted connection: ' + ReadText(Response, 'error'));
        LibraryAssert.IsTrue(ReadText(Response, 'nextStep').Contains('"' + LinkedCodeTok + '"'), 'The next step must name the connection to create again: ' + ReadText(Response, 'nextStep'));
        if LanguageId = 1033 then
            exit;
        EnglishResponse := Execute(MessageType, Request, 1033);
        LibraryAssert.AreNotEqual(ReadText(EnglishResponse, 'error'), ReadText(Response, 'error'), 'The refusal must be translated.');
        LibraryAssert.AreNotEqual(ReadText(EnglishResponse, 'nextStep'), ReadText(Response, 'nextStep'), 'The next step must be translated.');
    end;

    local procedure AssertRefusal(Response: JsonObject; ParameterName: Text)
    var
        ResponseText: Text;
    begin
        Response.WriteTo(ResponseText);
        LibraryAssert.AreEqual('Error', ReadText(Response, 'status'), 'The call must be refused: ' + ResponseText);
        LibraryAssert.AreEqual('PreconditionFailed', ReadText(Response, 'code'), 'The refusal must carry a stable code: ' + ResponseText);
        LibraryAssert.AreEqual(ParameterName, ReadText(Response, 'parameter'), 'The refusal must name the parameter that holds the path: ' + ResponseText);
    end;

    local procedure AssertRaisedRefusal()
    var
        TempArgument: Record "Message Argument ori" temporary;
    begin
        // The same handover that a message caller gets, so the caught error does not reach a later test.
        TempArgument.Init();
        TempArgument.Type := TempArgument.Type::"Storage.File.Move";
        TempArgument.Insert(true);
        TempArgument.RespondWithLastError();
        AssertRefusal(TempArgument.GetResponseJson(), 'sourcePath');
        LibraryAssert.IsTrue(ReadText(TempArgument.GetResponseJson(), 'nextStep').Contains(LinkedCodeTok), 'The next step must name the connection to create again.');
    end;

    local procedure AssertSuccess(Response: JsonObject)
    var
        ResponseText: Text;
    begin
        Response.WriteTo(ResponseText);
        LibraryAssert.AreEqual('Success', ReadText(Response, 'status'), 'The call must succeed: ' + CopyStr(ResponseText, 1, 1000));
    end;

    local procedure PathRequest(StorageCode: Text; Path: Text) Request: JsonObject
    begin
        Request.Add('storageCode', StorageCode);
        Request.Add('path', Path);
    end;

    local procedure ContentRequest(StorageCode: Text; Path: Text; ContentText: Text) Request: JsonObject
    var
        Base64Convert: Codeunit "Base64 Convert";
    begin
        Request := PathRequest(StorageCode, Path);
        Request.Add('contentBase64', Base64Convert.ToBase64(ContentText));
    end;

    local procedure LinkRequest(StorageCode: Text; Path: Text) Request: JsonObject
    begin
        Request := PathRequest(StorageCode, Path);
        Request.Add('fileName', 'Xfile.txt');
    end;

    local procedure RecordRequest(StorageCode: Text; Path: Text) Request: JsonObject
    var
        Customer: Record Customer;
    begin
        if not Customer.Get(LinkedCodeTok) then begin
            Customer."No." := LinkedCodeTok;
            Customer.Insert();
        end;
        Request := LinkRequest(StorageCode, Path);
        Request.Add('tableId', Database::Customer);
        Request.Add('no', Customer."No.");
    end;

    local procedure TransferRequest(SourcePath: Text; TargetPath: Text) Request: JsonObject
    begin
        Request.Add('storageCode', OtherCodeTok);
        Request.Add('sourcePath', SourcePath);
        Request.Add('targetPath', TargetPath);
    end;

    local procedure PutFile(Path: Text; ContentText: Text)
    var
        Base64Convert: Codeunit "Base64 Convert";
        MockState: Codeunit "Storage Mock State";
    begin
        MockState.PutFile(Path, Base64Convert.ToBase64(ContentText));
    end;

    local procedure HasFile(Path: Text): Boolean
    var
        MockState: Codeunit "Storage Mock State";
    begin
        exit(MockState.HasFile(Path));
    end;

    local procedure StoredText(StorageCode: Text; Path: Text): Text
    var
        Base64Convert: Codeunit "Base64 Convert";
        Response: JsonObject;
    begin
        Response := Execute(Enum::"Message Type ori"::"Storage.File.Get", PathRequest(StorageCode, Path), 1033);
        AssertSuccess(Response);
        exit(Base64Convert.FromBase64(DataText(Response, 'contentBase64')));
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
