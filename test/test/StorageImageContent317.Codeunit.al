namespace Origo.Bifrost.Attachments.Test;

using Microsoft.Foundation.Attachment;
using Microsoft.Sales.Customer;
using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.Environment;
using System.TestLibraries.Utilities;
using System.Text;
using System.Utilities;

/// <summary>
/// Issue 317: content that is not a readable image under an image file name is refused with a structured error
/// on every route that imports a Document Attachment, instead of the raw platform error. Nothing is written.
/// The storage route uses the Mock connector; no real storage.
/// </summary>
codeunit 96296 "Storage Image Content 317 ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Fixture: Codeunit "DataExch Fixture ori";
        LibraryAssert: Codeunit "Library Assert";
        Staging: Codeunit "Blob Staging ori";
        MockState: Codeunit "Storage Mock State";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        PngBase64Tok: Label 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AAAAMBAQDJ/pLvAAAAAElFTkSuQmCC', Locked = true;
        TruncatedPngBase64Tok: Label 'iVBORw0KGgoAAAANSUhEUgAAAAE=', Locked = true;
        WebpBase64Tok: Label 'UklGRjwAAABXRUJQVlA4IDAAAADQAQCdASoBAAEAAgA0JaACdLoB+AADsAD+8MQL/yC5YXXI1/8gP+QH/ID/+PIAAAA=', Locked = true;
        PlainTextTok: Label 'This is plain text, not an image.', Locked = true;
        ImageExtensionsTok: Label 'png,jpg,jpeg,jpe,jfif,gif,bmp,dib,tif,tiff,ico,wmf,emf,art,cmx,cod,ief,pbm,pgm,pnm,pnz,ppm,ras,rf,rgb,wbmp,xbm,xpm,xwd', Locked = true;
        VersionDependentExtensionsTok: Label 'svg,svgz,webp,heic,heif,avif,hdp,jxr,wdp,jp2,jpx,jpm,jxl,pct,pic,pict,pnt,pntg,mac,qti,qtif,rp,tga,apng,cur,ai,eps,psd', Locked = true;
        AcceptedTok: Label 'STOP317-ACCEPTED', Locked = true;
        RefusedTok: Label 'STOP317-REFUSED', Locked = true;
        ImageLoadErrorCodeTok: Label 'ImageLoadError:Argument', Locked = true;
        MismatchTok: Label '%1 with %2 content: platform %3, message type %4; ', Locked = true, Comment = '%1 = extension, %2 = content, %3 = platform answer, %4 = message type answer';

    /// <summary>AC1-AC3 for CreateForRecord in 1033: refusal, nothing written, and both next steps work.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure CreateForRecord_UnreadableImage_Refused_1033()
    begin
        CheckCreateForRecord(1033);
    end;

    /// <summary>AC5: the same in 1039.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure CreateForRecord_UnreadableImage_Refused_1039()
    begin
        CheckCreateForRecord(1039);
    end;

    /// <summary>AC1/AC4: every image extension refuses text and accepts a readable image, in any letter case.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure EveryImageExtension_RefusesText_AcceptsImage()
    var
        CustomerNo: Code[20];
        Extension: Text;
    begin
        CustomerNo := Initialize();
        foreach Extension in ImageExtensionsTok.Split(',') do begin
            Fixture.AssertRefusal(Create(CustomerNo, 'ext317.' + Extension, Fixture.Encode(PlainTextTok)), 'InvalidParameterFormat', 'contentBase64');
            Fixture.Data(Create(CustomerNo, 'ext317.' + UpperCase(Extension), PngBase64Tok));
        end;
        Fixture.AssertRefusal(Create(CustomerNo, 'ext317.PNG', Fixture.Encode(PlainTextTok)), 'InvalidParameterFormat', 'contentBase64');
        DeleteCustomer(CustomerNo);
    end;

    /// <summary>AC4: what was accepted before stays accepted: other extensions with any content, and kind is not checked.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure OtherExtensions_StayAccepted()
    var
        Request: JsonObject;
        CustomerNo: Code[20];
        Extension: Text;
    begin
        CustomerNo := Initialize();
        foreach Extension in 'txt,pdf,png.txt'.Split(',') do begin
            Request := CreateRequest(CustomerNo, 'other317.' + Extension, Fixture.Encode(PlainTextTok));
            Request.Add('kind', 'photo');
            Fixture.Data(Dispatch(Request));
        end;
        // A real image under another image extension than its format.
        Fixture.Data(Create(CustomerNo, 'really-a-png317.jpg', PngBase64Tok));
        DeleteCustomer(CustomerNo);
    end;

    /// <summary>
    /// AC1/AC4: for every extension that can name an image, the message type refuses text exactly when the platform import of the
    /// running Business Central version refuses it. The set differs between versions, so the platform is measured, not assumed.
    /// </summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure TextContent_RefusedExactlyWhenPlatformRefuses()
    begin
        CheckParityWithPlatform('text', Fixture.Encode(PlainTextTok));
    end;

    /// <summary>AC4: the same comparison with a readable PNG, so nothing the platform import accepts is refused.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure PngContent_RefusedExactlyWhenPlatformRefuses()
    begin
        CheckParityWithPlatform('PNG', PngBase64Tok);
    end;

    /// <summary>AC4: the same comparison with a readable WebP image.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure WebpContent_RefusedExactlyWhenPlatformRefuses()
    begin
        CheckParityWithPlatform('WebP', WebpBase64Tok);
    end;

    /// <summary>AC1: the alias key and a copied attachment are named by the key that was sent.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AliasAndSourceAttachment_NameTheSentParameter()
    var
        Request: JsonObject;
        DataObject: JsonObject;
        CustomerNo: Code[20];
        Before: Text;
    begin
        CustomerNo := Initialize();
        Request.Add('tableId', Database::Customer);
        Request.Add('no', CustomerNo);
        Request.Add('fileName', 'alias317.png');
        Request.Add('content', TruncatedPngBase64Tok);
        Fixture.AssertRefusal(Dispatch(Request), 'InvalidParameterFormat', 'content');

        DataObject := Fixture.Data(Create(CustomerNo, 'source317.txt', Fixture.Encode(PlainTextTok)));
        Before := RowCounts();
        Clear(Request);
        Request.Add('tableId', Database::Customer);
        Request.Add('no', CustomerNo);
        Request.Add('fileName', 'copy317.png');
        Request.Add('sourceTarget', 'DocumentAttachment');
        Request.Add('sourceSystemId', Fixture.ReadText(DataObject, 'systemId'));
        Fixture.AssertRefusal(Dispatch(Request), 'InvalidParameterFormat', 'sourceSystemId');
        LibraryAssert.AreEqual(Before, RowCounts(), 'Nothing is written.');
        DeleteCustomer(CustomerNo);
    end;

    /// <summary>AC1/AC2: a stored file is refused on path; no attachment and no link.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure StoragePathSource_Refused()
    var
        Request: JsonObject;
        CustomerNo: Code[20];
        Before: Text;
    begin
        CustomerNo := Initialize();
        MockState.PutFile('in/text317.png', Fixture.Encode(PlainTextTok));
        Before := RowCounts();
        Request.Add('tableId', Database::Customer);
        Request.Add('no', CustomerNo);
        Request.Add('fileName', 'text317.png');
        Request.Add('storageCode', Fixture.StorageCode());
        Request.Add('path', 'in/text317.png');
        Fixture.AssertRefusal(Dispatch(Request), 'InvalidParameterFormat', 'path');
        LibraryAssert.AreEqual(Before, RowCounts(), 'Nothing is written.');
        Fixture.CleanupStorage(CopyStr(Fixture.StorageCode(), 1, 20));
        DeleteCustomer(CustomerNo);
    end;

    /// <summary>AC1-AC3 for CommitToRecord: the session stays open and can be committed with another name.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure CommitToRecord_Refused_SessionStaysOpen()
    var
        Session: Record "Storage Upload Session ori";
        Request: JsonObject;
        CustomerNo: Code[20];
        UploadId: Text;
        SessionId: Guid;
        Before: Text;
    begin
        CustomerNo := Initialize();
        Request.Add('fileName', 'upload317.png');
        UploadId := Fixture.ReadText(Fixture.Data(Fixture.Dispatch("Message Type ori"::"Storage.Upload.Begin", Request)), 'uploadId');
        Clear(Request);
        Request.Add('uploadId', UploadId);
        Request.Add('sequence', 1);
        Request.Add('contentBase64', Fixture.Encode(PlainTextTok));
        Fixture.Data(Fixture.Dispatch("Message Type ori"::"Storage.Upload.Append", Request));
        Before := RowCounts();

        Clear(Request);
        Request.Add('uploadId', UploadId);
        Request.Add('tableId', Database::Customer);
        Request.Add('no', CustomerNo);
        Request.Add('kind', 'photo');
        Fixture.AssertRefusal(Fixture.Dispatch("Message Type ori"::"Storage.Upload.CommitToRecord", Request), 'InvalidParameterFormat', 'fileName');
        LibraryAssert.AreEqual(Before, RowCounts(), 'Nothing is written.');
        Evaluate(SessionId, UploadId);
        Session.Get(SessionId);
        LibraryAssert.AreEqual(Session.Status::Open, Session.Status, 'The session stays open.');

        Request.Add('fileName', 'upload317.txt');
        Fixture.Data(Fixture.Dispatch("Message Type ori"::"Storage.Upload.CommitToRecord", Request));
        DeleteCustomer(CustomerNo);
    end;

    /// <summary>AC1-AC3 for CreateFromStaging in 1033: the refusal is raised and the staging row is kept.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure CreateFromStaging_Refused_RowKept_1033()
    begin
        CheckCreateFromStaging(1033);
    end;

    /// <summary>AC5: the same in 1039.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure CreateFromStaging_Refused_RowKept_1039()
    begin
        CheckCreateFromStaging(1039);
    end;

    /// <summary>The check works with the attachment permission set only: a readable image is not refused.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure RestrictedPermissions_ImageAccepted_TextRefused()
    var
        Accepted: JsonObject;
        Refused: JsonObject;
        CustomerNo: Code[20];
    begin
        CustomerNo := Initialize();
        Commit();
        LowerPermissions.StartLoggingNAVPermissions();
        LowerPermissions.SetExactPermissionSet('Storage238 Test ori');
        LowerPermissions.AddPermissionSet('BIFROST API ori');
        LowerPermissions.AddPermissionSet('BIFROST Attach ori');
        LowerPermissions.AddPermissionSet('Storage238 List ori');
        LowerPermissions.AddPermissionSet('Storage79 Source ori');
        LibraryAssert.IsTrue(LowerPermissions.HasChangedPermissions(), 'Permission enforcement must be active.');
        Accepted := Create(CustomerNo, 'restricted317.png', PngBase64Tok);
        Refused := Create(CustomerNo, 'restricted317.png', Fixture.Encode(PlainTextTok));
        LowerPermissions.StopLoggingNAVPermissions();
        Fixture.Data(Accepted);
        Fixture.AssertRefusal(Refused, 'InvalidParameterFormat', 'contentBase64');
        DeleteCustomer(CustomerNo);
    end;

    local procedure CheckCreateForRecord(Lcid: Integer)
    var
        Request: JsonObject;
        Response: JsonObject;
        CustomerNo: Code[20];
        Content: Text;
        ResponseText: Text;
        Before: Text;
    begin
        CustomerNo := Initialize();
        foreach Content in ListOfContent() do begin
            Before := RowCounts();
            Request := CreateRequest(CustomerNo, 'signature317.png', Content);
            Request.Add('kind', 'signature');
            Request.Add('caption', 'caption317');
            Request.Add('lcid', Lcid);
            Response := Dispatch(Request);
            Fixture.AssertRefusal(Response, 'InvalidParameterFormat', 'contentBase64');
            Response.WriteTo(ResponseText);
            LibraryAssert.IsTrue(ResponseText.Contains('signature317.png'), 'The refusal names the file: ' + ResponseText);
            LibraryAssert.IsFalse(ResponseText.Contains(Content), 'The content is not echoed.');
            LibraryAssert.AreEqual(Before, RowCounts(), 'Nothing is written.');
        end;
        // AC3: both next steps.
        Fixture.Data(Create(CustomerNo, 'signature317.png', PngBase64Tok));
        Fixture.Data(Create(CustomerNo, 'signature317.txt', Fixture.Encode(PlainTextTok)));
        DeleteCustomer(CustomerNo);
    end;

    local procedure CheckCreateFromStaging(Lcid: Integer)
    var
        TempBlob: Codeunit "Temp Blob";
        Request: JsonObject;
        CustomerNo: Code[20];
        StagingId: Guid;
        OutStr: OutStream;
        InStr: InStream;
        Before: Text;
    begin
        CustomerNo := Initialize();
        TempBlob.CreateOutStream(OutStr, TextEncoding::UTF8);
        OutStr.WriteText(PlainTextTok);
        TempBlob.CreateInStream(InStr);
        StagingId := Staging.Create(InStr, 'staged317.png', 'image/png', 'Storage Image Content 317 test');
        Commit();
        Before := RowCounts();
        Request.Add('storageCode', Fixture.StorageCode());
        Request.Add('stagingId', Format(StagingId, 0, 4));
        Request.Add('tableId', Database::Customer);
        Request.Add('no', CustomerNo);
        Request.Add('lcid', Lcid);

        asserterror DispatchFromStaging(Request);
        LibraryAssert.IsTrue(GetLastErrorText().Contains('staged317.png'), 'The refusal names the file: ' + GetLastErrorText());
        LibraryAssert.IsTrue(Staging.Exists(StagingId), 'The staging row is kept.');
        LibraryAssert.AreEqual(Before, RowCounts(), 'Nothing is written.');

        // AC3: the same text under a .txt name.
        Request.Add('fileName', 'staged317.txt');
        Fixture.Data(Fixture.Dispatch("Message Type ori"::"Storage.Attachment.CreateFromStaging", Request));
        LibraryAssert.IsFalse(Staging.Exists(StagingId), 'The staging row is taken.');
        Fixture.CleanupStorage(CopyStr(Fixture.StorageCode(), 1, 20));
        DeleteCustomer(CustomerNo);
    end;

    local procedure ListOfContent() Contents: List of [Text]
    begin
        Contents.Add(Fixture.Encode(PlainTextTok));
        Contents.Add(TruncatedPngBase64Tok);
    end;

    local procedure RowCounts(): Text
    var
        DocumentAttachment: Record "Document Attachment";
        TenantMedia: Record "Tenant Media";
        Link: Record "Storage Attachment Link ori";
        Meta: Record "Storage Attach. Meta ori";
    begin
        exit(StrSubstNo('%1/%2/%3/%4', DocumentAttachment.Count(), TenantMedia.Count(), Link.Count(), Meta.Count()));
    end;

    local procedure Initialize() CustomerNo: Code[20]
    begin
        LowerPermissions.StopLoggingNAVPermissions();
        Fixture.InitializeStorage();
        CustomerNo := Fixture.CreateCustomers(1, 'X317').Get(1);
        Commit();
    end;

    local procedure CreateRequest(CustomerNo: Code[20]; FileName: Text; ContentBase64: Text) Request: JsonObject
    begin
        Request.Add('tableId', Database::Customer);
        Request.Add('no', CustomerNo);
        Request.Add('fileName', FileName);
        Request.Add('contentBase64', ContentBase64);
    end;

    local procedure Create(CustomerNo: Code[20]; FileName: Text; ContentBase64: Text): JsonObject
    begin
        exit(Dispatch(CreateRequest(CustomerNo, FileName, ContentBase64)));
    end;

    local procedure Dispatch(Request: JsonObject): JsonObject
    begin
        exit(Fixture.Dispatch("Message Type ori"::"Storage.Attachment.CreateForRecord", Request));
    end;

    local procedure DispatchFromStaging(Request: JsonObject)
    begin
        Fixture.Dispatch("Message Type ori"::"Storage.Attachment.CreateFromStaging", Request);
    end;

    /// <summary>
    /// Imports the content under every extension directly and through the message type and lists every difference.
    /// The platform answer is the outcome of its import: finished, or stopped with the image load error code. Any other error fails the test.
    /// </summary>
    local procedure CheckParityWithPlatform(ContentName: Text; ContentBase64: Text)
    var
        ApplicationSystemConstants: Codeunit "Application System Constants";
        Mismatches: TextBuilder;
        CustomerNo: Code[20];
        Extension: Text;
        PlatformAnswer: Text;
        MessageTypeAnswer: Text;
    begin
        CustomerNo := Initialize();
        foreach Extension in (ImageExtensionsTok + ',' + VersionDependentExtensionsTok).Split(',') do begin
            asserterror ImportDirectlyAndStop(CustomerNo, 'parity317.' + Extension, ContentBase64);
            if GetLastErrorCode() = ImageLoadErrorCodeTok then
                PlatformAnswer := RefusedTok
            else begin
                LibraryAssert.ExpectedError(AcceptedTok);
                PlatformAnswer := AcceptedTok;
            end;
            asserterror CreateAndStop(CustomerNo, 'parity317.' + Extension, ContentBase64);
            MessageTypeAnswer := AnswerOfStop(GetLastErrorText());
            if MessageTypeAnswer <> PlatformAnswer then
                Mismatches.Append(StrSubstNo(MismatchTok, Extension, ContentName, PlatformAnswer, MessageTypeAnswer));
        end;
        DeleteCustomer(CustomerNo);
        LibraryAssert.AreEqual('', Mismatches.ToText(), 'The message type must follow the platform import of ' + ApplicationSystemConstants.PlatformFileVersion() + '.');
    end;

    /// <summary>Imports the content as the platform does, without the message type, and always ends in an error so that it rolls back.</summary>
    local procedure ImportDirectlyAndStop(CustomerNo: Code[20]; FileName: Text; ContentBase64: Text)
    var
        Customer: Record Customer;
        DocumentAttachment: Record "Document Attachment";
        Base64Convert: Codeunit "Base64 Convert";
        TempBlob: Codeunit "Temp Blob";
        RecordRef: RecordRef;
        ContentInStream: InStream;
        ContentOutStream: OutStream;
    begin
        Customer.Get(CustomerNo);
        RecordRef.GetTable(Customer);
        TempBlob.CreateOutStream(ContentOutStream);
        Base64Convert.FromBase64(ContentBase64, ContentOutStream);
        TempBlob.CreateInStream(ContentInStream);
        DocumentAttachment.Init();
        DocumentAttachment.SaveAttachmentFromStream(ContentInStream, RecordRef, FileName);
        Error(AcceptedTok);
    end;

    /// <summary>Sends the content through the message type and always ends in an error that carries its answer.</summary>
    local procedure CreateAndStop(CustomerNo: Code[20]; FileName: Text; ContentBase64: Text)
    var
        Response: JsonObject;
    begin
        Response := Create(CustomerNo, FileName, ContentBase64);
        if Response.GetText('status') = 'Success' then
            Error(AcceptedTok);
        Fixture.AssertRefusal(Response, 'InvalidParameterFormat', 'contentBase64');
        Error(RefusedTok);
    end;

    local procedure AnswerOfStop(ErrorText: Text): Text
    begin
        if ErrorText.Contains(AcceptedTok) then
            exit(AcceptedTok);
        if ErrorText.Contains(RefusedTok) then
            exit(RefusedTok);
        exit(ErrorText);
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
