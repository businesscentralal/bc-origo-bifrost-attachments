namespace Origo.Bifrost.Attachments.Test;

using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.TestLibraries.Utilities;
using System.Utilities;

/// <summary>Issue 214: Storage.File.CopyToStaging copies one storage file into one Foundation staging row.</summary>
codeunit 96280 "Storage CopyToStaging 214 ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Fixture: Codeunit "DataExch Fixture ori";
        LibraryAssert: Codeunit "Library Assert";

    /// <summary>AC01: a stored file becomes exactly one staging row; the storage file is unchanged.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC01_CopiesFileToStaging()
    begin
        CheckCopy(1033);
    end;

    /// <summary>AC01 again in 1039 (tests run twice, once per language).</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC01_CopiesFileToStaging_1039()
    begin
        CheckCopy(1039);
    end;

    /// <summary>AC02: an unknown storage code is refused and no staging row is created.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC02_UnknownStorageCode_RecordNotFound()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        Fixture.InitializeStorage();
        Request.Add('storageCode', 'X214-NOT-CONFIGURED');
        Request.Add('path', 'in/a.bin');
        Response := Fixture.Dispatch("Message Type ori"::"Storage.File.CopyToStaging", Request);
        Fixture.AssertRefusal(Response, 'RecordNotFound', 'storageCode');
        LibraryAssert.AreEqual('', Fixture.ReadText(Response, 'stagingId'), 'No staging id on a refusal.');
    end;

    /// <summary>AC02: a missing file is refused as RecordNotFound on path.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC02_MissingFile_RecordNotFound()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        Fixture.InitializeStorage();
        Request.Add('storageCode', Fixture.StorageCode());
        Request.Add('path', 'in/missing214.bin');
        Response := Fixture.Dispatch("Message Type ori"::"Storage.File.CopyToStaging", Request);
        Fixture.AssertRefusal(Response, 'RecordNotFound', 'path');
        LibraryAssert.AreEqual('', Fixture.ReadText(Response, 'stagingId'), 'No staging id on a refusal.');
    end;

    /// <summary>AC02: a request without path is refused before any read.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC02_MissingPath_MissingParameter()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        Fixture.InitializeStorage();
        Request.Add('storageCode', Fixture.StorageCode());
        Response := Fixture.Dispatch("Message Type ori"::"Storage.File.CopyToStaging", Request);
        Fixture.AssertRefusal(Response, 'MissingParameter', 'path');
    end;

    /// <summary>AC03: a file over the limit is refused with LimitExceeded and no row is created.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC03_OverLimit_LimitExceeded()
    var
        StorageSetup: Record "Storage Setup ori";
        TempArgument: Record "Message Argument ori" temporary;
        MockState: Codeunit "Storage Mock State";
        RequestMgt: Codeunit "Storage Request Mgt ori";
        Connector: Interface "Storage Connector ori";
        Response: JsonObject;
    begin
        Fixture.InitializeStorage();
        StorageSetup.Get(Fixture.StorageCode());
        MockState.PutFile('in/big214.bin', Fixture.Encode('0123456789A'));
        TempArgument.Init();
        TempArgument.Type := TempArgument.Type::"Storage.File.CopyToStaging";
        TempArgument.Insert(true);
        Connector := Enum::"Storage Type ori"::"Test Mock";

        RequestMgt.ExecuteCopyToStaging(TempArgument, StorageSetup, Connector, 'in/big214.bin', '', 10);

        Response := TempArgument.GetResponseJson();
        Fixture.AssertRefusal(Response, 'LimitExceeded', 'path');
        LibraryAssert.AreEqual('', Fixture.ReadText(Response, 'stagingId'), 'No staging id on a refusal.');
        LibraryAssert.IsTrue(MockState.HasFile('in/big214.bin'), 'The storage file stays.');
        // exactly at the limit is staged
        Clear(TempArgument);
        TempArgument.Init();
        TempArgument.Type := TempArgument.Type::"Storage.File.CopyToStaging";
        TempArgument.Insert(true);
        RequestMgt.ExecuteCopyToStaging(TempArgument, StorageSetup, Connector, 'in/big214.bin', '', 11);
        Response := TempArgument.GetResponseJson();
        LibraryAssert.AreEqual('Success', Fixture.ReadText(Response, 'status'), 'A file exactly at the limit is staged.');
    end;

    /// <summary>AC04: the contract is complete: parameters, response, errors, effect, workflow, help.</summary>
    [Test]
    procedure Scenario_AC04_ContractIsComplete()
    var
        Contract: Codeunit "Storage Contract Parts ori";
        Guide: Codeunit "Storage Contract Guide ori";
        Workflow: JsonObject;
        Notes: Text;
        Effect: JsonObject;
        Token: JsonToken;
    begin
        LibraryAssert.AreEqual(3, Contract.GetParameters('Storage.File.CopyToStaging').Count(), 'storageCode, path and contentType.');
        LibraryAssert.AreEqual(5, GetFieldCount(Contract.GetResponse('Storage.File.CopyToStaging')), 'stagingId, size, contentType, fileName and nextStep.');
        LibraryAssert.IsTrue(Contract.GetErrors('Storage.File.CopyToStaging').Count() >= 3, 'RecordNotFound, LimitExceeded and MissingParameter are documented.');
        Effect := Contract.GetEffect('Storage.File.CopyToStaging');
        LibraryAssert.IsTrue(Effect.Get('effect', Token), 'An effect is declared.');
        LibraryAssert.AreEqual('write', Token.AsValue().AsText(), 'The effect is write.');
        LibraryAssert.IsTrue(Guide.GetWorkflow('Storage.File.CopyToStaging', Workflow), 'A workflow chapter exists.');
        LibraryAssert.IsTrue(Guide.GetNotes('Storage.File.CopyToStaging', Notes), 'Notes exist.');
        LibraryAssert.AreNotEqual('', Contract.GetOverview('Storage.File.CopyToStaging'), 'An overview exists.');
        LibraryAssert.IsTrue(Contract.GetExamples('Storage.File.CopyToStaging').Count() >= 1, 'Examples exist.');
    end;

    /// <summary>Issue 379 AC01: the help example answers the same nextStep as the call in 1033.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC01_Example379_NextStepEqualsAnswer()
    var
        ExampleData: JsonObject;
        ActualData: JsonObject;
    begin
        // [GIVEN] the first help example read in 1033
        // [WHEN] its request is dispatched in 1033 with the test's own storage code
        RunExample379(ExampleData, ActualData);

        // [THEN] the example shows the answered nextStep
        LibraryAssert.AreEqual(Fixture.ReadText(ActualData, 'nextStep'), Fixture.ReadText(ExampleData, 'nextStep'), 'The example nextStep is the answered nextStep.');
    end;

    /// <summary>Issue 379 AC02: the help example stays English in 1039.</summary>
    [Test]
    procedure Scenario_AC02_Example379_NextStepEnglishIn1039()
    var
        EnglishRequest: JsonObject;
        EnglishData: JsonObject;
        IcelandicRequest: JsonObject;
        IcelandicData: JsonObject;
    begin
        // [GIVEN] the example read in 1033
        ReadExample379(1033, EnglishRequest, EnglishData);

        // [WHEN] it is read in 1039
        ReadExample379(1039, IcelandicRequest, IcelandicData);

        // [THEN] the nextStep is the same, non-empty text
        LibraryAssert.AreNotEqual('', Fixture.ReadText(EnglishData, 'nextStep'), 'The example has a nextStep.');
        LibraryAssert.AreEqual(Fixture.ReadText(EnglishData, 'nextStep'), Fixture.ReadText(IcelandicData, 'nextStep'), 'Help examples stay English in 1039.');
    end;

    /// <summary>Issue 379 AC03: the example request gives the contentType its response shows.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC03_Example379_ContentTypeEqualsAnswer()
    var
        ExampleData: JsonObject;
        ActualData: JsonObject;
    begin
        // [WHEN] the example request is dispatched
        RunExample379(ExampleData, ActualData);

        // [THEN] the answered contentType is the one the example shows
        LibraryAssert.AreNotEqual('', Fixture.ReadText(ExampleData, 'contentType'), 'The example shows a contentType.');
        LibraryAssert.AreEqual(Fixture.ReadText(ExampleData, 'contentType'), Fixture.ReadText(ActualData, 'contentType'), 'The example contentType is the answered contentType.');
    end;

    local procedure ReadExample379(Lcid: Integer; var Request: JsonObject; var ResponseData: JsonObject)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Contract: JsonObject;
        Example: JsonObject;
        Token: JsonToken;
        SavedLanguageId: Integer;
    begin
        SavedLanguageId := GlobalLanguage();
        GlobalLanguage(Lcid);
        ContractMgt.GetContract(Enum::"Message Type ori"::"Storage.File.CopyToStaging", Contract);
        GlobalLanguage(SavedLanguageId);
        Contract.Get('examples', Token);
        Token.AsArray().Get(0, Token);
        Example := Token.AsObject();
        Example.Get('request', Token);
        Token.AsObject().Get('data', Token);
        Request := Token.AsObject();
        Example.Get('response', Token);
        Token.AsObject().Get('data', Token);
        ResponseData := Token.AsObject();
    end;

    local procedure RunExample379(var ExampleData: JsonObject; var ActualData: JsonObject)
    var
        MockState: Codeunit "Storage Mock State";
        Staging: Codeunit "Blob Staging ori";
        TestConfirmation: Codeunit "Storage Test Confirmation ori";
        Dispatcher: Codeunit "Dispatcher ori";
        TempBlob: Codeunit "Temp Blob";
        Request: JsonObject;
        Response: JsonObject;
        StagingId: Guid;
    begin
        ReadExample379(1033, Request, ExampleData);
        Fixture.InitializeStorage();
        MockState.PutFile(Fixture.ReadText(Request, 'path'), Fixture.Encode('attachments-379'));
        Request.Replace('storageCode', Fixture.StorageCode());

        Response := TestConfirmation.Dispatch(Dispatcher, "Message Type ori"::"Storage.File.CopyToStaging", Request, 1033, false);

        ActualData := Fixture.Data(Response);
        LibraryAssert.IsTrue(Evaluate(StagingId, Fixture.ReadText(ActualData, 'stagingId')), 'stagingId is a GUID.');
        LibraryAssert.IsTrue(Staging.Take(StagingId, TempBlob), 'Take consumes the row (owned cleanup).');
        MockState.RemoveFile(Fixture.ReadText(Request, 'path'));
        Fixture.CleanupStorage(CopyStr(Fixture.StorageCode(), 1, 20));
    end;

    local procedure GetFieldCount(Response: JsonObject): Integer
    var
        Token: JsonToken;
    begin
        if Response.Get('fields', Token) then
            exit(Token.AsArray().Count());
        if Response.Get('data', Token) then
            exit(Token.AsArray().Count());
        exit(-1);
    end;

    local procedure CheckCopy(Lcid: Integer)
    var
        MockState: Codeunit "Storage Mock State";
        Staging: Codeunit "Blob Staging ori";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
        Content: Text;
        Request: JsonObject;
        Response: JsonObject;
        DataObject: JsonObject;
        StagingId: Guid;
    begin
        // [GIVEN] a stored file in the mock connection
        Fixture.InitializeStorage();
        Content := 'attachments-214 payload ' + Format(Lcid);
        MockState.PutFile('in/payload214.pdf', Fixture.Encode(Content));
        Request.Add('storageCode', Fixture.StorageCode());
        Request.Add('path', 'in/payload214.pdf');
        Request.Add('contentType', 'application/pdf');
        Request.Add('lcid', Lcid);

        // [WHEN] it is copied to staging
        Response := Fixture.Dispatch("Message Type ori"::"Storage.File.CopyToStaging", Request);

        // [THEN] one staging row holds the same bytes; the storage file is unchanged
        DataObject := Fixture.Data(Response);
        LibraryAssert.IsTrue(Evaluate(StagingId, Fixture.ReadText(DataObject, 'stagingId')), 'stagingId is a GUID.');
        LibraryAssert.AreEqual(StrLen(Content), Fixture.ReadInt(DataObject, 'size'), 'size is the byte count.');
        LibraryAssert.AreEqual('payload214.pdf', Fixture.ReadText(DataObject, 'fileName'), 'fileName is the leaf name.');
        LibraryAssert.AreEqual('application/pdf', Fixture.ReadText(DataObject, 'contentType'), 'contentType is echoed.');
        LibraryAssert.AreNotEqual('', Fixture.ReadText(DataObject, 'nextStep'), 'nextStep names the consumers.');
        LibraryAssert.IsTrue(Staging.Exists(StagingId), 'The staging row exists for the caller.');
        LibraryAssert.IsTrue(MockState.HasFile('in/payload214.pdf'), 'The storage file stays.');
        LibraryAssert.AreEqual(Fixture.Encode(Content), MockState.GetFileContent('in/payload214.pdf'), 'The storage file is unchanged.');
        LibraryAssert.IsTrue(Staging.Take(StagingId, TempBlob), 'Take consumes the row (owned cleanup).');
        TempBlob.CreateInStream(InStr);
        InStr.ReadText(Content);
        LibraryAssert.AreEqual('attachments-214 payload ' + Format(Lcid), Content, 'The staged bytes equal the storage bytes.');
        LibraryAssert.IsFalse(Staging.Exists(StagingId), 'The row is gone after Take.');
    end;
}
