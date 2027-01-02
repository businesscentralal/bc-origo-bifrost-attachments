namespace Origo.Bifrost.Attachments.Test;

using Microsoft.EServices.EDocument;
using Microsoft.Foundation.Attachment;
using Microsoft.Sales.Customer;
using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.Text;

/// <summary>
/// Tests that the storage message types answer bad requests the way every Bifröst message type
/// does: <c>status</c> = <c>Error</c> with a stable <c>code</c>, the request <c>parameter</c>
/// concerned, the value <c>received</c>, what was <c>expected</c> and a <c>nextStep</c>, with every
/// problem of a request reported at once. Also covers the 240 MiB single-call content limit and
/// the chunk size an upload session advertises.
/// </summary>
codeunit 96212 "Storage Error Response Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        LibraryAssert: Codeunit System.TestLibraries.Utilities."Library Assert";
        MockCodeTok: Label 'MOCK', Locked = true;
        DisabledCodeTok: Label 'BIFTS-OFF', Locked = true;
        TestCustNoTok: Label 'BIFTS-ERR-TST', Locked = true;

    [Test]
    procedure FileGet_NoStorageCodeNoPath_ReportsBothMissing()
    var
        TempArgument: Record "Message Argument ori" temporary;
        RequestJson: JsonObject;
        Parameters: List of [Text];
    begin
        // [SCENARIO] Every missing value is reported in one answer, not only the first.
        Initialize();

        // [WHEN] Storage.File.Get runs with neither storageCode nor path
        ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"Storage.File.Get", RequestJson);

        // [THEN] MultipleErrors lists both, each as MissingParameter
        AssertErrorCode(TempArgument, 'MultipleErrors');
        Parameters := ErrorParameters(TempArgument, 'MissingParameter');
        LibraryAssert.AreEqual(2, Parameters.Count(), 'Both missing parameters should be reported.');
        LibraryAssert.IsTrue(Parameters.Contains('storageCode'), 'storageCode should be reported missing.');
        LibraryAssert.IsTrue(Parameters.Contains('path'), 'path should be reported missing.');
    end;

    [Test]
    procedure FileGet_UnknownStorageCode_ReturnsRecordNotFoundWithNextStep()
    var
        TempArgument: Record "Message Argument ori" temporary;
        RequestJson: JsonObject;
    begin
        // [SCENARIO] An unknown storage code is RecordNotFound and points to Storage.Account.List.
        Initialize();
        RequestJson.Add('storageCode', 'BIFTS-NONE');
        RequestJson.Add('path', 'a.txt');

        ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"Storage.File.Get", RequestJson);

        AssertErrorAnswer(TempArgument, 'RecordNotFound', 'storageCode');
        LibraryAssert.AreEqual('BIFTS-NONE', ReadText(TempArgument.GetResponseJson(), 'received'), 'The received code should be echoed.');
        LibraryAssert.IsTrue(ReadText(TempArgument.GetResponseJson(), 'nextStep').Contains('Storage.Account.List'), 'The next step should name Storage.Account.List.');
    end;

    [Test]
    procedure FileGet_DisabledConnection_ReturnsPreconditionFailed()
    var
        TempArgument: Record "Message Argument ori" temporary;
        RequestJson: JsonObject;
    begin
        // [SCENARIO] A disabled connection is a precondition, not a missing record.
        Initialize();
        RequestJson.Add('storageCode', DisabledCodeTok);
        RequestJson.Add('path', 'a.txt');

        ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"Storage.File.Get", RequestJson);

        AssertErrorAnswer(TempArgument, 'PreconditionFailed', 'storageCode');
    end;

    [Test]
    procedure FileGet_DotDotPath_ReturnsInvalidParameter()
    var
        TempArgument: Record "Message Argument ori" temporary;
        RequestJson: JsonObject;
    begin
        // [SCENARIO] A path that walks out of the connection's base path is refused before any storage call.
        Initialize();
        RequestJson.Add('storageCode', MockCodeTok);
        RequestJson.Add('path', 'invoices/../../secret.txt');

        ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"Storage.File.Get", RequestJson);

        AssertErrorAnswer(TempArgument, 'InvalidParameter', 'path');
        LibraryAssert.AreEqual('invoices/../../secret.txt', ReadText(TempArgument.GetResponseJson(), 'received'), 'The rejected path should be echoed.');
    end;

    [Test]
    procedure FileCreate_NotBase64_ReturnsInvalidParameterFormat()
    var
        TempArgument: Record "Message Argument ori" temporary;
        RequestJson: JsonObject;
    begin
        // [SCENARIO] Content that is not base64 is a format error on contentBase64, and nothing is stored.
        Initialize();
        RequestJson.Add('storageCode', MockCodeTok);
        RequestJson.Add('path', 'bad.txt');
        RequestJson.Add('contentBase64', '@@ not base64 @@');

        ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"Storage.File.Create", RequestJson);

        AssertErrorAnswer(TempArgument, 'InvalidParameterFormat', 'contentBase64');
        LibraryAssert.AreEqual('@@ not base64 @@', ReadText(TempArgument.GetResponseJson(), 'received'), 'Malformed content identifies the bounded received value.');
    end;

    [Test]
    procedure UploadAppend_ThreeBadValues_ReportsAllTogether()
    var
        TempArgument: Record "Message Argument ori" temporary;
        RequestJson: JsonObject;
    begin
        // [SCENARIO] A malformed uploadId, a text sequence and a missing chunk are all reported at once.
        Initialize();
        RequestJson.Add('uploadId', 'not-a-guid');
        RequestJson.Add('sequence', 'abc');

        ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"Storage.Upload.Append", RequestJson);

        AssertErrorCode(TempArgument, 'MultipleErrors');
        LibraryAssert.IsTrue(ErrorParameters(TempArgument, 'InvalidParameterFormat').Contains('uploadId'), 'uploadId should be a format error.');
        LibraryAssert.IsTrue(ErrorParameters(TempArgument, 'InvalidParameterFormat').Contains('sequence'), 'sequence should be a format error.');
        LibraryAssert.IsTrue(ErrorParameters(TempArgument, 'MissingParameter').Contains('contentBase64'), 'contentBase64 should be reported missing.');
    end;

    [Test]
    procedure UploadAppend_FractionalSequence_ReturnsInvalidParameterFormat()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Base64Convert: Codeunit "Base64 Convert";
        RequestJson: JsonObject;
        UploadId: Text;
    begin
        // [SCENARIO] Boundary: 1.5 is a number but not an integer, so it never falls back to 1 or 0.
        Initialize();
        UploadId := BeginUpload();
        RequestJson.Add('uploadId', UploadId);
        RequestJson.Add('sequence', 1.5);
        RequestJson.Add('contentBase64', Base64Convert.ToBase64('x'));

        ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"Storage.Upload.Append", RequestJson);

        AssertErrorAnswer(TempArgument, 'InvalidParameterFormat', 'sequence');
    end;

    [Test]
    procedure UploadAppend_SequenceBelowOne_RefusedAndNothingStored()
    var
        Chunk: Record "Storage Upload Chunk ori";
        TempArgument: Record "Message Argument ori" temporary;
        Base64Convert: Codeunit "Base64 Convert";
        RequestJson: JsonObject;
        Sequences: List of [Integer];
        SequenceNo: Integer;
        UploadId: Text;
        UploadGuid: Guid;
    begin
        // [SCENARIO] #357: chunks are numbered from 1; 0 and negative numbers are refused and nothing is stored.
        Initialize();
        UploadId := BeginUpload();
        Evaluate(UploadGuid, UploadId);
        Sequences.Add(0);
        Sequences.Add(-1);

        foreach SequenceNo in Sequences do begin
            Clear(TempArgument);
            TempArgument.DeleteAll();
            Clear(RequestJson);
            RequestJson.Add('uploadId', UploadId);
            RequestJson.Add('sequence', SequenceNo);
            RequestJson.Add('contentBase64', Base64Convert.ToBase64('x'));

            ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"Storage.Upload.Append", RequestJson);

            AssertErrorAnswer(TempArgument, 'InvalidParameter', 'sequence');
            LibraryAssert.AreEqual(Format(SequenceNo, 0, 9), ReadText(TempArgument.GetResponseJson(), 'received'), 'The refusal names the sequence sent.');
            LibraryAssert.AreNotEqual('', ReadText(TempArgument.GetResponseJson(), 'nextStep'), 'The refusal says what to do.');
        end;

        Chunk.SetRange("Upload Id", UploadGuid);
        LibraryAssert.RecordIsEmpty(Chunk);
    end;

    [Test]
    procedure UploadAppend_ZeroSequenceAndNoContent_ReportsBoth_1039()
    var
        TempArgument: Record "Message Argument ori" temporary;
        RequestJson: JsonObject;
        ResponseText: Text;
    begin
        // [SCENARIO] #357: the range problem is collected with the other problems, in the language of the call.
        Initialize();
        RequestJson.Add('uploadId', BeginUpload());
        RequestJson.Add('sequence', '0');

        ExecuteTypeWithRequestInLanguage(TempArgument, TempArgument."Type"::"Storage.Upload.Append", RequestJson, 1039);

        AssertErrorCode(TempArgument, 'MultipleErrors');
        LibraryAssert.IsTrue(ErrorParameters(TempArgument, 'InvalidParameter').Contains('sequence'), 'sequence is out of range.');
        LibraryAssert.IsTrue(ErrorParameters(TempArgument, 'MissingParameter').Contains('contentBase64'), 'contentBase64 is missing.');
        TempArgument.GetResponseJson().WriteTo(ResponseText);
        LibraryAssert.IsTrue(ResponseText.Contains('Bútar eru númeraðir frá 1.'), 'Icelandic refusal: ' + ResponseText);
        LibraryAssert.IsTrue(ResponseText.Contains('Númeraðu bútana 1, 2, 3'), 'Icelandic next step: ' + ResponseText);
    end;

    [Test]
    procedure UploadAppend_DigitStringSequence_IsAccepted()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Base64Convert: Codeunit "Base64 Convert";
        RequestJson: JsonObject;
        UploadId: Text;
    begin
        // [SCENARIO] Like Foundation's readers, an integer may arrive as a JSON number or a string of digits.
        Initialize();
        UploadId := BeginUpload();
        RequestJson.Add('uploadId', UploadId);
        RequestJson.Add('sequence', '1');
        RequestJson.Add('contentBase64', Base64Convert.ToBase64('x'));

        ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"Storage.Upload.Append", RequestJson);

        LibraryAssert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'A digit string should be read as an integer.');
    end;

    [Test]
    procedure UploadBegin_NegativeDeclaredSize_ReturnsInvalidParameter()
    var
        TempArgument: Record "Message Argument ori" temporary;
        RequestJson: JsonObject;
    begin
        // [SCENARIO] Boundary: a negative size is well-formed but not allowed.
        Initialize();
        RequestJson.Add('storageCode', MockCodeTok);
        RequestJson.Add('fileName', 'neg.txt');
        RequestJson.Add('declaredSize', -1);

        ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"Storage.Upload.Begin", RequestJson);

        AssertErrorAnswer(TempArgument, 'InvalidParameter', 'declaredSize');
    end;

    [Test]
    procedure UploadBegin_Session_AdvertisesLargestChunk()
    var
        TempArgument: Record "Message Argument ori" temporary;
        RequestJson: JsonObject;
        DataObject: JsonObject;
        Token: JsonToken;
    begin
        // [SCENARIO] Every chunk is one billable message, so the session asks for the largest chunk one call can carry.
        Initialize();
        RequestJson.Add('storageCode', MockCodeTok);
        RequestJson.Add('fileName', 'big.bin');

        ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"Storage.Upload.Begin", RequestJson);

        TempArgument.GetResponseJson().Get('data', Token);
        DataObject := Token.AsObject();
        DataObject.Get('chunkSizeHint', Token);
        LibraryAssert.AreEqual(251658240, Token.AsValue().AsInteger(), 'chunkSizeHint should be 240 MiB.');
        DataObject.Get('maxChunkBytes', Token);
        LibraryAssert.AreEqual(251658240, Token.AsValue().AsInteger(), 'maxChunkBytes should be 240 MiB.');
    end;

    [Test]
    procedure ContentLimit_ExactlyMaximum_IsAcceptedOneByteMoreIsNot()
    var
        Reader: Codeunit "Storage Request Reader ori";
    begin
        // [SCENARIO] Boundary of the single-call limit: 240 MiB fits, one byte more does not.
        // Direct call: building a 240 MiB request in a test is not practical.
        Initialize();
        LibraryAssert.IsTrue(Reader.IsWithinContentLimit(Reader.MaxContentBytes()), 'Exactly 240 MiB should fit in one call.');
        LibraryAssert.IsFalse(Reader.IsWithinContentLimit(Reader.MaxContentBytes() + 1), 'One byte over 240 MiB should not fit.');
        LibraryAssert.AreEqual(251658240, Reader.MaxContentBytes(), 'The limit should be 240 MiB.');
    end;

    [Test]
    procedure UploadStatus_UnknownUploadId_ReturnsRecordNotFound()
    var
        TempArgument: Record "Message Argument ori" temporary;
        RequestJson: JsonObject;
    begin
        // [SCENARIO] A well-formed uploadId that names no session is RecordNotFound with a next step.
        Initialize();
        RequestJson.Add('uploadId', Format(CreateGuid(), 0, 4));

        ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"Storage.Upload.Status", RequestJson);

        AssertErrorAnswer(TempArgument, 'RecordNotFound', 'uploadId');
        LibraryAssert.IsTrue(ReadText(TempArgument.GetResponseJson(), 'nextStep').Contains('Storage.Upload.Begin'), 'The next step should name Storage.Upload.Begin.');
    end;

    [Test]
    procedure Offload_UnknownTargetAndNoSystemId_ReportsBoth()
    var
        TempArgument: Record "Message Argument ori" temporary;
        RequestJson: JsonObject;
    begin
        // [SCENARIO] A wrong target and a missing systemId are reported together.
        Initialize();
        RequestJson.Add('target', 'Picture');
        RequestJson.Add('storageCode', MockCodeTok);

        ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"Storage.Attachment.Offload", RequestJson);

        AssertErrorCode(TempArgument, 'MultipleErrors');
        LibraryAssert.IsTrue(ErrorParameters(TempArgument, 'InvalidParameter').Contains('target'), 'target should be reported invalid.');
        LibraryAssert.IsTrue(ErrorParameters(TempArgument, 'MissingParameter').Contains('systemId'), 'systemId should be reported missing.');
    end;

    [Test]
    procedure Offload_UnknownSystemId_ReturnsRecordNotFound()
    var
        TempArgument: Record "Message Argument ori" temporary;
        RequestJson: JsonObject;
    begin
        // [SCENARIO] An attachment that does not exist is RecordNotFound on systemId.
        Initialize();
        RequestJson.Add('target', 'DocumentAttachment');
        RequestJson.Add('systemId', Format(CreateGuid(), 0, 4));
        RequestJson.Add('storageCode', MockCodeTok);

        ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"Storage.Attachment.Offload", RequestJson);

        AssertErrorAnswer(TempArgument, 'RecordNotFound', 'systemId');
    end;

    [Test]
    procedure Restore_AttachmentNotOffloaded_ReturnsPreconditionFailed()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Base64Convert: Codeunit "Base64 Convert";
        CreateJson: JsonObject;
        RestoreJson: JsonObject;
        SystemId: Text;
    begin
        // [SCENARIO] Restoring an attachment that still holds its content is a precondition failure.
        Initialize();

        // [GIVEN] An attachment on the test customer with inline content
        CreateJson.Add('tableId', Database::Customer);
        CreateJson.Add('no', TestCustNoTok);
        CreateJson.Add('fileName', 'inline.txt');
        CreateJson.Add('content', Base64Convert.ToBase64('inline'));
        ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"Storage.Attachment.CreateForRecord", CreateJson);
        SystemId := ReadDataText(TempArgument, 'systemId');

        // [WHEN] It is restored
        RestoreJson.Add('target', 'DocumentAttachment');
        RestoreJson.Add('systemId', SystemId);
        ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"Storage.Attachment.Restore", RestoreJson);

        // [THEN] PreconditionFailed on systemId
        AssertErrorAnswer(TempArgument, 'PreconditionFailed', 'systemId');
    end;

    [Test]
    procedure CreateForRecord_TextTableId_ReturnsInvalidParameterFormat()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Base64Convert: Codeunit "Base64 Convert";
        RequestJson: JsonObject;
    begin
        // [SCENARIO] A table id that is not an integer never falls back to "no table given".
        Initialize();
        RequestJson.Add('tableId', 'Customer');
        RequestJson.Add('no', TestCustNoTok);
        RequestJson.Add('fileName', 'x.txt');
        RequestJson.Add('content', Base64Convert.ToBase64('x'));

        ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"Storage.Attachment.CreateForRecord", RequestJson);

        AssertErrorAnswer(TempArgument, 'InvalidParameterFormat', 'tableId');
    end;

    /// <summary>Verifies missing resources in English through all affected message handlers.</summary>
    [Test]
    procedure MissingStoragePaths_English_AreSafeAndActionable()
    begin
        AssertMissingStoragePaths(1033, 'The storage file or folder "/missing.txt/" was not found.');
    end;

    /// <summary>Verifies missing resources in Icelandic without exposing private provider paths.</summary>
    [Test]
    procedure MissingStoragePaths_Icelandic_AreSafeAndActionable()
    begin
        AssertMissingStoragePaths(1039, 'Geymsluskráin eða mappan "/missing.txt/" fannst ekki.');
    end;

    /// <summary>Verifies a provider failure against an existing source remains a translated provider error.</summary>
    [Test]
    procedure ExistingSource_ProviderFailure_RemainsBusinessCentralError()
    var
        TempArgument: Record "Message Argument ori" temporary;
        MockState: Codeunit "Storage Mock State";
        RequestJson: JsonObject;
    begin
        Initialize();
        MockState.PutFile('source.txt', 'eA==');
        MockState.FailNextWrite();
        RequestJson.Add('storageCode', MockCodeTok);
        RequestJson.Add('sourcePath', 'source.txt');
        RequestJson.Add('targetPath', 'target.txt');
        ExecuteTypeWithRequestInLanguage(TempArgument, TempArgument."Type"::"Storage.File.Copy", RequestJson, 1039);
        AssertErrorAnswer(TempArgument, 'BusinessCentralError', 'sourcePath');
        LibraryAssert.AreEqual('Geymsluveitan gat ekki lokið aðgerðinni.', ReadText(TempArgument.GetResponseJson(), 'error'), 'Provider refusal must be localized.');
        LibraryAssert.IsFalse(MockState.HasFile('target.txt'), 'Failed copy must not create a destination.');
    end;

    local procedure AssertMissingStoragePaths(LanguageId: Integer; ExpectedMessage: Text)
    var
        StorageSetup: Record "Storage Setup ori";
        Types: List of [Enum "Message Type ori"];
        MessageType: Enum "Message Type ori";
    begin
        Initialize();
        StorageSetup.Get(MockCodeTok);
        StorageSetup."Base Path" := 'private-base';
        StorageSetup.Modify();
        Types.Add(MessageType::"Storage.File.Copy");
        Types.Add(MessageType::"Storage.File.Delete");
        Types.Add(MessageType::"Storage.File.Get");
        Types.Add(MessageType::"Storage.Directory.Delete");
        Types.Add(MessageType::"Storage.Attachment.CreateLinked");
        Types.Add(MessageType::"DataExchange.Definition.Import");
        foreach MessageType in Types do
            AssertMissingStoragePath(LanguageId, MessageType, ExpectedMessage);
    end;

    local procedure AssertMissingStoragePath(LanguageId: Integer; MessageType: Enum "Message Type ori"; ExpectedMessage: Text)
    var
        TempArgument: Record "Message Argument ori" temporary;
        RequestJson: JsonObject;
        ResponseText: Text;
        ParameterName: Text;
    begin
        ParameterName := 'path';
        RequestJson.Add('storageCode', MockCodeTok);
        if MessageType = MessageType::"Storage.File.Copy" then begin
            ParameterName := 'sourcePath';
            RequestJson.Add('targetPath', 'new-target.txt');
        end;
        RequestJson.Add(ParameterName, '/missing.txt/');
        if MessageType = MessageType::"Storage.Attachment.CreateLinked" then
            RequestJson.Add('fileName', 'missing.txt');
        ExecuteTypeWithRequestInLanguage(TempArgument, MessageType, RequestJson, LanguageId);
        AssertErrorAnswer(TempArgument, 'RecordNotFound', ParameterName);
        LibraryAssert.AreEqual('/missing.txt/', ReadText(TempArgument.GetResponseJson(), 'received'), 'Return the caller path exactly.');
        LibraryAssert.AreEqual(ExpectedMessage, ReadText(TempArgument.GetResponseJson(), 'error'), 'Missing resource message must be translated.');
        LibraryAssert.IsTrue(ReadText(TempArgument.GetResponseJson(), 'nextStep').Contains('Storage.File.Exists'), 'Missing resource needs a usable next step.');
        TempArgument.GetResponseJson().WriteTo(ResponseText);
        LibraryAssert.IsFalse(ResponseText.Contains('private-base'), 'Base path must not leak.');
        LibraryAssert.IsFalse(ResponseText.Contains('private-account'), 'Account must not leak.');
        LibraryAssert.IsFalse(ResponseText.Contains('404'), 'Raw connector status must not leak.');
    end;

    // ————— Helpers —————

    /// <summary>Checks localized filename refusals through dispatch while preserving protocol fields.</summary>
    [Test]
    procedure Scenario_AC01_UploadFolder_BilingualRefusalPreservesKeys()
    begin
        // [SCENARIO] Invalid folder names produce localized prose with stable error keys.
        Initialize();
        AssertLocalizedUploadRefusal(1033,
            'Parameter "fileName" must be a file name without folders or relative segments.',
            'a nonempty file name without slash or backslash');
        AssertLocalizedUploadRefusal(1039,
            'Færibreytan "fileName" verður að vera skráarheiti án mappa eða afstæðra slóðarhluta.',
            'skráarheiti sem er ekki tómt og inniheldur hvorki skástrik né bakskástrik');
    end;

    /// <summary>Checks that localized expected text retains the attachment target identifiers.</summary>
    [Test]
    procedure Scenario_AC01_UnknownTarget_BilingualExpectedPreservesTokens()
    begin
        // [SCENARIO] Only the conjunction between wire target names changes with language.
        Initialize();
        AssertLocalizedTarget(1033, 'DocumentAttachment or IncomingDocument');
        AssertLocalizedTarget(1039, 'DocumentAttachment eða IncomingDocument');
    end;

    /// <summary>Checks that upload success keys and stored filenames stay stable in both languages.</summary>
    [Test]
    procedure Scenario_AC02_UploadBegin_BilingualSuccessKeepsStoredFilename()
    begin
        // [SCENARIO] Localization does not change upload IDs, state tokens, or the persisted filename.
        Initialize();
        AssertLocalizedUploadSuccess(1033);
        AssertLocalizedUploadSuccess(1039);
    end;

    local procedure AssertLocalizedUploadRefusal(LanguageId: Integer; ExpectedMessage: Text; ExpectedValue: Text)
    var
        TempArgument: Record "Message Argument ori" temporary;
        UploadSession: Record "Storage Upload Session ori";
        RequestJson: JsonObject;
        BeforeCount: Integer;
    begin
        // [GIVEN] A configured mock backend and an invalid file name containing a folder.
        BeforeCount := UploadSession.Count();
        RequestJson.Add('storageCode', MockCodeTok);
        RequestJson.Add('fileName', 'folder/file.txt');
        // [WHEN] Dispatching a real upload begin request in the requested language.
        ExecuteTypeWithRequestInLanguage(TempArgument, TempArgument."Type"::"Storage.Upload.Begin", RequestJson, LanguageId);
        // [THEN] The refusal is translated, keys are stable, and no session was created.
        AssertErrorAnswer(TempArgument, 'InvalidParameter', 'fileName');
        LibraryAssert.AreEqual(ExpectedMessage, ReadText(TempArgument.GetResponseJson(), 'error'), 'Localized refusal mismatch.');
        LibraryAssert.AreEqual(ExpectedValue, ReadText(TempArgument.GetResponseJson(), 'expected'), 'Localized expected value mismatch.');
        LibraryAssert.AreEqual('folder/file.txt', ReadText(TempArgument.GetResponseJson(), 'received'), 'The received filename must remain unchanged.');
        LibraryAssert.AreEqual(BeforeCount, UploadSession.Count(), 'An invalid name must not create an upload session.');
    end;

    local procedure AssertLocalizedTarget(LanguageId: Integer; ExpectedValue: Text)
    var
        TempArgument: Record "Message Argument ori" temporary;
        RequestJson: JsonObject;
    begin
        // [GIVEN] An unknown target and a valid identifier to isolate the target refusal.
        RequestJson.Add('storageCode', MockCodeTok);
        RequestJson.Add('target', 'Picture');
        RequestJson.Add('systemId', Format(CreateGuid(), 0, 4));
        // [WHEN] Dispatching a real attachment offload request in the requested language.
        ExecuteTypeWithRequestInLanguage(TempArgument, TempArgument."Type"::"Storage.Attachment.Offload", RequestJson, LanguageId);
        // [THEN] Protocol target names and error keys stay stable in the localized response.
        AssertErrorAnswer(TempArgument, 'InvalidParameter', 'target');
        LibraryAssert.AreEqual(ExpectedValue, ReadText(TempArgument.GetResponseJson(), 'expected'), 'Expected target names must retain their wire spelling.');
        LibraryAssert.AreEqual('Picture', ReadText(TempArgument.GetResponseJson(), 'received'), 'The received target must not be translated.');
    end;

    local procedure AssertLocalizedUploadSuccess(LanguageId: Integer)
    var
        TempArgument: Record "Message Argument ori" temporary;
        UploadSession: Record "Storage Upload Session ori";
        RequestJson: JsonObject;
        UploadId: Guid;
        SavedLanguageId: Integer;
    begin
        // [GIVEN] A valid filename for the mock backend.
        RequestJson.Add('storageCode', MockCodeTok);
        RequestJson.Add('fileName', 'localized.txt');
        SavedLanguageId := GlobalLanguage();
        GlobalLanguage(LanguageId);
        // [WHEN] Dispatching an upload begin request in either language.
        ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"Storage.Upload.Begin", RequestJson);
        GlobalLanguage(SavedLanguageId);
        // [THEN] A real session exists and the stable success payload identifies it.
        LibraryAssert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'Success is a protocol token.');
        Evaluate(UploadId, ReadDataText(TempArgument, 'uploadId'));
        UploadSession.SetLoadFields("File Name", Status);
        UploadSession.Get(UploadId);
        LibraryAssert.AreEqual('localized.txt', UploadSession."File Name", 'The persisted filename must remain unchanged.');
        LibraryAssert.AreEqual(UploadSession.Status::Open, UploadSession.Status, 'The session must be open.');
        LibraryAssert.AreEqual(MockCodeTok, ReadDataText(TempArgument, 'storageCode'), 'storageCode is a protocol key.');
    end;

    [Test]
    procedure DiscoveryDescription_English_UsesSourceText()
    begin
        AssertFileGetDiscovery(1033,
            'Downloads a file from the configured storage connection and returns its content as base64.',
            'Downloads one file from a storage connection and returns its content as base64; it does not attach the file to any Business Central record.');
    end;

    [Test]
    procedure DiscoveryDescription_Icelandic_UsesTranslation()
    begin
        AssertFileGetDiscovery(1039,
            'Sækir skrá úr uppsettri geymslutengingu og skilar innihaldi hennar sem base64.',
            'Sækir eina skrá úr geymslutengingu og skilar innihaldi hennar sem base64; tengir skrána ekki við neina Business Central færslu.');
    end;

    local procedure AssertFileGetDiscovery(LanguageId: Integer; ExpectedDescription: Text; ExpectedSelection: Text)
    var
        MsgInterface: Interface "Msg Interface ori";
        Discovery: Interface "Msg Discovery ori";
        Description: Text;
        Selection: Text;
        SavedLanguageId: Integer;
    begin
        // [GIVEN] Real registered production interfaces and a requested locale.
        MsgInterface := Enum::"Message Type ori"::"Storage.File.Get";
        Discovery := Enum::"Message Type ori"::"Storage.File.Get";
        SavedLanguageId := GlobalLanguage();
        GlobalLanguage(LanguageId);
        // [WHEN] Reading the actual discovery prose, without a provider call.
        Description := MsgInterface.GetDescription();
        Selection := Discovery.GetSelectionDescription();
        GlobalLanguage(SavedLanguageId);
        // [THEN] Exact translations are returned; English fallback fails the Icelandic test.
        LibraryAssert.AreEqual(ExpectedDescription, Description, 'Discovery description must match the requested language.');
        LibraryAssert.AreEqual(ExpectedSelection, Selection, 'Selection description must match the requested language.');
    end;

    /// <summary>Issue 360: DeclaredSize refusal includes localized recovery guidance and preserves state.</summary>
    [Test]
    procedure Issue360_DeclaredSize_English()
    begin
        AssertIssue360DeclaredSize(1033);
    end;

    /// <summary>Issue 360: DeclaredSize refusal includes localized recovery guidance and preserves state.</summary>
    [Test]
    procedure Issue360_DeclaredSize_Icelandic()
    begin
        AssertIssue360DeclaredSize(1039);
    end;

    /// <summary>Issue 360: Skip refusal includes localized recovery guidance and preserves state.</summary>
    [Test]
    procedure Issue360_Skip_English()
    begin
        AssertIssue360Skip(1033);
    end;

    /// <summary>Issue 360: Skip refusal includes localized recovery guidance and preserves state.</summary>
    [Test]
    procedure Issue360_Skip_Icelandic()
    begin
        AssertIssue360Skip(1039);
    end;

    /// <summary>Issue 360: IncomingEntry refusal includes localized recovery guidance and preserves state.</summary>
    [Test]
    procedure Issue360_IncomingEntry_English()
    begin
        AssertIssue360IncomingEntry(1033);
    end;

    /// <summary>Issue 360: IncomingEntry refusal includes localized recovery guidance and preserves state.</summary>
    [Test]
    procedure Issue360_IncomingEntry_Icelandic()
    begin
        AssertIssue360IncomingEntry(1039);
    end;

    /// <summary>Issue 360: Target refusal includes localized recovery guidance and preserves state.</summary>
    [Test]
    procedure Issue360_Target_English()
    begin
        AssertIssue360Target(1033);
    end;

    /// <summary>Issue 360: Target refusal includes localized recovery guidance and preserves state.</summary>
    [Test]
    procedure Issue360_Target_Icelandic()
    begin
        AssertIssue360Target(1039);
    end;

    /// <summary>Issue 360: a caller with the real Full role gets the same numeric recovery guidance.</summary>
    [Test]
    [TestPermissions(TestPermissions::Restrictive)]
    procedure Issue360_DeclaredSize_Restricted()
    var
        TempArgument: Record "Message Argument ori" temporary;
        LowerPermissions: Codeunit "Library - Lower Permissions";
        RequestJson: JsonObject;
    begin
        LowerPermissions.StopLoggingNAVPermissions();
        Initialize();
        LowerPermissions.StartLoggingNAVPermissions();
        LowerPermissions.SetExactPermissionSet('Storage238 Test ori');
        LowerPermissions.AddPermissionSet('BIFROST Full ori');
        RequestJson.Add('fileName', 'negative.txt');
        RequestJson.Add('declaredSize', -1);
        ExecuteTypeWithRequestInLanguage(TempArgument, TempArgument."Type"::"Storage.Upload.Begin", RequestJson, 1039);
        LowerPermissions.StopLoggingNAVPermissions();
        AssertIssue360Number(TempArgument, 'declaredSize', 1039);
    end;

    local procedure AssertIssue360DeclaredSize(LanguageId: Integer)
    var
        TempArgument: Record "Message Argument ori" temporary;
        UploadSession: Record "Storage Upload Session ori";
        RequestJson: JsonObject;
        BeforeCount: Integer;
    begin
        Initialize();
        BeforeCount := UploadSession.Count();
        RequestJson.Add('fileName', 'negative.txt');
        RequestJson.Add('declaredSize', -1);
        ExecuteTypeWithRequestInLanguage(TempArgument, TempArgument."Type"::"Storage.Upload.Begin", RequestJson, LanguageId);
        AssertIssue360Number(TempArgument, 'declaredSize', LanguageId);
        LibraryAssert.AreEqual(BeforeCount, UploadSession.Count(), 'A refused size must not create a session.');
    end;

    local procedure AssertIssue360Skip(LanguageId: Integer)
    var
        TempArgument: Record "Message Argument ori" temporary;
        RequestJson: JsonObject;
    begin
        Initialize();
        RequestJson.Add('tableId', Database::Customer);
        RequestJson.Add('no', TestCustNoTok);
        RequestJson.Add('skip', -1);
        ExecuteTypeWithRequestInLanguage(TempArgument, TempArgument."Type"::"Storage.Attachment.ListForRecord", RequestJson, LanguageId);
        AssertIssue360Number(TempArgument, 'skip', LanguageId);
    end;

    local procedure AssertIssue360IncomingEntry(LanguageId: Integer)
    var
        TempArgument: Record "Message Argument ori" temporary;
        IncomingDocument: Record "Incoming Document";
        RequestJson: JsonObject;
        BeforeCount: Integer;
    begin
        Initialize();
        BeforeCount := IncomingDocument.Count();
        RequestJson.Add('storageCode', MockCodeTok);
        RequestJson.Add('path', 'negative.txt');
        RequestJson.Add('fileName', 'negative.txt');
        RequestJson.Add('incomingDocumentEntryNo', -1);
        ExecuteTypeWithRequestInLanguage(TempArgument, TempArgument."Type"::"Storage.Attachment.CreateLinked", RequestJson, LanguageId);
        AssertIssue360Number(TempArgument, 'incomingDocumentEntryNo', LanguageId);
        LibraryAssert.AreEqual(BeforeCount, IncomingDocument.Count(), 'A refused entry number must not create a document.');
    end;

    local procedure AssertIssue360Target(LanguageId: Integer)
    var
        TempArgument: Record "Message Argument ori" temporary;
        DocumentAttachment: Record "Document Attachment";
        IncomingDocument: Record "Incoming Document";
        UploadSession: Record "Storage Upload Session ori";
        RequestJson: JsonObject;
        UploadId: Guid;
        BeforeCount: Integer;
        BeforeIncomingCount: Integer;
        ExpectedNextStep: Text;
        ExpectedValue: Text;
        ExpectedError: Text;
    begin
        Initialize();
        Evaluate(UploadId, BeginUpload());
        BeforeCount := DocumentAttachment.Count();
        BeforeIncomingCount := IncomingDocument.Count();
        RequestJson.Add('uploadId', Format(UploadId, 0, 4));
        RequestJson.Add('target', 'Elsewhere');
        ExecuteTypeWithRequestInLanguage(TempArgument, TempArgument."Type"::"Storage.Upload.CommitToRecord", RequestJson, LanguageId);
        AssertErrorAnswer(TempArgument, 'InvalidParameter', 'target');
        LibraryAssert.AreEqual('Elsewhere', ReadText(TempArgument.GetResponseJson(), 'received'), 'The received target stays unchanged.');
        ExpectedNextStep := 'Send DocumentAttachment or IncomingDocument as the attachment target.';
        ExpectedValue := 'DocumentAttachment or IncomingDocument';
        ExpectedError := 'Parameter "target" has value "Elsewhere", which is not an attachment target.';
        if LanguageId = 1039 then begin
            ExpectedNextStep := 'Sendu DocumentAttachment eða IncomingDocument sem áfangastað viðhengis.';
            ExpectedValue := 'DocumentAttachment eða IncomingDocument';
            ExpectedError := 'Færibreytan "target" hefur gildið "Elsewhere", sem er ekki viðhengjamarkmið.';
        end;
        LibraryAssert.AreEqual(ExpectedValue, ReadText(TempArgument.GetResponseJson(), 'expected'), 'The expected target names stay unchanged.');
        LibraryAssert.AreEqual(ExpectedError, ReadText(TempArgument.GetResponseJson(), 'error'), 'The target error text stays unchanged.');
        LibraryAssert.AreEqual(ExpectedNextStep, ReadText(TempArgument.GetResponseJson(), 'nextStep'), 'The target refusal must explain recovery in the requested language.');
        LibraryAssert.AreEqual(BeforeCount, DocumentAttachment.Count(), 'A refused target must not create an attachment.');
        LibraryAssert.AreEqual(BeforeIncomingCount, IncomingDocument.Count(), 'A refused target must not create an incoming document.');
        UploadSession.Get(UploadId);
        LibraryAssert.AreEqual(UploadSession.Status::Open, UploadSession.Status, 'A refused target must leave the session open.');
        Clear(RequestJson);
        RequestJson.Add('uploadId', Format(UploadId, 0, 4));
        ExecuteTypeWithRequestInLanguage(TempArgument, TempArgument."Type"::"Storage.Upload.Abort", RequestJson, LanguageId);
        LibraryAssert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'Clean up the open upload through its public entry point.');
    end;

    local procedure AssertIssue360Number(var TempArgument: Record "Message Argument ori" temporary; ParameterName: Text; LanguageId: Integer)
    var
        ExpectedNextStep: Text;
        ExpectedValue: Text;
        ExpectedError: Text;
        NextStepEnglishTok: Label 'Send "%1" as an integer of 0 or more.', Locked = true;
        NextStepIcelandicTok: Label 'Sendu "%1" sem heiltölu, 0 eða hærri.', Locked = true;
        ErrorEnglishTok: Label 'Parameter "%1" has value -1, but it cannot be negative.', Locked = true;
        ErrorIcelandicTok: Label 'Færibreyta "%1" hefur gildið -1 en það má ekki vera neikvætt.', Locked = true;
    begin
        AssertErrorAnswer(TempArgument, 'InvalidParameter', ParameterName);
        ExpectedValue := '0 or more';
        ExpectedNextStep := StrSubstNo(NextStepEnglishTok, ParameterName);
        ExpectedError := StrSubstNo(ErrorEnglishTok, ParameterName);
        if LanguageId = 1039 then begin
            ExpectedValue := '0 eða meira';
            ExpectedNextStep := StrSubstNo(NextStepIcelandicTok, ParameterName);
            ExpectedError := StrSubstNo(ErrorIcelandicTok, ParameterName);
        end;
        LibraryAssert.AreEqual('-1', ReadText(TempArgument.GetResponseJson(), 'received'), 'The rejected number stays unchanged.');
        LibraryAssert.AreEqual(ExpectedValue, ReadText(TempArgument.GetResponseJson(), 'expected'), 'The expected range stays unchanged.');
        LibraryAssert.AreEqual(ExpectedError, ReadText(TempArgument.GetResponseJson(), 'error'), 'The error text stays unchanged.');
        LibraryAssert.AreEqual(ExpectedNextStep, ReadText(TempArgument.GetResponseJson(), 'nextStep'), 'A negative number refusal must explain recovery in the requested language.');
    end;

    local procedure Initialize()
    var
        StorageSetup: Record "Storage Setup ori";
        Customer: Record Customer;
        MockState: Codeunit "Storage Mock State";
    begin
        MockState.Reset();
        StorageSetup.SetFilter(Code, '%1|%2', MockCodeTok, DisabledCodeTok);
        StorageSetup.DeleteAll();
        InsertSetup(MockCodeTok, true);
        InsertSetup(DisabledCodeTok, false);
        if not Customer.Get(TestCustNoTok) then begin
            Customer.Init();
            Customer."No." := TestCustNoTok;
            Customer.Insert();
        end;
    end;

    local procedure InsertSetup(StorageCode: Code[20]; IsEnabled: Boolean)
    var
        StorageSetup: Record "Storage Setup ori";
    begin
        StorageSetup.Init();
        StorageSetup."Code" := StorageCode;
        StorageSetup.Description := 'Mock storage connection';
        StorageSetup."Storage Type" := StorageSetup."Storage Type"::"Test Mock";
        StorageSetup.Enabled := IsEnabled;
        StorageSetup.Insert();
    end;

    local procedure BeginUpload(): Text
    var
        TempArgument: Record "Message Argument ori" temporary;
        RequestJson: JsonObject;
    begin
        RequestJson.Add('storageCode', MockCodeTok);
        RequestJson.Add('fileName', 'seq.txt');
        ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"Storage.Upload.Begin", RequestJson);
        exit(ReadDataText(TempArgument, 'uploadId'));
    end;

    local procedure AssertErrorAnswer(var TempArgument: Record "Message Argument ori" temporary; ExpectedCode: Text; ExpectedParameter: Text)
    begin
        AssertErrorCode(TempArgument, ExpectedCode);
        LibraryAssert.AreEqual(ExpectedParameter, ReadText(TempArgument.GetResponseJson(), 'parameter'), 'The error should name the parameter.');
    end;

    local procedure AssertErrorCode(var TempArgument: Record "Message Argument ori" temporary; ExpectedCode: Text)
    var
        ResponseJson: JsonObject;
    begin
        ResponseJson := TempArgument.GetResponseJson();
        LibraryAssert.AreEqual('Error', ReadText(ResponseJson, 'status'), 'The call should answer with an error response.');
        LibraryAssert.AreEqual(ExpectedCode, ReadText(ResponseJson, 'code'), 'Unexpected error code.');
        LibraryAssert.IsFalse(ResponseJson.Contains('callstack'), 'No call stack may reach the caller.');
    end;

    local procedure ErrorParameters(var TempArgument: Record "Message Argument ori" temporary; ErrorCode: Text) Parameters: List of [Text]
    var
        Token: JsonToken;
        EntryToken: JsonToken;
    begin
        if not TempArgument.GetResponseJson().Get('errors', Token) then
            exit;
        foreach EntryToken in Token.AsArray() do
            if ReadText(EntryToken.AsObject(), 'code') = ErrorCode then
                Parameters.Add(ReadText(EntryToken.AsObject(), 'parameter'));
    end;

    local procedure ExecuteTypeWithRequest(var TempArgument: Record "Message Argument ori" temporary; MessageType: Enum "Message Type ori"; RequestJson: JsonObject)
    var
        Dispatcher: Codeunit "Dispatcher ori";
        TestConfirmation: Codeunit "Storage Test Confirmation ori";
        ResponseJson: JsonObject;
    begin
        ResponseJson := TestConfirmation.Dispatch(Dispatcher, MessageType, RequestJson, 0, false);
        Clear(TempArgument);
        TempArgument.Init();
        TempArgument."Type" := MessageType;
        TempArgument.Insert(true);
        TempArgument.SetResponseJson(ResponseJson);
    end;

    local procedure ExecuteTypeWithRequestInLanguage(var TempArgument: Record "Message Argument ori" temporary; MessageType: Enum "Message Type ori"; RequestJson: JsonObject; LanguageId: Integer)
    var
        Dispatcher: Codeunit "Dispatcher ori";
        TestConfirmation: Codeunit "Storage Test Confirmation ori";
        ResponseJson: JsonObject;
    begin
        // EnqueueAndProcess applies LanguageId. Execute resets the session to Foundation setup's default language.
        ResponseJson := TestConfirmation.Dispatch(Dispatcher, MessageType, RequestJson, LanguageId, false);
        Clear(TempArgument);
        TempArgument.Init();
        TempArgument."Type" := MessageType;
        TempArgument.Insert(true);
        TempArgument.SetResponseJson(ResponseJson);
    end;

    local procedure ReadDataText(var TempArgument: Record "Message Argument ori" temporary; PropertyName: Text): Text
    var
        Token: JsonToken;
    begin
        TempArgument.GetResponseJson().Get('data', Token);
        exit(ReadText(Token.AsObject(), PropertyName));
    end;

    local procedure ReadText(JsonObj: JsonObject; PropertyName: Text): Text
    var
        Token: JsonToken;
    begin
        if not JsonObj.Get(PropertyName, Token) then
            exit('');
        if Token.AsValue().IsNull() then
            exit('');
        exit(Token.AsValue().AsText());
    end;
}
