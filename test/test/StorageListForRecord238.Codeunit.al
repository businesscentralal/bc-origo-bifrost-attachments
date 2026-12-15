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
/// Issue 238: capture metadata (kind, capturedAt, caption) on Storage.Attachment.CreateForRecord and
/// Storage.Upload.CommitToRecord, and the read type Storage.Attachment.ListForRecord. Customers are
/// created by the test, the content is a generated PNG and storage is the Mock connector.
/// </summary>
codeunit 96287 "Storage ListForRecord 238 ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    var
        Fixture: Codeunit "DataExch Fixture ori";
        LibraryAssert: Codeunit "Library Assert";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        MockState: Codeunit "Storage Mock State";
        PngBase64Tok: Label 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==', Locked = true;

    /// <summary>AC01: create with kind, capturedAt and caption stores one meta row with them.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC01_MetaRowStored()
    var
        Meta: Record "Storage Attach. Meta ori";
        CustomerNo: Code[20];
        AttachmentId: Guid;
    begin
        CustomerNo := Initialize();
        AttachmentId := Attach(CustomerNo, 'sig238.png', 'signature', '2026-12-11T08:30:00Z', 'Signed on site');

        LibraryAssert.IsTrue(Meta.Get(AttachmentId), 'A meta row exists for the attachment.');
        LibraryAssert.AreEqual(Meta.Kind::signature, Meta.Kind, 'Kind');
        LibraryAssert.AreEqual(CreateDateTime(DMY2Date(11, 12, 2026), 083000T), Meta."Captured At", 'Captured At');
        LibraryAssert.AreEqual('Signed on site', Meta.Caption, 'Caption');
        LibraryAssert.AreEqual(UserSecurityId(), Meta."Captured By", 'Captured By');
        LibraryAssert.AreEqual(PngLength(), Meta."Size Bytes", 'Size Bytes');
        Meta.SetRange("Attachment System Id", AttachmentId);
        LibraryAssert.AreEqual(1, Meta.Count(), 'Exactly one meta row.');
        Cleanup(CustomerNo);
    end;

    /// <summary>AC02: create with the three keys echoes them.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC02_MetaEchoed()
    var
        DataObject: JsonObject;
        CustomerNo: Code[20];
    begin
        CustomerNo := Initialize();
        DataObject := Fixture.Data(Fixture.Dispatch("Message Type ori"::"Storage.Attachment.CreateForRecord", CreateRequest(CustomerNo, 'photo238.png', 'photo', '2026-12-11T08:30:00Z', 'before')));

        LibraryAssert.AreEqual('photo', Fixture.ReadText(DataObject, 'kind'), 'kind echoed');
        LibraryAssert.IsTrue(Fixture.ReadText(DataObject, 'capturedAt').StartsWith('2026-12-11T08:30:00'), 'capturedAt echoed: ' + Fixture.ReadText(DataObject, 'capturedAt'));
        LibraryAssert.AreEqual('before', Fixture.ReadText(DataObject, 'caption'), 'caption echoed');
        Cleanup(CustomerNo);
    end;

    /// <summary>AC03: create without the keys answers the pre-change response (same keys, no capture keys).</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC03_NoKeysParity()
    var
        DataObject: JsonObject;
        CustomerNo: Code[20];
        ExpectedKeys: Text;
        ActualKeys: Text;
        KeyName: Text;
    begin
        CustomerNo := Initialize();
        DataObject := Fixture.Data(Fixture.Dispatch("Message Type ori"::"Storage.Attachment.CreateForRecord", CreateRequest(CustomerNo, 'plain238.png', '', '', '')));

        ExpectedKeys := 'target,tableId,no,documentType,lineNo,attachmentId,systemId,fileName,contentLength,offloaded,';
        foreach KeyName in DataObject.Keys() do
            ActualKeys += KeyName + ',';
        LibraryAssert.AreEqual(ExpectedKeys, ActualKeys, 'The response keys are exactly the pre-change keys.');
        LibraryAssert.AreEqual(PngLength(), Fixture.ReadInt(DataObject, 'contentLength'), 'contentLength');
        Cleanup(CustomerNo);
    end;

    /// <summary>AC04: create without the keys writes no meta row.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC04_NoKeysNoRow()
    var
        Meta: Record "Storage Attach. Meta ori";
        CustomerNo: Code[20];
        AttachmentId: Guid;
    begin
        CustomerNo := Initialize();
        AttachmentId := Attach(CustomerNo, 'plain238.png', '', '', '');
        LibraryAssert.IsFalse(Meta.Get(AttachmentId), 'No meta row without capture keys.');
        Cleanup(CustomerNo);
    end;

    /// <summary>AC05: Storage.Upload.CommitToRecord with kind photo stores a meta row.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC05_CommitMeta()
    var
        Meta: Record "Storage Attach. Meta ori";
        Request: JsonObject;
        DataObject: JsonObject;
        CustomerNo: Code[20];
        UploadId: Text;
        AttachmentId: Guid;
    begin
        CustomerNo := Initialize();
        Request.Add('fileName', 'upload238.png');
        UploadId := Fixture.ReadText(Fixture.Data(Fixture.Dispatch("Message Type ori"::"Storage.Upload.Begin", Request)), 'uploadId');
        Clear(Request);
        Request.Add('uploadId', UploadId);
        Request.Add('sequence', 1);
        Request.Add('contentBase64', PngBase64Tok);
        Fixture.Data(Fixture.Dispatch("Message Type ori"::"Storage.Upload.Append", Request));
        Clear(Request);
        Request.Add('uploadId', UploadId);
        Request.Add('tableId', Database::Customer);
        Request.Add('no', CustomerNo);
        Request.Add('kind', 'photo');
        DataObject := Fixture.Data(Fixture.Dispatch("Message Type ori"::"Storage.Upload.CommitToRecord", Request));

        Evaluate(AttachmentId, Fixture.ReadText(DataObject, 'systemId'));
        LibraryAssert.IsTrue(Meta.Get(AttachmentId), 'CommitToRecord stores a meta row.');
        LibraryAssert.AreEqual(Meta.Kind::photo, Meta.Kind, 'Kind');
        LibraryAssert.AreEqual('photo', Fixture.ReadText(DataObject, 'kind'), 'kind echoed');
        Cleanup(CustomerNo);
    end;

    /// <summary>AC06: an unknown kind is refused with InvalidParameter on kind.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC06_BadKind()
    var
        CustomerNo: Code[20];
    begin
        CustomerNo := Initialize();
        Fixture.AssertRefusal(Fixture.Dispatch("Message Type ori"::"Storage.Attachment.CreateForRecord", CreateRequest(CustomerNo, 'bad238.png', 'selfie', '', '')), 'InvalidParameter', 'kind');
        Cleanup(CustomerNo);
    end;

    /// <summary>AC07: a capturedAt that is not ISO 8601 is refused with InvalidParameter on capturedAt.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC07_BadCapturedAt()
    var
        CustomerNo: Code[20];
    begin
        CustomerNo := Initialize();
        Fixture.AssertRefusal(Fixture.Dispatch("Message Type ori"::"Storage.Attachment.CreateForRecord", CreateRequest(CustomerNo, 'bad238.png', '', 'yesterday at noon', '')), 'InvalidParameter', 'capturedAt');
        Cleanup(CustomerNo);
    end;

    /// <summary>AC08: a PNG attached as signature is listed with kind signature (1033).</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC08_ListKind()
    begin
        CheckListKind(1033);
    end;

    /// <summary>AC08 again in 1039.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC08_ListKind_1039()
    begin
        CheckListKind(1039);
    end;

    /// <summary>AC09: a local row with meta lists the meta Size Bytes.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC09_SizeFromMeta()
    var
        Meta: Record "Storage Attach. Meta ori";
        CustomerNo: Code[20];
        AttachmentId: Guid;
    begin
        CustomerNo := Initialize();
        AttachmentId := Attach(CustomerNo, 'meta238.png', 'photo', '', '');
        Meta.Get(AttachmentId);
        Meta."Size Bytes" := 12345;
        Meta.Modify();
        Commit();

        LibraryAssert.AreEqual(12345, Fixture.ReadInt(SingleRow(CustomerNo), 'sizeBytes'), 'sizeBytes comes from the meta row.');
        Cleanup(CustomerNo);
    end;

    /// <summary>AC10: a local row without meta lists the Tenant Media length.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC10_SizeFromMedia()
    var
        CustomerNo: Code[20];
        AttachmentId: Guid;
    begin
        CustomerNo := Initialize();
        AttachmentId := Attach(CustomerNo, 'media238.png', '', '', '');
        LibraryAssert.AreEqual(TenantMediaLength(AttachmentId), Fixture.ReadInt(SingleRow(CustomerNo), 'sizeBytes'), 'sizeBytes is the Tenant Media length.');
        Cleanup(CustomerNo);
    end;

    /// <summary>AC11: an offloaded row whose Mock file was deleted lists the link Content Size; no provider read.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC11_NoProviderRead()
    var
        Request: JsonObject;
        Row: JsonObject;
        CustomerNo: Code[20];
    begin
        CustomerNo := Initialize();
        MockState.PutFile('in/off238.png', PngBase64Tok);
        Request.Add('storageCode', Fixture.StorageCode());
        Request.Add('path', 'in/off238.png');
        Request.Add('tableId', Database::Customer);
        Request.Add('no', CustomerNo);
        Request.Add('fileName', 'off238.png');
        Request.Add('kind', 'document');
        Fixture.Data(Fixture.Dispatch("Message Type ori"::"Storage.Attachment.CreateForRecord", Request));
        MockState.RemoveFile('in/off238.png');
        Commit();

        Row := SingleRow(CustomerNo);
        LibraryAssert.IsTrue(Fixture.ReadBool(Row, 'offloaded'), 'The row is offloaded.');
        LibraryAssert.AreEqual(PngLength(), Fixture.ReadInt(Row, 'sizeBytes'), 'sizeBytes is the link Content Size.');
        Cleanup(CustomerNo);
    end;

    /// <summary>AC12: kind photo returns only photo rows.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC12_KindFilter()
    var
        Rows: JsonArray;
        CustomerNo: Code[20];
    begin
        CustomerNo := Initialize();
        AttachThree(CustomerNo);
        Rows := Fixture.ReadArray(Fixture.Data(List(CustomerNo, 'photo', -1, -1)), 'attachments');
        LibraryAssert.AreEqual(2, Rows.Count(), 'Two photo rows.');
        LibraryAssert.AreEqual('photo', Fixture.ReadText(RowAt(Rows, 1), 'kind'), 'Row 1 kind');
        LibraryAssert.AreEqual('photo', Fixture.ReadText(RowAt(Rows, 2), 'kind'), 'Row 2 kind');
        Cleanup(CustomerNo);
    end;

    /// <summary>AC13: skip 1, take 1 of three returns the second-newest.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC13_Page()
    var
        DataObject: JsonObject;
        Rows: JsonArray;
        CustomerNo: Code[20];
    begin
        CustomerNo := Initialize();
        AttachThree(CustomerNo);
        DataObject := Fixture.Data(List(CustomerNo, '', 1, 1));
        Rows := Fixture.ReadArray(DataObject, 'attachments');
        LibraryAssert.AreEqual(1, Rows.Count(), 'One row in the page.');
        LibraryAssert.AreEqual('middle238.png', Fixture.ReadText(RowAt(Rows, 1), 'fileName'), 'The second-newest row.');
        LibraryAssert.AreEqual(1, Fixture.ReadArray(DataObject, 'nextSteps').Count(), 'Another page exists.');
        Cleanup(CustomerNo);
    end;

    /// <summary>AC13: maximum skip returns an empty page without overflowing either paging calculation.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC13_MaxSkip()
    var
        CustomerNo: Code[20];
    begin
        CustomerNo := Initialize();
        AttachThree(CustomerNo);
        AssertEmptyPage(CustomerNo, 2147483647, 1, 3);
        AssertEmptyPage(CustomerNo, 2147483647, 1000, 3);
        Cleanup(CustomerNo);
    end;

    /// <summary>AC13: maximum skip on an empty list does not overflow the next-page calculation.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC13_MaxSkipEmpty()
    var
        CustomerNo: Code[20];
    begin
        CustomerNo := Initialize();
        AssertEmptyPage(CustomerNo, 2147483647, 1, 0);
        AssertEmptyPage(CustomerNo, 2147483647, 1000, 0);
        Cleanup(CustomerNo);
    end;

    /// <summary>AC13: the final page has no next step, and skipping to or past the total returns no rows.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC13_EndOfList()
    var
        DataObject: JsonObject;
        Rows: JsonArray;
        CustomerNo: Code[20];
    begin
        CustomerNo := Initialize();
        AttachThree(CustomerNo);
        DataObject := Fixture.Data(List(CustomerNo, '', 2, 1));
        Rows := Fixture.ReadArray(DataObject, 'attachments');
        LibraryAssert.AreEqual(1, Rows.Count(), 'The final page has one row.');
        LibraryAssert.AreEqual('oldest238.png', Fixture.ReadText(RowAt(Rows, 1), 'fileName'), 'The oldest row ends the list.');
        LibraryAssert.AreEqual(3, Fixture.ReadInt(DataObject, 'noOfRecords'), 'The total remains unpaged.');
        LibraryAssert.AreEqual(0, Fixture.ReadArray(DataObject, 'nextSteps').Count(), 'No next page exists.');
        AssertEmptyPage(CustomerNo, 3, 1, 3);
        AssertEmptyPage(CustomerNo, 4, 1, 3);
        Cleanup(CustomerNo);
    end;

    /// <summary>AC14: three rows are returned newest first.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC14_Order()
    var
        Rows: JsonArray;
        CustomerNo: Code[20];
    begin
        CustomerNo := Initialize();
        AttachThree(CustomerNo);
        Rows := Fixture.ReadArray(Fixture.Data(List(CustomerNo, '', -1, -1)), 'attachments');
        LibraryAssert.AreEqual(3, Rows.Count(), 'Three rows.');
        LibraryAssert.AreEqual('newest238.png', Fixture.ReadText(RowAt(Rows, 1), 'fileName'), 'Row 1');
        LibraryAssert.AreEqual('middle238.png', Fixture.ReadText(RowAt(Rows, 2), 'fileName'), 'Row 2');
        LibraryAssert.AreEqual('oldest238.png', Fixture.ReadText(RowAt(Rows, 3), 'fileName'), 'Row 3');
        Cleanup(CustomerNo);
    end;

    /// <summary>AC15: noOfRecords is the unpaged total.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC15_Count()
    var
        DataObject: JsonObject;
        CustomerNo: Code[20];
    begin
        CustomerNo := Initialize();
        AttachThree(CustomerNo);
        DataObject := Fixture.Data(List(CustomerNo, '', 0, 2));
        LibraryAssert.AreEqual(2, Fixture.ReadArray(DataObject, 'attachments').Count(), 'Page of two.');
        LibraryAssert.AreEqual(3, Fixture.ReadInt(DataObject, 'noOfRecords'), 'noOfRecords is unpaged.');
        Cleanup(CustomerNo);
    end;

    /// <summary>AC16: take over 1000 is refused with InvalidParameter on take.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC16_TakeLimit()
    var
        CustomerNo: Code[20];
    begin
        CustomerNo := Initialize();
        Fixture.AssertRefusal(List(CustomerNo, '', 0, 1001), 'InvalidParameter', 'take');
        Cleanup(CustomerNo);
    end;

    /// <summary>AC17: a record without attachments returns an empty array.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC17_Empty()
    var
        DataObject: JsonObject;
        CustomerNo: Code[20];
    begin
        CustomerNo := Initialize();
        DataObject := Fixture.Data(List(CustomerNo, '', -1, -1));
        LibraryAssert.AreEqual(0, Fixture.ReadArray(DataObject, 'attachments').Count(), 'No rows.');
        LibraryAssert.AreEqual(0, Fixture.ReadInt(DataObject, 'noOfRecords'), 'noOfRecords 0.');
        Cleanup(CustomerNo);
    end;

    /// <summary>AC18: Restrictive BIFROST Attach ori only cannot read Customer: PermissionDenied.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC18_TargetDenied()
    var
        Customer: Record Customer;
        Response: JsonObject;
        CustomerNo: Code[20];
    begin
        CustomerNo := Initialize();
        Attach(CustomerNo, 'deny238.png', 'photo', '', '');
        LowerTo('BIFROST Attach ori', '');
        LibraryAssert.IsFalse(Customer.ReadPermission(), 'The restrictive actor must lack Customer read before dispatch.');
        Response := List(CustomerNo, '', -1, -1);
        LowerPermissions.StopLoggingNAVPermissions();
        Fixture.AssertRefusal(Response, 'PermissionDenied', 'tableName');
        Cleanup(CustomerNo);
    end;

    /// <summary>AC19: without Document Attachment read the list is refused with PermissionDenied.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC19_DocAttDenied()
    var
        Response: JsonObject;
        CustomerNo: Code[20];
    begin
        CustomerNo := Initialize();
        Attach(CustomerNo, 'deny238.png', 'photo', '', '');
        LowerTo('BIFROST Attach ori', 'Storage238 NoDA ori');
        Response := List(CustomerNo, '', -1, -1);
        LowerPermissions.StopLoggingNAVPermissions();
        Fixture.AssertRefusal(Response, 'PermissionDenied', 'tableId');
        LibraryAssert.AreEqual(Format(Database::"Document Attachment"), Fixture.ReadText(Response, 'received'), 'The refusal names Document Attachment.');
        Cleanup(CustomerNo);
    end;

    /// <summary>AC20: without User read the list succeeds and capturedBy is empty; capturedById stays.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC20_UserDenied()
    var
        Response: JsonObject;
        Row: JsonObject;
        CustomerNo: Code[20];
        UserReadable: Boolean;
    begin
        CustomerNo := Initialize();
        Attach(CustomerNo, 'user238.png', 'photo', '', '');
        LowerToWithApi('Storage238 NoUsr ori', 'BIFROST Attach ori', 'Storage238 List ori');
        UserReadable := UserReadPermission();
        Response := List(CustomerNo, '', -1, -1);
        LowerPermissions.StopLoggingNAVPermissions();
        LibraryAssert.IsFalse(UserReadable, 'The actor must lack User read.');
        Row := RowAt(Fixture.ReadArray(Fixture.Data(Response), 'attachments'), 1);
        LibraryAssert.AreEqual('', Fixture.ReadText(Row, 'capturedBy'), 'capturedBy is empty without User read.');
        LibraryAssert.AreEqual(Format(UserSecurityId(), 0, 4), Fixture.ReadText(Row, 'capturedById'), 'capturedById is still returned.');
        Cleanup(CustomerNo);
    end;

    /// <summary>AC21: a Captured By user that does not exist lists capturedBy empty.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC21_UserMissing()
    var
        Meta: Record "Storage Attach. Meta ori";
        Row: JsonObject;
        CustomerNo: Code[20];
        AttachmentId: Guid;
        GhostUser: Guid;
    begin
        CustomerNo := Initialize();
        AttachmentId := Attach(CustomerNo, 'ghost238.png', '', '', '');
        GhostUser := CreateGuid();
        Meta.Init();
        Meta."Attachment System Id" := AttachmentId;
        Meta.Kind := Meta.Kind::photo;
        Meta."Captured By" := GhostUser;
        Meta.Insert();
        Commit();

        Row := SingleRow(CustomerNo);
        LibraryAssert.AreEqual('', Fixture.ReadText(Row, 'capturedBy'), 'capturedBy is empty for a missing user.');
        LibraryAssert.AreEqual(Format(GhostUser, 0, 4), Fixture.ReadText(Row, 'capturedById'), 'capturedById is the stored id.');
        Cleanup(CustomerNo);
    end;

    /// <summary>AC22: without Tenant Media read a local row without meta lists sizeBytes null.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC22_MediaDenied()
    var
        Response: JsonObject;
        Row: JsonObject;
        Token: JsonToken;
        CustomerNo: Code[20];
        MediaReadable: Boolean;
    begin
        CustomerNo := Initialize();
        Attach(CustomerNo, 'media238.png', '', '', '');
        LowerToWithApi('Storage238 NoUsr ori', 'BIFROST Attach ori', 'Storage238 List ori');
        MediaReadable := TenantMediaReadPermission();
        Response := List(CustomerNo, '', -1, -1);
        LowerPermissions.StopLoggingNAVPermissions();
        LibraryAssert.IsFalse(MediaReadable, 'The actor must lack Tenant Media read.');
        Row := RowAt(Fixture.ReadArray(Fixture.Data(Response), 'attachments'), 1);
        LibraryAssert.IsTrue(Row.Get('sizeBytes', Token), 'sizeBytes is present.');
        LibraryAssert.IsTrue(Token.AsValue().IsNull(), 'sizeBytes is null without Tenant Media read.');
        Cleanup(CustomerNo);
    end;

    /// <summary>AC23: an unknown recordSystemId is refused with RecordNotFound.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC23_NotFound()
    var
        Request: JsonObject;
    begin
        Request.Add('tableId', Database::Customer);
        Request.Add('recordSystemId', Format(CreateGuid(), 0, 4));
        Fixture.AssertRefusal(Fixture.Dispatch("Message Type ori"::"Storage.Attachment.ListForRecord", Request), 'RecordNotFound', 'recordSystemId');
    end;

    /// <summary>AC24: deleting a Document Attachment deletes its meta row.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC24_DeleteCleans()
    var
        DocumentAttachment: Record "Document Attachment";
        Meta: Record "Storage Attach. Meta ori";
        CustomerNo: Code[20];
        AttachmentId: Guid;
    begin
        CustomerNo := Initialize();
        AttachmentId := Attach(CustomerNo, 'del238.png', 'photo', '', '');
        LibraryAssert.IsTrue(Meta.Get(AttachmentId), 'Meta row before delete.');
        DocumentAttachment.GetBySystemId(AttachmentId);
        DocumentAttachment.Delete(true);
        LibraryAssert.IsFalse(Meta.Get(AttachmentId), 'The meta row is deleted with its attachment.');
        Cleanup(CustomerNo);
    end;

    /// <summary>AC25: Data.Records.Set on the meta table is refused and writes nothing.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC25_GenericBlocked()
    var
        Meta: Record "Storage Attach. Meta ori";
        Request: JsonObject;
        RecordObject: JsonObject;
        Fields: JsonObject;
        DataArray: JsonArray;
        Response: JsonObject;
        Before: Integer;
    begin
        Before := Meta.Count();
        Fields.Add('Attachment System Id', Format(CreateGuid(), 0, 4));
        Fields.Add('Caption', 'forged');
        RecordObject.Add('fields', Fields);
        DataArray.Add(RecordObject);
        Request.Add('tableName', 'Storage Attach. Meta ori');
        Request.Add('data', DataArray);
        Response := Fixture.Dispatch("Message Type ori"::"Data.Records.Set", Request);
        LibraryAssert.AreEqual('Error', Fixture.ReadText(Response, 'status'), 'Data.Records.Set on the meta table is refused.');
        LibraryAssert.AreEqual(Before, Meta.Count(), 'No meta row was written.');
    end;

    /// <summary>AC29: Restrictive BIFROST Attach ori with Storage238 List ori lists the row.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC29_AttachSet()
    begin
        CheckRoleLists('BIFROST Attach ori');
    end;

    /// <summary>AC30: Restrictive Foundation BIFROST Full ori with Storage238 List ori lists the row.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC30_FullRole()
    begin
        CheckRoleLists('BIFROST Full ori');
    end;

    /// <summary>AC31: an unknown kind leaves the Document Attachment and meta row counts unchanged.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC31_BadKindNoWrite()
    begin
        CheckRefusedCreateWritesNothing('selfie', '');
    end;

    /// <summary>AC32: a non-ISO capturedAt leaves the Document Attachment and meta row counts unchanged.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC32_BadCapturedAtNoWrite()
    begin
        CheckRefusedCreateWritesNothing('', '11.12.2026 08:30');
    end;

    local procedure AssertEmptyPage(CustomerNo: Code[20]; Skip: Integer; Take: Integer; ExpectedTotal: Integer)
    var
        DataObject: JsonObject;
    begin
        DataObject := Fixture.Data(List(CustomerNo, '', Skip, Take));
        LibraryAssert.AreEqual(0, Fixture.ReadArray(DataObject, 'attachments').Count(), 'No rows past the end.');
        LibraryAssert.AreEqual(ExpectedTotal, Fixture.ReadInt(DataObject, 'noOfRecords'), 'The total remains unpaged.');
        LibraryAssert.AreEqual(0, Fixture.ReadArray(DataObject, 'nextSteps').Count(), 'No next page exists.');
    end;

    local procedure CheckListKind(Lcid: Integer)
    var
        Customer: Record Customer;
        Request: JsonObject;
        DataObject: JsonObject;
        Row: JsonObject;
        CustomerNo: Code[20];
        AttachmentId: Guid;
    begin
        CustomerNo := Initialize();
        AttachmentId := Attach(CustomerNo, 'signature238.png', 'signature', '2026-12-11T08:30:00Z', 'Signed');
        Customer.SetLoadFields(SystemId);
        Customer.Get(CustomerNo);
        Request.Add('tableId', Database::Customer);
        Request.Add('recordSystemId', Format(Customer.SystemId, 0, 4));
        Request.Add('lcid', Lcid);
        DataObject := Fixture.Data(Fixture.Dispatch("Message Type ori"::"Storage.Attachment.ListForRecord", Request));

        LibraryAssert.AreEqual(1, Fixture.ReadArray(DataObject, 'attachments').Count(), 'One row.');
        Row := RowAt(Fixture.ReadArray(DataObject, 'attachments'), 1);
        LibraryAssert.AreEqual('signature', Fixture.ReadText(Row, 'kind'), 'kind');
        LibraryAssert.AreEqual('signature238.png', Fixture.ReadText(Row, 'fileName'), 'fileName');
        LibraryAssert.AreEqual(Format(AttachmentId, 0, 4), Fixture.ReadText(Row, 'systemId'), 'systemId');
        LibraryAssert.AreEqual(PngLength(), Fixture.ReadInt(Row, 'sizeBytes'), 'sizeBytes');
        LibraryAssert.AreEqual('Signed', Fixture.ReadText(Row, 'caption'), 'caption');
        LibraryAssert.AreEqual(UserId(), Fixture.ReadText(Row, 'capturedBy'), 'capturedBy');
        LibraryAssert.IsFalse(Fixture.ReadBool(Row, 'offloaded'), 'offloaded');
        Cleanup(CustomerNo);
    end;

    local procedure CheckRoleLists(RoleId: Code[20])
    var
        Response: JsonObject;
        CustomerNo: Code[20];
    begin
        CustomerNo := Initialize();
        Attach(CustomerNo, 'role238.png', 'photo', '', '');
        LowerTo(RoleId, 'Storage238 List ori');
        Response := List(CustomerNo, '', -1, -1);
        LowerPermissions.StopLoggingNAVPermissions();
        LibraryAssert.AreEqual(1, Fixture.ReadArray(Fixture.Data(Response), 'attachments').Count(), RoleId + ' lists the row.');
        Cleanup(CustomerNo);
    end;

    local procedure CheckRefusedCreateWritesNothing(Kind: Text; CapturedAt: Text)
    var
        DocumentAttachment: Record "Document Attachment";
        Meta: Record "Storage Attach. Meta ori";
        CustomerNo: Code[20];
        AttachmentsBefore: Integer;
        MetaBefore: Integer;
    begin
        CustomerNo := Initialize();
        DocumentAttachment.SetRange("Table ID", Database::Customer);
        DocumentAttachment.SetRange("No.", CustomerNo);
        AttachmentsBefore := DocumentAttachment.Count();
        MetaBefore := Meta.Count();

        LibraryAssert.AreEqual('Error', Fixture.ReadText(Fixture.Dispatch("Message Type ori"::"Storage.Attachment.CreateForRecord", CreateRequest(CustomerNo, 'refused238.png', Kind, CapturedAt, '')), 'status'), 'The create is refused.');

        LibraryAssert.AreEqual(AttachmentsBefore, DocumentAttachment.Count(), 'The Document Attachment count is unchanged.');
        LibraryAssert.AreEqual(MetaBefore, Meta.Count(), 'The meta row count is unchanged.');
        Cleanup(CustomerNo);
    end;

    local procedure Initialize() CustomerNo: Code[20]
    begin
        LowerPermissions.StopLoggingNAVPermissions();
        Fixture.InitializeStorage();
        CustomerNo := Fixture.CreateCustomers(1, 'X238').Get(1);
        Commit();
    end;

    /// <summary>Lowers the session to the role under test plus an optional prerequisite set; arranged data is committed first.</summary>
    local procedure LowerTo(RoleId: Code[20]; ExtraSet: Code[20])
    begin
        LowerToWithApi('BIFROST API ori', RoleId, ExtraSet);
    end;

    /// <summary>Lowers with a chosen API role; AC20/AC22 use Storage238 NoUsr ori, the API role without User and Tenant Media read.</summary>
    local procedure LowerToWithApi(ApiSet: Code[20]; RoleId: Code[20]; ExtraSet: Code[20])
    begin
        Commit();
        LowerPermissions.StartLoggingNAVPermissions();
        LowerPermissions.SetExactPermissionSet('Storage238 Test ori');
        LowerPermissions.AddPermissionSet(ApiSet);
        LowerPermissions.AddPermissionSet(RoleId);
        if ExtraSet <> '' then
            LowerPermissions.AddPermissionSet(ExtraSet);
        LibraryAssert.IsTrue(LowerPermissions.HasChangedPermissions(), 'Permission enforcement must be active.');
    end;

    local procedure TenantMediaReadPermission(): Boolean
    var
        TenantMedia: Record "Tenant Media";
    begin
        exit(TenantMedia.ReadPermission());
    end;

    local procedure UserReadPermission(): Boolean
    var
        User: Record System.Security.AccessControl.User;
    begin
        exit(User.ReadPermission());
    end;

    local procedure Attach(CustomerNo: Code[20]; FileName: Text; Kind: Text; CapturedAt: Text; Caption: Text) AttachmentId: Guid
    var
        DataObject: JsonObject;
    begin
        DataObject := Fixture.Data(Fixture.Dispatch("Message Type ori"::"Storage.Attachment.CreateForRecord", CreateRequest(CustomerNo, FileName, Kind, CapturedAt, Caption)));
        Evaluate(AttachmentId, Fixture.ReadText(DataObject, 'systemId'));
        Commit();
    end;

    /// <summary>Three rows with distinct capture times: oldest and newest photos, a signature in between.</summary>
    local procedure AttachThree(CustomerNo: Code[20])
    begin
        Attach(CustomerNo, 'middle238.png', 'signature', '2026-12-10T12:00:00Z', '');
        Attach(CustomerNo, 'newest238.png', 'photo', '2026-12-11T12:00:00Z', 'after');
        Attach(CustomerNo, 'oldest238.png', 'photo', '2026-12-09T12:00:00Z', 'before');
    end;

    local procedure CreateRequest(CustomerNo: Code[20]; FileName: Text; Kind: Text; CapturedAt: Text; Caption: Text) Request: JsonObject
    begin
        Request.Add('tableId', Database::Customer);
        Request.Add('no', CustomerNo);
        Request.Add('fileName', FileName);
        Request.Add('contentBase64', PngBase64Tok);
        if Kind <> '' then
            Request.Add('kind', Kind);
        if CapturedAt <> '' then
            Request.Add('capturedAt', CapturedAt);
        if Caption <> '' then
            Request.Add('caption', Caption);
    end;

    local procedure ListRequest(CustomerNo: Code[20]; Kind: Text; Skip: Integer; Take: Integer) Request: JsonObject
    begin
        // The key path needs no read before dispatch, so the restrictive tests read nothing outside the type.
        Request.Add('tableName', 'Customer');
        Request.Add('no', CustomerNo);
        if Kind <> '' then
            Request.Add('kind', Kind);
        if Skip >= 0 then
            Request.Add('skip', Skip);
        if Take >= 0 then
            Request.Add('take', Take);
    end;

    local procedure List(CustomerNo: Code[20]; Kind: Text; Skip: Integer; Take: Integer): JsonObject
    begin
        exit(Fixture.Dispatch("Message Type ori"::"Storage.Attachment.ListForRecord", ListRequest(CustomerNo, Kind, Skip, Take)));
    end;

    local procedure SingleRow(CustomerNo: Code[20]): JsonObject
    var
        Rows: JsonArray;
    begin
        Rows := Fixture.ReadArray(Fixture.Data(List(CustomerNo, '', -1, -1)), 'attachments');
        LibraryAssert.AreEqual(1, Rows.Count(), 'One row.');
        exit(RowAt(Rows, 1));
    end;

    local procedure RowAt(Rows: JsonArray; Position: Integer): JsonObject
    var
        Token: JsonToken;
    begin
        Rows.Get(Position - 1, Token);
        exit(Token.AsObject());
    end;

    local procedure TenantMediaLength(AttachmentId: Guid): Integer
    var
        DocumentAttachment: Record "Document Attachment";
        TenantMedia: Record "Tenant Media";
    begin
        DocumentAttachment.SetLoadFields("Document Reference ID");
        DocumentAttachment.GetBySystemId(AttachmentId);
        TenantMedia.Get(DocumentAttachment."Document Reference ID".MediaId());
        TenantMedia.CalcFields(Content);
        LibraryAssert.IsTrue(TenantMedia.Content.Length() > 0, 'The local attachment has media content.');
        exit(TenantMedia.Content.Length());
    end;

    local procedure PngLength(): Integer
    var
        TempBlob: Codeunit "Temp Blob";
        Base64Convert: Codeunit "Base64 Convert";
        OutStr: OutStream;
    begin
        TempBlob.CreateOutStream(OutStr);
        Base64Convert.FromBase64(PngBase64Tok, OutStr);
        exit(TempBlob.Length());
    end;

    local procedure Cleanup(CustomerNo: Code[20])
    var
        Customer: Record Customer;
        DocumentAttachment: Record "Document Attachment";
    begin
        LowerPermissions.StopLoggingNAVPermissions();
        DocumentAttachment.SetRange("Table ID", Database::Customer);
        DocumentAttachment.SetRange("No.", CustomerNo);
        DocumentAttachment.DeleteAll(true);
        if Customer.Get(CustomerNo) then
            Customer.Delete(true);
        Fixture.CleanupStorage(CopyStr(Fixture.StorageCode(), 1, 20));
        Commit();
    end;
}
