namespace Origo.Bifrost.Attachments.Test;

using Microsoft.EServices.EDocument;
using Microsoft.Foundation.Attachment;
using Microsoft.Sales.Customer;
using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.TestLibraries.Utilities;
using System.Utilities;

/// <summary>
/// Issue 244: Storage.File.CreateFromStaging and Storage.Attachment.CreateFromStaging turn one Foundation
/// staging row into stored content and consume the row; every refusal or failure keeps the row.
/// All scenarios use the Mock connector; no credentials and no real storage.
/// </summary>
codeunit 96284 "Storage FromStaging 244 ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        EventListener301: Codeunit "Storage Event Listener301 ori";
        Fixture: Codeunit "DataExch Fixture ori";
        LibraryAssert: Codeunit "Library Assert";
        Staging: Codeunit "Blob Staging ori";
        MockState: Codeunit "Storage Mock State";

    /// <summary>Issue 371 AC01: both English help surfaces describe the Incoming Document number exactly once.</summary>
    [Test]
    procedure Scenario_AC01_Issue371_ResponseHelp_1033()
    begin
        CheckIncomingResponseHelp(1033);
    end;

    /// <summary>Issue 371 AC02: both Icelandic help surfaces keep the same English field description.</summary>
    [Test]
    procedure Scenario_AC02_Issue371_ResponseHelp_1039()
    begin
        CheckIncomingResponseHelp(1039);
    end;

    /// <summary>Issue 371 AC03: every IncomingDocument success field is described by the registered help.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC03_Issue371_IncomingAnswer_AllFieldsInHelp()
    var
        DataObject: JsonObject;
    begin
        DataObject := CreateIssue371IncomingAttachment(0);
        AssertAllAnswerFieldsInHelp(DataObject);
        Fixture.CleanupStorage(CopyStr(Fixture.StorageCode(), 1, 20));
    end;

    /// <summary>Issue 371 AC04: every DocumentAttachment success field is described by the registered help.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC04_Issue371_DocumentAnswer_AllFieldsInHelp()
    var
        DataObject: JsonObject;
        CustomerNo: Code[20];
    begin
        DataObject := CreateIssue371DocumentAttachment(CustomerNo);
        AssertAllAnswerFieldsInHelp(DataObject);
        Fixture.CleanupStorage(CopyStr(Fixture.StorageCode(), 1, 20));
        DeleteCustomer(CustomerNo);
    end;

    /// <summary>Issue 371 AC05: an omitted number returns the Incoming Document number on the saved attachment.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC05_Issue371_NewIncomingDocument_EntryNo()
    var
        IncomingAttachment: Record "Incoming Document Attachment";
        DataObject: JsonObject;
        AttachmentSystemId: Guid;
    begin
        DataObject := CreateIssue371IncomingAttachment(0);
        Evaluate(AttachmentSystemId, Fixture.ReadText(DataObject, 'systemId'));
        LibraryAssert.IsTrue(IncomingAttachment.GetBySystemId(AttachmentSystemId), 'The saved attachment exists.');
        LibraryAssert.IsTrue(IncomingAttachment."Incoming Document Entry No." > 0, 'A new Incoming Document was created.');
        LibraryAssert.AreEqual(IncomingAttachment."Incoming Document Entry No.", Fixture.ReadInt(DataObject, 'incomingDocumentEntryNo'), 'The answer identifies the saved attachment parent.');
        Fixture.CleanupStorage(CopyStr(Fixture.StorageCode(), 1, 20));
    end;

    /// <summary>Issue 371 AC06: an explicitly requested existing Incoming Document is returned and used.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC06_Issue371_ExistingIncomingDocument_EntryNo()
    var
        IncomingAttachment: Record "Incoming Document Attachment";
        DataObject: JsonObject;
        IncomingEntryNo: Integer;
        AttachmentSystemId: Guid;
    begin
        IncomingEntryNo := Fixture.CreateIncomingDocument('X371 existing Incoming Document');
        DataObject := CreateIssue371IncomingAttachment(IncomingEntryNo);
        LibraryAssert.AreEqual(IncomingEntryNo, Fixture.ReadInt(DataObject, 'incomingDocumentEntryNo'), 'The answer returns the requested existing number.');
        Evaluate(AttachmentSystemId, Fixture.ReadText(DataObject, 'systemId'));
        LibraryAssert.IsTrue(IncomingAttachment.GetBySystemId(AttachmentSystemId), 'The saved attachment exists.');
        LibraryAssert.AreEqual(IncomingEntryNo, IncomingAttachment."Incoming Document Entry No.", 'The saved attachment belongs to the requested document.');
        Fixture.CleanupStorage(CopyStr(Fixture.StorageCode(), 1, 20));
    end;

    /// <summary>Issue 371 AC07: the IncomingDocument-only number is absent from DocumentAttachment answers.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC07_Issue371_DocumentAnswer_NoEntryNo()
    var
        DataObject: JsonObject;
        CustomerNo: Code[20];
    begin
        DataObject := CreateIssue371DocumentAttachment(CustomerNo);
        LibraryAssert.IsFalse(DataObject.Contains('incomingDocumentEntryNo'), 'DocumentAttachment has no Incoming Document number.');
        Fixture.CleanupStorage(CopyStr(Fixture.StorageCode(), 1, 20));
        DeleteCustomer(CustomerNo);
    end;

    /// <summary>Issue 315 AC01: direct and public help describe the DocumentAttachment response in English.</summary>
    [Test]
    procedure Scenario_315_AC01_ResponseHelp_1033()
    begin
        CheckAttachmentResponseHelp(1033);
    end;

    /// <summary>Issue 315 AC01: the Icelandic session returns the same English response chapter.</summary>
    [Test]
    procedure Scenario_315_AC01_ResponseHelp_1039()
    begin
        CheckAttachmentResponseHelp(1039);
    end;

    /// <summary>AC02/AC04: the staged bytes are written to the path and the staging row is taken (1033).</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC02_FileHappyPath_TakesStaging()
    begin
        EventListener301.Reset();
        BindSubscription(EventListener301);
        CheckFileHappyPath(1033);
        EventListener301.AssertFileCount(1);
        UnbindSubscription(EventListener301);
    end;

    /// <summary>AC02/AC04 again in 1039.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC02_FileHappyPath_TakesStaging_1039()
    begin
        EventListener301.Reset();
        BindSubscription(EventListener301);
        CheckFileHappyPath(1039);
        EventListener301.AssertFileCount(1);
        UnbindSubscription(EventListener301);
    end;

    /// <summary>AC05: an existing destination is refused without overwrite; nothing is written, the row is kept.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC05_FileExistingDestination_Refused()
    var
        Request: JsonObject;
        Response: JsonObject;
        StagingId: Guid;
    begin
        // [GIVEN] a staged file and an existing destination
        Fixture.InitializeStorage();
        MockState.PutFile('out/exists244.txt', Fixture.Encode('old'));
        StagingId := Stage('new content', 'exists244.txt');

        // [WHEN] it is written without overwrite
        Request := FileRequest(StagingId, 'out/exists244.txt');
        Response := Fixture.Dispatch("Message Type ori"::"Storage.File.CreateFromStaging", Request);

        // [THEN] PreconditionFailed on path; the file and the staging row are unchanged
        Fixture.AssertRefusal(Response, 'PreconditionFailed', 'path');
        LibraryAssert.AreEqual(Fixture.Encode('old'), MockState.GetFileContent('out/exists244.txt'), 'The existing file is unchanged.');
        AssertKeptAndRelease(StagingId);
    end;

    /// <summary>AC05: overwrite true replaces an existing unlinked file and takes the row.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC05_FileOverwriteTrue_Replaces()
    var
        Request: JsonObject;
        Response: JsonObject;
        StagingId: Guid;
    begin
        Fixture.InitializeStorage();
        MockState.PutFile('out/replace244.txt', Fixture.Encode('old'));
        StagingId := Stage('replacement', 'replace244.txt');
        Request := FileRequest(StagingId, 'out/replace244.txt');
        Request.Add('overwrite', true);

        Response := Fixture.Dispatch("Message Type ori"::"Storage.File.CreateFromStaging", Request);

        LibraryAssert.IsTrue(Fixture.ReadBool(Fixture.Data(Response), 'overwritten'), 'overwritten is true.');
        LibraryAssert.AreEqual(Fixture.Encode('replacement'), MockState.GetFileContent('out/replace244.txt'), 'The file holds the staged bytes.');
        LibraryAssert.IsFalse(Staging.Exists(StagingId), 'The staging row is taken.');
    end;

    /// <summary>AC06: a destination linked to an attachment is refused even with overwrite true.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC06_FileLinkedDestination_Refused()
    var
        Link: Record "Storage Attachment Link ori";
        Request: JsonObject;
        Response: JsonObject;
        StagingId: Guid;
        LinkId: Guid;
    begin
        // [GIVEN] a destination that backs an attachment
        Fixture.InitializeStorage();
        MockState.PutFile('out/linked244.txt', Fixture.Encode('linked'));
        LinkId := CreateGuid();
        Link.Init();
        Link."Table ID" := Database::"Document Attachment";
        Link."Record System Id" := LinkId;
        Link."Storage Code" := CopyStr(Fixture.StorageCode(), 1, MaxStrLen(Link."Storage Code"));
        Link."Storage Path" := 'out/linked244.txt';
        Link."File Name" := 'linked244.txt';
        Link.Insert();
        Commit();
        StagingId := Stage('intruder', 'linked244.txt');
        Request := FileRequest(StagingId, 'out/linked244.txt');
        Request.Add('overwrite', true);

        // [WHEN] it is overwritten
        Response := Fixture.Dispatch("Message Type ori"::"Storage.File.CreateFromStaging", Request);

        // [THEN] PreconditionFailed on path; the linked file and the staging row are unchanged
        Fixture.AssertRefusal(Response, 'PreconditionFailed', 'path');
        LibraryAssert.AreEqual(Fixture.Encode('linked'), MockState.GetFileContent('out/linked244.txt'), 'The linked file is unchanged.');
        AssertKeptAndRelease(StagingId);
        Link.Get(Database::"Document Attachment", LinkId);
        Link.Delete();
    end;

    /// <summary>AC07/AC08: an unknown and an already consumed stagingId get the same RecordNotFound answer.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC07_UnknownAndConsumedStaging_SameAnswer()
    var
        TempBlob: Codeunit "Temp Blob";
        Response: JsonObject;
        ConsumedResponse: JsonObject;
        UnknownId: Guid;
        ConsumedId: Guid;
    begin
        Fixture.InitializeStorage();
        UnknownId := CreateGuid();
        ConsumedId := Stage('gone', 'gone244.txt');
        LibraryAssert.IsTrue(Staging.Take(ConsumedId, TempBlob), 'Consume the row first.');
        Commit();

        Response := Fixture.Dispatch("Message Type ori"::"Storage.File.CreateFromStaging", FileRequest(UnknownId, 'out/unknown244.txt'));
        ConsumedResponse := Fixture.Dispatch("Message Type ori"::"Storage.File.CreateFromStaging", FileRequest(ConsumedId, 'out/unknown244.txt'));

        Fixture.AssertRefusal(Response, 'RecordNotFound', 'stagingId');
        Fixture.AssertRefusal(ConsumedResponse, 'RecordNotFound', 'stagingId');
        LibraryAssert.AreEqual(
            Fixture.ReadText(Response, 'error').Replace(Format(UnknownId, 0, 4), '<id>'),
            Fixture.ReadText(ConsumedResponse, 'error').Replace(Format(ConsumedId, 0, 4), '<id>'),
            'The answer does not reveal whether a row existed.');
        LibraryAssert.IsFalse(MockState.HasFile('out/unknown244.txt'), 'Nothing was written.');
    end;

    /// <summary>AC08: missing stagingId, empty content and an invalid path are refused with distinct errors.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC08_MissingEmptyAndInvalidPath_Refused()
    var
        Request: JsonObject;
        Response: JsonObject;
        StagingId: Guid;
    begin
        Fixture.InitializeStorage();
        // Missing stagingId
        Request.Add('storageCode', Fixture.StorageCode());
        Request.Add('path', 'out/missing244.txt');
        Response := Fixture.Dispatch("Message Type ori"::"Storage.File.CreateFromStaging", Request);
        Fixture.AssertRefusal(Response, 'MissingParameter', 'stagingId');

        // Empty staged content
        StagingId := Stage('', 'empty244.txt');
        // A refusal after the Take is raised so the API path rolls the Take back.
        AssertRaised("Message Type ori"::"Storage.File.CreateFromStaging", FileRequest(StagingId, 'out/empty244.txt'), 'holds no content');
        LibraryAssert.IsFalse(MockState.HasFile('out/empty244.txt'), 'Nothing was written for empty content.');
        AssertKeptAndRelease(StagingId);

        // Invalid path
        StagingId := Stage('payload', 'path244.txt');
        Response := Fixture.Dispatch("Message Type ori"::"Storage.File.CreateFromStaging", FileRequest(StagingId, '../escape244.txt'));
        AssertRefusedOn(Response, 'path');
        AssertKeptAndRelease(StagingId);
    end;

    /// <summary>AC04: a connector failure after the Take rolls back and keeps the staging row.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC04_FileWriteFailure_KeepsStaging()
    var
        StagingId: Guid;
    begin
        Fixture.InitializeStorage();
        StagingId := Stage('fails', 'fail244.txt');
        MockState.FailNextWrite();

        AssertRaised("Message Type ori"::"Storage.File.CreateFromStaging", FileRequest(StagingId, 'out/fail244.txt'), 'staging row is kept');

        LibraryAssert.IsFalse(MockState.HasFile('out/fail244.txt'), 'Nothing was written.');
        AssertKeptAndRelease(StagingId);
    end;

    /// <summary>AC09: an expectedCount other than 1 is refused before any write.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC09_ExpectedCountMismatch_Refused()
    var
        Request: JsonObject;
        Response: JsonObject;
        StagingId: Guid;
    begin
        Fixture.InitializeStorage();
        StagingId := Stage('count', 'count244.txt');
        Request := FileRequest(StagingId, 'out/count244.txt');
        Request.Add('expectedCount', 2);

        Response := Fixture.Dispatch("Message Type ori"::"Storage.File.CreateFromStaging", Request);

        Fixture.AssertRefusal(Response, 'InvalidParameter', 'expectedCount');
        LibraryAssert.IsFalse(MockState.HasFile('out/count244.txt'), 'Nothing was written.');
        AssertKeptAndRelease(StagingId);

        // The attachment type checks the same confirmation.
        StagingId := Stage('count', 'count244.txt');
        Clear(Request);
        Request.Add('storageCode', Fixture.StorageCode());
        Request.Add('stagingId', Format(StagingId, 0, 4));
        Request.Add('target', 'IncomingDocument');
        Request.Add('expectedCount', 0);
        Response := Fixture.Dispatch("Message Type ori"::"Storage.Attachment.CreateFromStaging", Request);
        Fixture.AssertRefusal(Response, 'InvalidParameter', 'expectedCount');
        AssertKeptAndRelease(StagingId);
    end;

    /// <summary>AC03/AC04: a staged file becomes an offloaded document attachment on a customer (1033).</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC03_AttachmentOnRecord_Offloaded()
    begin
        EventListener301.Reset();
        BindSubscription(EventListener301);
        CheckRecordAttachment(1033);
        EventListener301.AssertFileCount(1);
        UnbindSubscription(EventListener301);
    end;

    /// <summary>AC03/AC04 again in 1039.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC03_AttachmentOnRecord_Offloaded_1039()
    begin
        EventListener301.Reset();
        BindSubscription(EventListener301);
        CheckRecordAttachment(1039);
        EventListener301.AssertFileCount(1);
        UnbindSubscription(EventListener301);
    end;

    /// <summary>AC03: a staged file becomes an offloaded incoming document attachment; fileName override wins.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC03_AttachmentIncomingDocument_Offloaded()
    var
        Link: Record "Storage Attachment Link ori";
        IncomingAttachment: Record "Incoming Document Attachment";
        Request: JsonObject;
        DataObject: JsonObject;
        StagingId: Guid;
        RecSystemId: Guid;
        Path: Text;
    begin
        Fixture.InitializeStorage();
        StagingId := Stage('incoming 244', 'staged-name.pdf');
        Request.Add('storageCode', Fixture.StorageCode());
        Request.Add('stagingId', Format(StagingId, 0, 4));
        Request.Add('target', 'IncomingDocument');
        Request.Add('fileName', 'invoice244.pdf');
        Request.Add('expectedCount', 1);

        DataObject := Fixture.Data(Fixture.Dispatch("Message Type ori"::"Storage.Attachment.CreateFromStaging", Request));

        LibraryAssert.AreEqual('IncomingDocument', Fixture.ReadText(DataObject, 'target'), 'target');
        LibraryAssert.AreEqual('invoice244.pdf', Fixture.ReadText(DataObject, 'fileName'), 'The fileName override is used.');
        LibraryAssert.IsTrue(Fixture.ReadBool(DataObject, 'offloaded'), 'The attachment is offloaded.');
        Path := Fixture.ReadText(DataObject, 'path');
        LibraryAssert.AreEqual(Fixture.Encode('incoming 244'), MockState.GetFileContent(Path), 'Storage holds the staged bytes.');
        Evaluate(RecSystemId, Fixture.ReadText(DataObject, 'systemId'));
        LibraryAssert.IsTrue(Link.Get(Database::"Incoming Document Attachment", RecSystemId), 'A storage link exists.');
        LibraryAssert.IsTrue(IncomingAttachment.GetBySystemId(RecSystemId), 'The incoming document attachment exists.');
        LibraryAssert.IsFalse(Staging.Exists(StagingId), 'The staging row is taken.');
        Fixture.CleanupStorage(CopyStr(Fixture.StorageCode(), 1, 20));
    end;

    /// <summary>AC05/AC04: an existing attachment destination is refused; no attachment is created and the row is kept.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC05_AttachmentExistingDestination_Refused()
    var
        DocumentAttachment: Record "Document Attachment";
        CustomerNo: Code[20];
        Request: JsonObject;
        StagingId: Guid;
    begin
        Fixture.InitializeStorage();
        CustomerNo := Fixture.CreateCustomers(1, 'X244').Get(1);
        MockState.PutFile('x244/taken.txt', Fixture.Encode('old'));
        Commit();
        StagingId := Stage('new', 'taken.txt');
        Request := RecordRequest(StagingId, CustomerNo);
        Request.Add('folderPath', 'x244');

        AssertRaised("Message Type ori"::"Storage.Attachment.CreateFromStaging", Request, 'already exists');

        DocumentAttachment.SetRange("Table ID", Database::Customer);
        DocumentAttachment.SetRange("No.", CustomerNo);
        LibraryAssert.IsTrue(DocumentAttachment.IsEmpty(), 'No attachment was created.');
        LibraryAssert.AreEqual(Fixture.Encode('old'), MockState.GetFileContent('x244/taken.txt'), 'The existing file is unchanged.');
        AssertKeptAndRelease(StagingId);
        DeleteCustomer(CustomerNo);
    end;

    /// <summary>AC04: a failed upload rolls back the attachment and keeps the staging row.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC04_AttachmentUploadFailure_KeepsStaging()
    var
        DocumentAttachment: Record "Document Attachment";
        CustomerNo: Code[20];
        StagingId: Guid;
    begin
        Fixture.InitializeStorage();
        CustomerNo := Fixture.CreateCustomers(1, 'X244').Get(1);
        Commit();
        StagingId := Stage('fails', 'fail244.txt');
        MockState.FailNextWrite();

        AssertRaised("Message Type ori"::"Storage.Attachment.CreateFromStaging", RecordRequest(StagingId, CustomerNo), 'Injected storage write failure');

        DocumentAttachment.SetRange("Table ID", Database::Customer);
        DocumentAttachment.SetRange("No.", CustomerNo);
        LibraryAssert.IsTrue(DocumentAttachment.IsEmpty(), 'The attachment was rolled back.');
        AssertKeptAndRelease(StagingId);
        DeleteCustomer(CustomerNo);
    end;

    /// <summary>AC07: the attachment type gives the same not-found answer for an unknown stagingId.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC07_AttachmentUnknownStaging_RecordNotFound()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        Fixture.InitializeStorage();
        Request.Add('storageCode', Fixture.StorageCode());
        Request.Add('stagingId', Format(CreateGuid(), 0, 4));
        Request.Add('target', 'IncomingDocument');

        Response := Fixture.Dispatch("Message Type ori"::"Storage.Attachment.CreateFromStaging", Request);

        Fixture.AssertRefusal(Response, 'RecordNotFound', 'stagingId');
    end;

    /// <summary>AC01/AC03/AC09/AC10: both types are Inbound write types with contract chapters and BIFROST Attach ori.</summary>
    [Test]
    procedure Scenario_AC09_BothTypesAreWritesWithContracts()
    begin
        AssertWriteContract('Storage.File.CreateFromStaging', Enum::"Message Type ori"::"Storage.File.CreateFromStaging");
        AssertWriteContract('Storage.Attachment.CreateFromStaging', Enum::"Message Type ori"::"Storage.Attachment.CreateFromStaging");
    end;

    local procedure CheckFileHappyPath(Lcid: Integer)
    var
        Request: JsonObject;
        DataObject: JsonObject;
        StagingId: Guid;
        Content: Text;
    begin
        // [GIVEN] one staged file
        Fixture.InitializeStorage();
        Content := 'attachments-244 payload ' + Format(Lcid);
        StagingId := Stage(Content, 'payload244.txt');
        Request := FileRequest(StagingId, 'out/payload244.txt');
        Request.Add('expectedCount', 1);
        Request.Add('lcid', Lcid);

        // [WHEN] it is written to storage
        DataObject := Fixture.Data(Fixture.Dispatch("Message Type ori"::"Storage.File.CreateFromStaging", Request));

        // [THEN] the file holds the staged bytes and the staging row no longer exists
        LibraryAssert.AreEqual('out/payload244.txt', Fixture.ReadText(DataObject, 'path'), 'path');
        LibraryAssert.AreEqual(StrLen(Content), Fixture.ReadInt(DataObject, 'contentLength'), 'contentLength');
        LibraryAssert.AreEqual(Format(StagingId, 0, 4), Fixture.ReadText(DataObject, 'stagingId'), 'stagingId is echoed.');
        LibraryAssert.IsFalse(Fixture.ReadBool(DataObject, 'overwritten'), 'A new file is not an overwrite.');
        LibraryAssert.AreEqual(Fixture.Encode(Content), MockState.GetFileContent('out/payload244.txt'), 'Storage holds the staged bytes.');
        LibraryAssert.IsFalse(Staging.Exists(StagingId), 'The staging row is taken.');
        // A follow-up call with the same stagingId is not found.
        Fixture.AssertRefusal(Fixture.Dispatch("Message Type ori"::"Storage.File.CreateFromStaging", FileRequest(StagingId, 'out/again244.txt')), 'RecordNotFound', 'stagingId');
    end;

    local procedure CheckRecordAttachment(Lcid: Integer)
    var
        Link: Record "Storage Attachment Link ori";
        DocumentAttachment: Record "Document Attachment";
        CustomerNo: Code[20];
        Request: JsonObject;
        DataObject: JsonObject;
        StagingId: Guid;
        RecSystemId: Guid;
        Path: Text;
    begin
        // [GIVEN] a customer and one staged file
        Fixture.InitializeStorage();
        CustomerNo := Fixture.CreateCustomers(1, 'X244').Get(1);
        Commit();
        StagingId := Stage('record 244 ' + Format(Lcid), 'contract244.txt');
        Request := RecordRequest(StagingId, CustomerNo);
        Request.Add('expectedCount', 1);
        Request.Add('lcid', Lcid);

        // [WHEN] it becomes an attachment
        DataObject := Fixture.Data(Fixture.Dispatch("Message Type ori"::"Storage.Attachment.CreateFromStaging", Request));

        // [THEN] an offloaded attachment with a link; storage holds the bytes; the row is taken
        LibraryAssert.AreEqual('DocumentAttachment', Fixture.ReadText(DataObject, 'target'), 'target');
        LibraryAssert.AreEqual('contract244.txt', Fixture.ReadText(DataObject, 'fileName'), 'The staged file name is the default.');
        LibraryAssert.IsTrue(Fixture.ReadBool(DataObject, 'offloaded'), 'The attachment is offloaded.');
        Path := Fixture.ReadText(DataObject, 'path');
        LibraryAssert.AreEqual(Fixture.Encode('record 244 ' + Format(Lcid)), MockState.GetFileContent(Path), 'Storage holds the staged bytes.');
        Evaluate(RecSystemId, Fixture.ReadText(DataObject, 'systemId'));
        LibraryAssert.IsTrue(Link.Get(Database::"Document Attachment", RecSystemId), 'A storage link exists.');
        LibraryAssert.IsTrue(DocumentAttachment.GetBySystemId(RecSystemId), 'The attachment exists.');
        LibraryAssert.AreEqual(CustomerNo, DocumentAttachment."No.", 'The attachment is on the customer.');
        // Issue 315 AC01: the five advertised fields match the persisted DocumentAttachment row.
        LibraryAssert.AreEqual(DocumentAttachment."Table ID", Fixture.ReadInt(DataObject, 'tableId'), 'tableId');
        LibraryAssert.AreEqual(DocumentAttachment."No.", Fixture.ReadText(DataObject, 'no'), 'no');
        LibraryAssert.AreEqual(DocumentAttachment."Document Type".Names().Get(DocumentAttachment."Document Type".Ordinals().IndexOf(DocumentAttachment."Document Type".AsInteger())), Fixture.ReadText(DataObject, 'documentType'), 'documentType');
        LibraryAssert.AreEqual(DocumentAttachment."Line No.", Fixture.ReadInt(DataObject, 'lineNo'), 'lineNo');
        LibraryAssert.AreEqual(DocumentAttachment.ID, Fixture.ReadInt(DataObject, 'attachmentId'), 'attachmentId');
        LibraryAssert.IsFalse(Staging.Exists(StagingId), 'The staging row is taken.');
        Fixture.CleanupStorage(CopyStr(Fixture.StorageCode(), 1, 20));
        DeleteCustomer(CustomerNo);
    end;

    local procedure CheckIncomingResponseHelp(LanguageId: Integer)
    var
        Contract: Interface "Msg Contract ori";
        DirectResponse: JsonObject;
        HelpResponse: JsonObject;
        Request: JsonObject;
        Token: JsonToken;
        Row: JsonToken;
        SavedLanguage: Integer;
    begin
        Fixture.InitializeStorage();
        Contract := "Message Type ori"::"Storage.Attachment.CreateFromStaging";
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        LibraryAssert.IsTrue(Contract.GetResponse(DirectResponse), 'The registered response chapter exists.');
        GlobalLanguage(SavedLanguage);
        Request.ReadFrom('{"messageTypes":["Storage.Attachment.CreateFromStaging"],"chapters":["response"]}');
        Request.Add('lcid', LanguageId);

        HelpResponse := Fixture.Dispatch("Message Type ori"::"Help.Implementation.Get", Request);

        AssertResponseField(DirectResponse, 'incomingDocumentEntryNo', 'integer', 'The Incoming Document the attachment belongs to. Only for IncomingDocument.');
        LibraryAssert.IsTrue(HelpResponse.Get('result', Token), 'Public help returns result rows.');
        LibraryAssert.AreEqual(1, Token.AsArray().Count(), 'Exactly one message type was requested.');
        Token.AsArray().Get(0, Row);
        LibraryAssert.AreEqual('Success', Fixture.ReadText(Row.AsObject(), 'status'), 'The help row succeeds.');
        LibraryAssert.IsTrue(Row.AsObject().Get('response', Token), 'Public help contains the response chapter.');
        AssertResponseField(Token.AsObject(), 'incomingDocumentEntryNo', 'integer', 'The Incoming Document the attachment belongs to. Only for IncomingDocument.');
        Fixture.CleanupStorage(CopyStr(Fixture.StorageCode(), 1, 20));
    end;

    local procedure CreateIssue371IncomingAttachment(IncomingEntryNo: Integer) DataObject: JsonObject
    var
        Request: JsonObject;
        StagingId: Guid;
    begin
        Fixture.InitializeStorage();
        StagingId := Stage('X371 incoming attachment', 'X371.pdf');
        Request.Add('storageCode', Fixture.StorageCode());
        Request.Add('stagingId', Format(StagingId, 0, 4));
        Request.Add('target', 'IncomingDocument');
        if IncomingEntryNo <> 0 then
            Request.Add('incomingDocumentEntryNo', IncomingEntryNo);

        DataObject := Fixture.Data(Fixture.Dispatch("Message Type ori"::"Storage.Attachment.CreateFromStaging", Request));
        LibraryAssert.AreEqual('IncomingDocument', Fixture.ReadText(DataObject, 'target'), 'The IncomingDocument branch succeeded.');
        LibraryAssert.IsFalse(Staging.Exists(StagingId), 'Successful dispatch consumed its own staging row.');
    end;

    local procedure CreateIssue371DocumentAttachment(var CustomerNo: Code[20]) DataObject: JsonObject
    var
        Request: JsonObject;
        StagingId: Guid;
    begin
        Fixture.InitializeStorage();
        CustomerNo := Fixture.CreateCustomers(1, 'X371').Get(1);
        StagingId := Stage('X371 customer attachment', 'X371.txt');
        Request := RecordRequest(StagingId, CustomerNo);
        Request.Add('target', 'DocumentAttachment');

        DataObject := Fixture.Data(Fixture.Dispatch("Message Type ori"::"Storage.Attachment.CreateFromStaging", Request));
        LibraryAssert.AreEqual('DocumentAttachment', Fixture.ReadText(DataObject, 'target'), 'The DocumentAttachment branch succeeded.');
        LibraryAssert.IsFalse(Staging.Exists(StagingId), 'Successful dispatch consumed its own staging row.');
    end;

    local procedure AssertAllAnswerFieldsInHelp(DataObject: JsonObject)
    var
        Contract: Interface "Msg Contract ori";
        Response: JsonObject;
        FieldsToken: JsonToken;
        FieldToken: JsonToken;
        FieldName: Text;
        Matches: Integer;
    begin
        Contract := "Message Type ori"::"Storage.Attachment.CreateFromStaging";
        LibraryAssert.IsTrue(Contract.GetResponse(Response), 'The registered response chapter exists.');
        LibraryAssert.IsTrue(Response.Get('fields', FieldsToken), 'The response chapter declares its fields.');
        foreach FieldName in DataObject.Keys() do begin
            Matches := 0;
            foreach FieldToken in FieldsToken.AsArray() do
                if Fixture.ReadText(FieldToken.AsObject(), 'name') = FieldName then
                    Matches += 1;
            LibraryAssert.AreEqual(1, Matches, FieldName + ' from the success answer is described exactly once.');
        end;
    end;

    local procedure CheckAttachmentResponseHelp(LanguageId: Integer)
    var
        Contract: Interface "Msg Contract ori";
        DirectResponse: JsonObject;
        HelpResponse: JsonObject;
        Request: JsonObject;
        Token: JsonToken;
        Row: JsonToken;
        SavedLanguage: Integer;
    begin
        // [GIVEN] The registered contract and a caller requesting only its response chapter.
        Fixture.InitializeStorage();
        Contract := "Message Type ori"::"Storage.Attachment.CreateFromStaging";
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        LibraryAssert.IsTrue(Contract.GetResponse(DirectResponse), 'The registered response chapter exists.');
        GlobalLanguage(SavedLanguage);
        Request.ReadFrom('{"messageTypes":["Storage.Attachment.CreateFromStaging"],"chapters":["response"]}');
        Request.Add('lcid', LanguageId);

        // [WHEN] Help.Implementation.Get resolves the same registered type through the public dispatcher.
        HelpResponse := Fixture.Dispatch("Message Type ori"::"Help.Implementation.Get", Request);

        // [THEN] Both surfaces declare each field exactly once with its wire type and English target scope.
        AssertAttachmentResponseFields(DirectResponse);
        LibraryAssert.IsTrue(HelpResponse.Get('result', Token), 'Public help returns result rows.');
        LibraryAssert.AreEqual(1, Token.AsArray().Count(), 'Exactly one message type was requested.');
        Token.AsArray().Get(0, Row);
        LibraryAssert.AreEqual('Success', Fixture.ReadText(Row.AsObject(), 'status'), 'The help row succeeds.');
        LibraryAssert.IsTrue(Row.AsObject().Get('response', Token), 'Public help contains the response chapter.');
        AssertAttachmentResponseFields(Token.AsObject());
    end;

    local procedure AssertAttachmentResponseFields(Response: JsonObject)
    begin
        AssertResponseField(Response, 'tableId', 'integer', 'Only for DocumentAttachment.');
        AssertResponseField(Response, 'no', 'string', 'Only for DocumentAttachment.');
        AssertResponseField(Response, 'documentType', 'string', 'Only for DocumentAttachment.');
        AssertResponseField(Response, 'attachmentId', 'integer', 'Only for DocumentAttachment.');
        AssertResponseField(Response, 'lineNo', 'integer', 'The host record line number for DocumentAttachment; the Incoming Document attachment line number for IncomingDocument.');
    end;

    local procedure AssertResponseField(Response: JsonObject; FieldName: Text; FieldType: Text; DescriptionPart: Text)
    var
        FieldsToken: JsonToken;
        FieldToken: JsonToken;
        Field: JsonObject;
        Matches: Integer;
    begin
        LibraryAssert.IsTrue(Response.Get('fields', FieldsToken), 'Response fields exist.');
        foreach FieldToken in FieldsToken.AsArray() do begin
            Field := FieldToken.AsObject();
            if Fixture.ReadText(Field, 'name') = FieldName then begin
                Matches += 1;
                LibraryAssert.AreEqual(FieldType, Fixture.ReadText(Field, 'type'), FieldName + ' wire type');
                LibraryAssert.IsTrue(Fixture.ReadText(Field, 'description').Contains(DescriptionPart), FieldName + ' English target scope');
            end;
        end;
        LibraryAssert.AreEqual(1, Matches, FieldName + ' is described exactly once.');
    end;

    local procedure AssertWriteContract(TypeName: Text; MessageType: Enum "Message Type ori")
    var
        Contract: Codeunit "Storage Contract Parts ori";
        MsgInterface: Interface "Msg Interface ori";
        Effect: JsonObject;
        Token: JsonToken;
    begin
        Effect := Contract.GetEffect(TypeName);
        Effect.Get('effect', Token);
        LibraryAssert.AreEqual('write', Token.AsValue().AsText(), TypeName + ' is a write type.');
        Effect.Get('permissionSet', Token);
        LibraryAssert.AreEqual('BIFROST Attach ori', Token.AsValue().AsText(), TypeName + ' needs the write permission set.');
        LibraryAssert.AreNotEqual('', Contract.GetOverview(TypeName), TypeName + ' has an overview.');
        LibraryAssert.IsTrue(Contract.GetParameters(TypeName).Count() >= 4, TypeName + ' documents its parameters.');
        LibraryAssert.IsTrue(Contract.GetErrors(TypeName).Count() >= 4, TypeName + ' documents its errors.');
        LibraryAssert.IsTrue(Contract.GetExamples(TypeName).Count() >= 1, TypeName + ' has examples.');
        MsgInterface := MessageType;
        LibraryAssert.AreEqual(Enum::"Msg Direction ori"::Inbound, MsgInterface.GetMessageDirection(), TypeName + ' is Inbound.');
    end;

    local procedure Stage(Content: Text; FileName: Text) StagingId: Guid
    var
        TempBlob: Codeunit "Temp Blob";
        OutStr: OutStream;
        InStr: InStream;
    begin
        TempBlob.CreateOutStream(OutStr, TextEncoding::UTF8);
        if Content <> '' then
            OutStr.WriteText(Content);
        TempBlob.CreateInStream(InStr);
        StagingId := Staging.Create(InStr, FileName, 'text/plain', 'Storage FromStaging 244 test');
        Commit();
    end;

    local procedure FileRequest(StagingId: Guid; Path: Text) Request: JsonObject
    begin
        Request.Add('storageCode', Fixture.StorageCode());
        Request.Add('path', Path);
        Request.Add('stagingId', Format(StagingId, 0, 4));
    end;

    local procedure RecordRequest(StagingId: Guid; CustomerNo: Code[20]) Request: JsonObject
    begin
        Request.Add('storageCode', Fixture.StorageCode());
        Request.Add('stagingId', Format(StagingId, 0, 4));
        Request.Add('tableId', Database::Customer);
        Request.Add('no', CustomerNo);
    end;

    local procedure AssertKeptAndRelease(StagingId: Guid)
    var
        TempBlob: Codeunit "Temp Blob";
    begin
        LibraryAssert.IsTrue(Staging.Exists(StagingId), 'The staging row is kept.');
        LibraryAssert.IsTrue(Staging.Take(StagingId, TempBlob), 'Owned cleanup of the kept row.');
        Commit();
    end;

    local procedure AssertRaised(MessageType: Enum "Message Type ori"; Request: JsonObject; ExpectedText: Text)
    begin
        asserterror Fixture.Dispatch(MessageType, Request);
        LibraryAssert.IsTrue(GetLastErrorText().Contains(ExpectedText), 'Expected "' + ExpectedText + '" in: ' + GetLastErrorText());
    end;

    local procedure AssertRefusedOn(Response: JsonObject; ParameterName: Text)
    var
        ResponseText: Text;
    begin
        LibraryAssert.AreEqual('Error', Fixture.ReadText(Response, 'status'), 'The call must be refused.');
        Response.WriteTo(ResponseText);
        LibraryAssert.IsTrue(ResponseText.Contains('"parameter":"' + ParameterName + '"'), 'The refusal names ' + ParameterName + ': ' + ResponseText);
    end;

    local procedure DeleteCustomer(CustomerNo: Code[20])
    var
        Customer: Record Customer;
        DocumentAttachment: Record "Document Attachment";
    begin
        DocumentAttachment.SetRange("Table ID", Database::Customer);
        DocumentAttachment.SetRange("No.", CustomerNo);
        DocumentAttachment.DeleteAll(true);
        if Customer.Get(CustomerNo) then
            Customer.Delete(true);
        Commit();
    end;
}
