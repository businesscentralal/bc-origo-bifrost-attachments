namespace Origo.Bifrost.Attachments.Test;

using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.TestLibraries.Utilities;
using System.Text;
using System.Utilities;

/// <summary>Story #277: upload size boundaries through the public dispatcher, using tiny chunks and synthetic near-limit metadata.</summary>
codeunit 96288 "Storage Upload 277 Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        LibraryAssert: Codeunit "Library Assert";

    /// <summary>AC1/AC2: an oversized JSON number is refused in English before a session exists.</summary>
    [Test]
    procedure AC01_DeclaredAboveMaximumEnglish()
    begin
        VerifyDeclaredRefusal(1033, false);
    end;

    /// <summary>AC1/AC2: the refusal and next step are Icelandic.</summary>
    [Test]
    procedure AC01_DeclaredAboveMaximumIcelandic()
    begin
        VerifyDeclaredRefusal(1039, false);
    end;

    /// <summary>AC2: a numeric string also reaches the size guard without Integer overflow.</summary>
    [Test]
    procedure AC02_DeclaredNumericStringAboveMaximum()
    begin
        VerifyDeclaredRefusal(1033, true);
    end;

    /// <summary>AC1/AC2: adding one byte to the maximum stores no chunk and permits status and abort.</summary>
    [Test]
    procedure AC01_CumulativeAboveMaximumEnglish()
    begin
        VerifyAppendRefusal(1033, false);
    end;

    /// <summary>AC1/AC2: cumulative refusal is localized and cleanup remains usable.</summary>
    [Test]
    procedure AC01_CumulativeAboveMaximumIcelandic()
    begin
        VerifyAppendRefusal(1039, false);
    end;

    /// <summary>AC1: an oversized replacement preserves the original chunk and counters.</summary>
    [Test]
    procedure AC01_ReplacementRefusalPreservesChunk()
    begin
        VerifyAppendRefusal(1033, true);
    end;

    /// <summary>AC2: the exact declared maximum fits the released Integer field.</summary>
    [Test]
    procedure AC02_ExactDeclaredMaximumAccepted()
    var
        Session: Record "Storage Upload Session ori";
        UploadMgt: Codeunit "Storage Upload Mgt ori";
        UploadId: Guid;
    begin
        // [GIVEN/WHEN] A file declaration at the supported boundary, without a large blob.
        UploadId := BeginSession(UploadMgt.MaxUploadBytes(), 1033);
        Session.ReadIsolation := IsolationLevel::ReadCommitted;
        Session.Get(UploadId);
        // [THEN] The maximum survives the narrowing conversion and the session can be removed.
        LibraryAssert.AreEqual(UploadMgt.MaxUploadBytes(), Session."Declared Size", 'Exact maximum must be accepted.');
        AbortSession(UploadId, 1033);
    end;

    /// <summary>AC2: the last byte up to the maximum is accepted.</summary>
    [Test]
    procedure AC02_ExactCumulativeMaximumAccepted()
    begin
        VerifyAcceptedAppend(false, false);
    end;

    /// <summary>AC2: replacing a sequence at the maximum does not count its old bytes twice.</summary>
    [Test]
    procedure AC02_ReplacementAtMaximumAccepted()
    begin
        VerifyAcceptedAppend(true, false);
    end;

    /// <summary>AC2: replacing with fewer bytes reduces the total at the boundary.</summary>
    [Test]
    procedure AC02_SmallerReplacementAccepted()
    begin
        VerifyAcceptedAppend(true, true);
    end;

    /// <summary>AC2: max + 1 is calculated as BigInteger and the check returns a structured refusal.</summary>
    [Test]
    procedure AC02_BigIntegerCheckBoundary()
    var
        TempArgument: Record "Message Argument ori" temporary;
        UploadMgt: Codeunit "Storage Upload Mgt ori";
        Reader: Codeunit "Storage Request Reader ori";
        UploadBytes: BigInteger;
    begin
        // Assumption: direct check coverage supplements dispatcher tests without a 2 GiB fixture.
        TempArgument.Init();
        TempArgument."Type" := "Message Type ori"::"Storage.Upload.Begin";
        TempArgument.Insert(true);
        UploadBytes := UploadMgt.MaxUploadBytes();
        LibraryAssert.IsTrue(UploadMgt.CheckUploadSize(TempArgument, 'declaredSize', UploadBytes), 'Exact boundary accepted.');
        UploadBytes += 1;
        LibraryAssert.IsFalse(UploadMgt.CheckUploadSize(TempArgument, 'declaredSize', UploadBytes), 'Maximum + 1 refused.');
        LibraryAssert.IsTrue(Reader.RespondIfErrors(TempArgument), 'Collected refusal must be returned.');
        LibraryAssert.AreEqual('LimitExceeded', ReadText(TempArgument.GetResponseJson(), 'code'), 'Stable error code.');
    end;

    /// <summary>AC4: negative declarations retain their validation error.</summary>
    [Test]
    procedure AC04_NegativeDeclarationRefused()
    begin
        VerifyInvalidDeclaration('-1', 'InvalidParameter');
    end;

    /// <summary>AC4: fractions remain invalid rather than being rounded.</summary>
    [Test]
    procedure AC04_FractionDeclarationRefused()
    begin
        VerifyInvalidDeclaration('1.5', 'InvalidParameterFormat');
    end;

    local procedure VerifyDeclaredRefusal(LanguageId: Integer; AsString: Boolean)
    var
        Session: Record "Storage Upload Session ori";
        Chunk: Record "Storage Upload Chunk ori";
        UploadMgt: Codeunit "Storage Upload Mgt ori";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        DeclaredSize: BigInteger;
        SessionCount: Integer;
        ChunkCount: Integer;
    begin
        // [GIVEN] Counts before the public request; no storage connector is involved.
        Session.ReadIsolation := IsolationLevel::ReadCommitted;
        Chunk.ReadIsolation := IsolationLevel::ReadCommitted;
        SessionCount := Session.Count();
        ChunkCount := Chunk.Count();
        DeclaredSize := UploadMgt.MaxUploadBytes();
        DeclaredSize += 1;
        RequestJson.Add('fileName', 'X277-limit.txt');
        if AsString then
            RequestJson.Add('declaredSize', Format(DeclaredSize, 0, 9))
        else
            RequestJson.Add('declaredSize', DeclaredSize);
        // [WHEN] A declaration that previously could not fit Integer is dispatched.
        ResponseJson := Dispatch("Message Type ori"::"Storage.Upload.Begin", RequestJson, LanguageId);
        // [THEN] No session or chunk was stored and both refusal fields are localized.
        AssertLimit(ResponseJson, 'declaredSize', LanguageId);
        LibraryAssert.AreEqual(SessionCount, Session.Count(), 'A refused begin must not create a session.');
        LibraryAssert.AreEqual(ChunkCount, Chunk.Count(), 'A refused begin must not create a chunk.');
    end;

    local procedure VerifyAppendRefusal(LanguageId: Integer; Replacing: Boolean)
    var
        Session: Record "Storage Upload Session ori";
        Chunk: Record "Storage Upload Chunk ori";
        UploadMgt: Codeunit "Storage Upload Mgt ori";
        UploadId: Guid;
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        PreviousContent: Text;
    begin
        // [GIVEN] One actual byte and synthetic near-limit metadata (never assemble this fixture).
        UploadId := BeginSession(0, LanguageId);
        AssertSuccess(Append(UploadId, 1, 'x', LanguageId));
        SetReceivedSize(UploadId, UploadMgt.MaxUploadBytes());
        if Replacing then
            PreviousContent := ChunkContent(UploadId, 1);
        // [WHEN] A new byte, or a two-byte replacement of the original byte, would exceed the cap.
        if Replacing then
            ResponseJson := Append(UploadId, 1, 'xy', LanguageId)
        else
            ResponseJson := Append(UploadId, 2, 'y', LanguageId);
        // [THEN] The session and its original chunk are unchanged and available for cleanup.
        AssertLimit(ResponseJson, 'contentBase64', LanguageId);
        Session.ReadIsolation := IsolationLevel::ReadCommitted;
        Chunk.ReadIsolation := IsolationLevel::ReadCommitted;
        Session.Get(UploadId);
        LibraryAssert.AreEqual(UploadMgt.MaxUploadBytes(), Session."Received Size", 'Refusal must preserve the total.');
        LibraryAssert.AreEqual(1, Session."Chunk Count", 'Refusal must preserve the count.');
        LibraryAssert.AreEqual(Session.Status::Open, Session.Status, 'Refusal must keep the session open.');
        Chunk.SetRange("Upload Id", UploadId);
        LibraryAssert.AreEqual(1, Chunk.Count(), 'No extra chunk may be stored.');
        if Replacing then
            LibraryAssert.AreEqual(PreviousContent, ChunkContent(UploadId, 1), 'Refused replacement must preserve bytes.');
        RequestJson.Add('uploadId', Format(UploadId, 0, 4));
        AssertSuccess(Dispatch("Message Type ori"::"Storage.Upload.Status", RequestJson, LanguageId));
        AbortSession(UploadId, LanguageId);
    end;

    local procedure VerifyAcceptedAppend(Replacing: Boolean; Smaller: Boolean)
    var
        Session: Record "Storage Upload Session ori";
        UploadMgt: Codeunit "Storage Upload Mgt ori";
        UploadId: Guid;
        ExpectedSize: Integer;
    begin
        // [GIVEN] Only tiny physical chunks; near-limit total is synthetic metadata.
        UploadId := BeginSession(0, 1033);
        if Smaller then
            AssertSuccess(Append(UploadId, 1, 'xy', 1033))
        else
            AssertSuccess(Append(UploadId, 1, 'x', 1033));
        ExpectedSize := UploadMgt.MaxUploadBytes();
        if Replacing then
            SetReceivedSize(UploadId, ExpectedSize)
        else
            SetReceivedSize(UploadId, ExpectedSize - 1);
        // [WHEN] Append or replace with one byte at the supported boundary.
        if Replacing then
            AssertSuccess(Append(UploadId, 1, 'z', 1033))
        else
            AssertSuccess(Append(UploadId, 2, 'z', 1033));
        if Smaller then
            ExpectedSize -= 1;
        // [THEN] Only the replacement's new content counts toward the maximum.
        Session.ReadIsolation := IsolationLevel::ReadCommitted;
        Session.Get(UploadId);
        LibraryAssert.AreEqual(ExpectedSize, Session."Received Size", 'Accepted total must match byte arithmetic.');
        if Replacing then
            LibraryAssert.AreEqual(1, Session."Chunk Count", 'Replacement must not add a chunk.');
        AbortSession(UploadId, 1033);
    end;

    local procedure VerifyInvalidDeclaration(DeclaredSize: Text; ExpectedCode: Text)
    var
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
    begin
        RequestJson.Add('fileName', 'X277-invalid.txt');
        RequestJson.Add('declaredSize', DeclaredSize);
        ResponseJson := Dispatch("Message Type ori"::"Storage.Upload.Begin", RequestJson, 1033);
        LibraryAssert.AreEqual('Error', ReadText(ResponseJson, 'status'), 'Invalid declaration must be refused.');
        LibraryAssert.AreEqual(ExpectedCode, ReadText(ResponseJson, 'code'), 'Existing validation code must be preserved.');
    end;

    local procedure BeginSession(DeclaredSize: Integer; LanguageId: Integer) UploadId: Guid
    var
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        Token: JsonToken;
    begin
        RequestJson.Add('fileName', 'X277-limit.txt');
        RequestJson.Add('declaredSize', DeclaredSize);
        ResponseJson := Dispatch("Message Type ori"::"Storage.Upload.Begin", RequestJson, LanguageId);
        AssertSuccess(ResponseJson);
        ResponseJson.Get('data', Token);
        Evaluate(UploadId, ReadText(Token.AsObject(), 'uploadId'));
    end;

    local procedure Append(UploadId: Guid; SequenceNo: Integer; ContentText: Text; LanguageId: Integer): JsonObject
    var
        Base64Convert: Codeunit "Base64 Convert";
        RequestJson: JsonObject;
    begin
        RequestJson.Add('uploadId', Format(UploadId, 0, 4));
        RequestJson.Add('sequence', SequenceNo);
        RequestJson.Add('contentBase64', Base64Convert.ToBase64(ContentText, TextEncoding::UTF8));
        exit(Dispatch("Message Type ori"::"Storage.Upload.Append", RequestJson, LanguageId));
    end;

    local procedure SetReceivedSize(UploadId: Guid; ReceivedSize: Integer)
    var
        Session: Record "Storage Upload Session ori";
    begin
        Session.ReadIsolation := IsolationLevel::ReadCommitted;
        Session.Get(UploadId);
        Session."Received Size" := ReceivedSize;
        Session.Modify();
    end;

    local procedure AbortSession(UploadId: Guid; LanguageId: Integer)
    var
        Session: Record "Storage Upload Session ori";
        Chunk: Record "Storage Upload Chunk ori";
        RequestJson: JsonObject;
    begin
        RequestJson.Add('uploadId', Format(UploadId, 0, 4));
        AssertSuccess(Dispatch("Message Type ori"::"Storage.Upload.Abort", RequestJson, LanguageId));
        Session.ReadIsolation := IsolationLevel::ReadCommitted;
        Chunk.ReadIsolation := IsolationLevel::ReadCommitted;
        LibraryAssert.IsFalse(Session.Get(UploadId), 'Abort must delete the session.');
        Chunk.SetRange("Upload Id", UploadId);
        LibraryAssert.IsTrue(Chunk.IsEmpty(), 'Abort must delete its chunks.');
    end;

    local procedure ChunkContent(UploadId: Guid; SequenceNo: Integer): Text
    var
        Chunk: Record "Storage Upload Chunk ori";
        TempBlob: Codeunit "Temp Blob";
        Base64Convert: Codeunit "Base64 Convert";
        ContentOutStream: OutStream;
        ContentInStream: InStream;
    begin
        Chunk.ReadIsolation := IsolationLevel::ReadCommitted;
        Chunk.Get(UploadId, SequenceNo);
        TempBlob.CreateOutStream(ContentOutStream);
        Chunk.AppendContentTo(ContentOutStream);
        TempBlob.CreateInStream(ContentInStream);
        exit(Base64Convert.ToBase64(ContentInStream));
    end;

    local procedure Dispatch(MessageType: Enum "Message Type ori"; RequestJson: JsonObject; LanguageId: Integer): JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        Confirmation: Codeunit "Storage Test Confirmation ori";
    begin
        exit(Confirmation.Dispatch(Dispatcher, MessageType, RequestJson, LanguageId, false));
    end;

    local procedure AssertLimit(ResponseJson: JsonObject; ParameterName: Text; LanguageId: Integer)
    begin
        LibraryAssert.AreEqual('Error', ReadText(ResponseJson, 'status'), 'Refusal status.');
        LibraryAssert.AreEqual('LimitExceeded', ReadText(ResponseJson, 'code'), 'Stable limit code.');
        LibraryAssert.AreEqual(ParameterName, ReadText(ResponseJson, 'parameter'), 'Offending parameter.');
        LibraryAssert.AreEqual('2147483648', ReadText(ResponseJson, 'received'), 'BigInteger total without overflow.');
        if LanguageId = 1039 then begin
            LibraryAssert.AreEqual('í mesta lagi 2147483647 bæti í hverri skrá', ReadText(ResponseJson, 'expected'), 'Icelandic expected limit.');
            LibraryAssert.AreEqual('Heildarstærð upphleðslu (2147483648 bæti) er yfir hámarkinu 2147483647 bæti.', ReadText(ResponseJson, 'error'), 'Icelandic refusal.');
            LibraryAssert.IsTrue(ReadText(ResponseJson, 'nextStep').Contains('Skiptu skránni'), 'Icelandic next step.');
        end else begin
            LibraryAssert.AreEqual('at most 2147483647 bytes per file', ReadText(ResponseJson, 'expected'), 'English expected limit.');
            LibraryAssert.AreEqual('The total upload size (2147483648 bytes) exceeds the maximum of 2147483647 bytes.', ReadText(ResponseJson, 'error'), 'English refusal.');
            LibraryAssert.IsTrue(ReadText(ResponseJson, 'nextStep').Contains('Split the file'), 'English next step.');
        end;
        LibraryAssert.IsTrue(ReadText(ResponseJson, 'nextStep').Contains('Storage.Upload.Abort'), 'Cleanup guidance.');
    end;

    local procedure AssertSuccess(ResponseJson: JsonObject)
    begin
        LibraryAssert.AreEqual('Success', ReadText(ResponseJson, 'status'), 'Expected successful upload operation: ' + ReadText(ResponseJson, 'error'));
    end;

    local procedure ReadText(Value: JsonObject; PropertyName: Text): Text
    var
        Token: JsonToken;
    begin
        if Value.Get(PropertyName, Token) then
            if Token.IsValue() then
                exit(Token.AsValue().AsText());
        exit('');
    end;
}
