namespace Origo.Bifrost.Attachments.Test;

using Microsoft.EServices.EDocument;
using Microsoft.Foundation.Attachment;
using Microsoft.Sales.Customer;
using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.IO;
using System.Utilities;

/// <summary>Story 355: a BC user without any Bifrost storage permission set reads attachment content.</summary>
codeunit 96234 "Storage Read Rights 355 ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;
    RequiredTestIsolation = Function;

    var
        Assert: Codeunit System.TestLibraries.Utilities."Library Assert";
        Fixture: Codeunit "DataExch Fixture ori";
        AttachmentMgt: Codeunit "Storage Attachment Mgt ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        StorageCode: Code[20];
        ContentTok: Label 'X355,Attachment content,1', Locked = true;
        SecretTok: Label 'X355SECRET', Locked = true;

    [Test]
    procedure DocumentAttachment_Local()
    var
        Attachment: Record "Document Attachment";
        Link: Record "Storage Attachment Link ori";
    begin
        Initialize(false);
        CreateDocumentAttachment(Attachment);
        LowerToNativeUser();
        AssertDocumentContent(Attachment);
        Assert.IsFalse(Link.ReadPermission(), 'The user has no link read permission.');
        LowerPermissions.StopLoggingNAVPermissions();
    end;

    [Test]
    procedure IncomingAttachment_Local()
    var
        Attachment: Record "Incoming Document Attachment";
        Link: Record "Storage Attachment Link ori";
    begin
        Initialize(false);
        CreateIncomingAttachment(Attachment);
        LowerToNativeUser();
        AssertIncomingContent(Attachment);
        Assert.IsFalse(Link.ReadPermission(), 'The user has no link read permission.');
        LowerPermissions.StopLoggingNAVPermissions();
    end;

    [Test]
    procedure DocumentAttachment_LocalBesideOffloaded()
    var
        Attachment: Record "Document Attachment";
        Other: Record "Document Attachment";
        Link: Record "Storage Attachment Link ori";
    begin
        Initialize(true);
        CreateDocumentAttachment(Other);
        Offload(Enum::"Storage Attachment Target ori"::DocumentAttachment, Other.SystemId);
        CreateDocumentAttachment(Attachment);
        Commit();
        LowerToNativeUser();
        AssertDocumentContent(Attachment);
        // Control: the link of the offloaded neighbour exists, and this session is refused on it.
        asserterror Link.Get(Database::"Document Attachment", Other.SystemId);
        Assert.IsTrue(StrPos(GetLastErrorText(), 'Storage Attachment Link ori') > 0, 'The refusal is the missing read permission.');
        LowerPermissions.StopLoggingNAVPermissions();
    end;

    [Test]
    procedure IncomingAttachment_LocalBesideOffloaded()
    var
        Attachment: Record "Incoming Document Attachment";
        Other: Record "Incoming Document Attachment";
        Link: Record "Storage Attachment Link ori";
    begin
        Initialize(true);
        CreateIncomingAttachment(Other);
        Offload(Enum::"Storage Attachment Target ori"::IncomingDocument, Other.SystemId);
        CreateIncomingAttachment(Attachment);
        Commit();
        LowerToNativeUser();
        AssertIncomingContent(Attachment);
        // Control: the link of the offloaded neighbour exists, and this session is refused on it.
        asserterror Link.Get(Database::"Incoming Document Attachment", Other.SystemId);
        Assert.IsTrue(StrPos(GetLastErrorText(), 'Storage Attachment Link ori') > 0, 'The refusal is the missing read permission.');
        LowerPermissions.StopLoggingNAVPermissions();
    end;

    [Test]
    procedure DataExchange_Local()
    begin
        DataExchangeRun(false, false);
    end;

    [Test]
    procedure DocumentAttachment_Mock()
    begin
        DocumentAttachmentExternal(true);
    end;

    [Test]
    procedure DocumentAttachment_External()
    begin
        DocumentAttachmentExternal(false);
    end;

    [Test]
    procedure IncomingAttachment_Mock()
    begin
        IncomingAttachmentExternal(true);
    end;

    [Test]
    procedure IncomingAttachment_External()
    begin
        IncomingAttachmentExternal(false);
    end;

    [Test]
    procedure DataExchange_Mock()
    begin
        DataExchangeRun(true, true);
    end;

    [Test]
    procedure DataExchange_External()
    begin
        DataExchangeRun(true, false);
    end;

    [Test]
    procedure DirectReadsAndStorageTypesStayRefused()
    var
        Attachment: Record "Document Attachment";
        Link: Record "Storage Attachment Link ori";
        Setup: Record "Storage Setup ori";
        Request: JsonObject;
        Path: Text;
    begin
        Initialize(true);
        CreateDocumentAttachment(Attachment);
        Offload(Enum::"Storage Attachment Target ori"::DocumentAttachment, Attachment.SystemId);
        Link.Get(Database::"Document Attachment", Attachment.SystemId);
        Path := Link."Storage Path";
        Commit();
        LowerToNativeUser();
        LowerPermissions.AddPermissionSet('BIFROST API ori');
        AssertDocumentContent(Attachment);

        // The grant covers the read only: the same session still cannot read the storage tables.
        Assert.IsFalse(Link.ReadPermission(), 'No link read permission.');
        Assert.IsFalse(Setup.ReadPermission(), 'No storage setup read permission.');
        asserterror Link.FindFirst();
        asserterror Setup.Get(StorageCode);

        Request.Add('storageCode', StorageCode);
        Request.Add('path', Path);
        AssertRefused(Enum::"Message Type ori"::"Storage.File.Get", Request);
        Clear(Request);
        Request.Add('storageCode', StorageCode);
        AssertRefused(Enum::"Message Type ori"::"Storage.File.List", Request);
        Clear(Request);
        Request.Add('target', 'DocumentAttachment');
        Request.Add('systemId', Format(Attachment.SystemId, 0, 4));
        AssertRefused(Enum::"Message Type ori"::"Storage.Attachment.Restore", Request);
        LowerPermissions.StopLoggingNAVPermissions();

        Assert.IsTrue(Link.Get(Database::"Document Attachment", Attachment.SystemId), 'The link is unchanged.');
        Assert.AreEqual(Path, Link."Storage Path", 'The stored path is unchanged.');
        Assert.IsTrue(FileExists(Path), 'The stored file is unchanged.');
        Attachment.GetBySystemId(Attachment.SystemId);
        Assert.IsFalse(Attachment."Document Reference ID".HasValue(), 'Nothing was restored.');
    end;

    [Test]
    procedure ReadFailure_MissingFile_HidesDetails()
    var
        Attachment: Record "Document Attachment";
        Incoming: Record "Incoming Document Attachment";
        Link: Record "Storage Attachment Link ori";
        Setup: Record "Storage Setup ori";
        Blob: Codeunit "Temp Blob";
        Connector: Interface "Storage Connector ori";
        OutStr: OutStream;
        Path: Text;
        DocumentError: Text;
    begin
        Initialize(true);
        CreateDocumentAttachment(Attachment);
        CreateIncomingAttachment(Incoming);
        Offload(Enum::"Storage Attachment Target ori"::DocumentAttachment, Attachment.SystemId);
        Offload(Enum::"Storage Attachment Target ori"::IncomingDocument, Incoming.SystemId);
        Setup.Get(StorageCode);
        Connector := Setup."Storage Type";
        Link.Get(Database::"Document Attachment", Attachment.SystemId);
        Path := Link."Storage Path";
        Connector.DeleteFile(Setup, Path);
        Link.Get(Database::"Incoming Document Attachment", Incoming.SystemId);
        Connector.DeleteFile(Setup, Link."Storage Path");
        Attachment.GetBySystemId(Attachment.SystemId);
        Commit();
        LowerToNativeUser();
        asserterror Attachment.GetAsTempBlob(Blob);
        DocumentError := GetLastErrorText();
        AssertNoDetails(DocumentError, Path);
        Blob.CreateOutStream(OutStr);
        asserterror Attachment.ExportToStream(OutStr);
        Assert.AreEqual(DocumentError, GetLastErrorText(), 'The stream read shows the same general text.');
        asserterror Incoming.GetContent(Blob);
        Assert.AreEqual(DocumentError, GetLastErrorText(), 'The incoming read shows the same general text.');
        LowerPermissions.StopLoggingNAVPermissions();

        // A user with storage rights keeps the connector's detailed error.
        asserterror Attachment.GetAsTempBlob(Blob);
        Assert.IsTrue(StrPos(GetLastErrorText(), Path) > 0, 'Storage users still see which file failed.');
    end;

    [Test]
    procedure ReadFailure_DisabledConnection_HidesDetails()
    var
        Attachment: Record "Document Attachment";
        Link: Record "Storage Attachment Link ori";
        Setup: Record "Storage Setup ori";
        Blob: Codeunit "Temp Blob";
    begin
        Initialize(true);
        CreateDocumentAttachment(Attachment);
        Offload(Enum::"Storage Attachment Target ori"::DocumentAttachment, Attachment.SystemId);
        Link.Get(Database::"Document Attachment", Attachment.SystemId);
        Setup.Get(StorageCode);
        Setup.Enabled := false;
        Setup.Modify();
        Attachment.GetBySystemId(Attachment.SystemId);
        Commit();
        LowerToNativeUser();
        asserterror Attachment.GetAsTempBlob(Blob);
        AssertNoDetails(GetLastErrorText(), Link."Storage Path");
        LowerPermissions.StopLoggingNAVPermissions();
        asserterror Attachment.GetAsTempBlob(Blob);
        Assert.IsTrue(StrPos(GetLastErrorText(), StorageCode) > 0, 'Storage users still see the disabled connection.');
    end;

    [Test]
    procedure ReadFailure_ConnectorRefusal_HidesDetails()
    var
        Attachment: Record "Document Attachment";
        Link: Record "Storage Attachment Link ori";
        External: Codeunit "Storage External 282 ori";
        Blob: Codeunit "Temp Blob";
    begin
        Initialize(false);
        CreateDocumentAttachment(Attachment);
        Offload(Enum::"Storage Attachment Target ori"::DocumentAttachment, Attachment.SystemId);
        Link.Get(Database::"Document Attachment", Attachment.SystemId);
        Attachment.GetBySystemId(Attachment.SystemId);
        Commit();
        External.RefuseRead(SecretTok);
        LowerToNativeUser();
        asserterror Attachment.GetAsTempBlob(Blob);
        AssertNoDetails(GetLastErrorText(), Link."Storage Path");
        LowerPermissions.StopLoggingNAVPermissions();
        asserterror Attachment.GetAsTempBlob(Blob);
        Assert.IsTrue(StrPos(GetLastErrorText(), SecretTok) > 0, 'Storage users still see the provider text.');
        External.Configure(false, false);
    end;

    local procedure DocumentAttachmentExternal(UseMock: Boolean)
    var
        Attachment: Record "Document Attachment";
    begin
        Initialize(UseMock);
        CreateDocumentAttachment(Attachment);
        Offload(Enum::"Storage Attachment Target ori"::DocumentAttachment, Attachment.SystemId);
        Attachment.GetBySystemId(Attachment.SystemId);
        Commit();
        LowerToNativeUser();
        AssertDocumentContent(Attachment);
        LowerPermissions.StopLoggingNAVPermissions();
    end;

    local procedure IncomingAttachmentExternal(UseMock: Boolean)
    var
        Attachment: Record "Incoming Document Attachment";
    begin
        Initialize(UseMock);
        CreateIncomingAttachment(Attachment);
        Offload(Enum::"Storage Attachment Target ori"::IncomingDocument, Attachment.SystemId);
        Attachment.GetBySystemId(Attachment.SystemId);
        Commit();
        LowerToNativeUser();
        AssertIncomingContent(Attachment);
        LowerPermissions.StopLoggingNAVPermissions();
    end;

    local procedure DataExchangeRun(External: Boolean; UseMock: Boolean)
    var
        Attachment: Record "Incoming Document Attachment";
        Incoming: Record "Incoming Document";
        DataExchangeType: Record "Data Exchange Type";
        Target: Record "DataExch Test Target ori";
        DefCode: Code[20];
    begin
        Initialize(UseMock);
        Target.DeleteAll();
        DefCode := Fixture.CreateImportDefinition(0);
        DataExchangeType.Init();
        DataExchangeType.Code := DefCode;
        DataExchangeType."Data Exch. Def. Code" := DefCode;
        DataExchangeType.Insert();
        CreateIncomingAttachment(Attachment);
        if External then
            Offload(Enum::"Storage Attachment Target ori"::IncomingDocument, Attachment.SystemId);
        Incoming.Get(Attachment."Incoming Document Entry No.");
        Incoming."Data Exchange Type" := DefCode;
        Incoming.Modify();
        Commit();
        LowerToNativeUser();
        Codeunit.Run(Codeunit::"Incoming Doc. with Data. Exch.", Incoming);
        LowerPermissions.StopLoggingNAVPermissions();
        Assert.IsTrue(Target.FindFirst(), 'The data exchange read the attachment content.');
        Assert.AreEqual('X355', Target.Code, 'The imported row comes from the attachment.');
    end;

    local procedure Initialize(UseMock: Boolean)
    var
        Setup: Record "Storage Setup ori";
        MockState: Codeunit "Storage Mock State";
        External: Codeunit "Storage External 282 ori";
    begin
        LowerPermissions.StopLoggingNAVPermissions();
        StorageCode := CopyStr('X355' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(StorageCode));
        MockState.Reset();
        External.Configure(false, false);
        Setup.Init();
        Setup.Code := StorageCode;
        Setup.Enabled := true;
        Setup."Storage Type" := Setup."Storage Type"::"External 282";
        if UseMock then
            Setup."Storage Type" := Setup."Storage Type"::Mock;
        Setup.Insert(true);
    end;

    local procedure LowerToNativeUser()
    begin
        LowerPermissions.StartLoggingNAVPermissions();
        LowerPermissions.SetExactPermissionSet('D365 BUS FULL ACCESS');
        LowerPermissions.AddPermissionSet('Att355 Native ori');
        Assert.IsTrue(LowerPermissions.HasChangedPermissions(), 'The native BC user permissions are active.');
    end;

    local procedure CreateDocumentAttachment(var Attachment: Record "Document Attachment")
    var
        Customer: Record Customer;
        Blob: Codeunit "Temp Blob";
        RecRef: RecordRef;
        Stream: OutStream;
    begin
        Customer.Init();
        Customer."No." := CopyStr('X355' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(Customer."No."));
        Customer.Insert(true);
        RecRef.GetTable(Customer);
        Blob.CreateOutStream(Stream);
        Stream.WriteText(ContentTok);
        Attachment.SaveAttachment(RecRef, 'X355.txt', Blob);
    end;

    local procedure CreateIncomingAttachment(var Attachment: Record "Incoming Document Attachment")
    var
        Incoming: Record "Incoming Document";
        Blob: Codeunit "Temp Blob";
        Output: OutStream;
        Input: InStream;
    begin
        Incoming.Get(Fixture.CreateIncomingDocument('X355 incoming'));
        Blob.CreateOutStream(Output);
        Output.WriteText(ContentTok);
        Blob.CreateInStream(Input);
        Incoming.AddAttachmentFromStream(Attachment, 'X355', 'csv', Input);
    end;

    local procedure Offload(Target: Enum "Storage Attachment Target ori"; RecSystemId: Guid)
    var
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
        Result: JsonObject;
    begin
        if Target = Target::DocumentAttachment then
            Request.Add('target', 'DocumentAttachment')
        else
            Request.Add('target', 'IncomingDocument');
        Request.Add('systemId', Format(RecSystemId, 0, 4));
        Request.Add('storageCode', StorageCode);
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(Request);
        Assert.IsTrue(AttachmentMgt.Offload(TempArgument, Result), 'Offload succeeds.');
    end;

    local procedure AssertDocumentContent(var Attachment: Record "Document Attachment")
    var
        Blob: Codeunit "Temp Blob";
        StreamBlob: Codeunit "Temp Blob";
        OutStr: OutStream;
        InStr: InStream;
    begin
        Attachment.GetAsTempBlob(Blob);
        AssertBytes(Blob);
        StreamBlob.CreateOutStream(OutStr);
        Attachment.ExportToStream(OutStr);
        StreamBlob.CreateInStream(InStr);
        AssertBytes(StreamBlob);
    end;

    local procedure AssertIncomingContent(var Attachment: Record "Incoming Document Attachment")
    var
        Blob: Codeunit "Temp Blob";
    begin
        Attachment.GetContent(Blob);
        AssertBytes(Blob);
    end;

    local procedure AssertBytes(var Blob: Codeunit "Temp Blob")
    var
        Stream: InStream;
        Content: Text;
    begin
        Blob.CreateInStream(Stream);
        Stream.ReadText(Content);
        Assert.AreEqual(ContentTok, Content, 'The read returns the original bytes.');
    end;

    local procedure AssertRefused(MessageType: Enum "Message Type ori"; Request: JsonObject)
    var
        Response: JsonObject;
        StatusToken: JsonToken;
    begin
        Response := Fixture.Dispatch(MessageType, Request);
        Assert.IsTrue(Response.Get('status', StatusToken), 'The response has a status.');
        Assert.AreEqual('Error', StatusToken.AsValue().AsText(), 'A user without storage rights is refused.');
    end;

    local procedure AssertNoDetails(ErrorText: Text; Path: Text)
    begin
        Assert.AreNotEqual('', ErrorText, 'The failed read raises an error.');
        Assert.AreEqual(0, StrPos(ErrorText, Path), 'No storage path.');
        Assert.AreEqual(0, StrPos(ErrorText, StorageCode), 'No storage code.');
        Assert.AreEqual(0, StrPos(ErrorText, SecretTok), 'No provider text.');
        Assert.AreEqual(0, StrPos(ErrorText, 'X355'), 'No file or storage identifier.');
        Assert.AreEqual(0, StrPos(ErrorText, 'Storage Attachment Link ori'), 'Not a permission error on the link.');
        Assert.AreEqual(0, StrPos(ErrorText, 'Storage Setup ori'), 'Not a permission error on the setup.');
    end;

    local procedure FileExists(Path: Text): Boolean
    var
        Setup: Record "Storage Setup ori";
        Connector: Interface "Storage Connector ori";
    begin
        Setup.Get(StorageCode);
        Connector := Setup."Storage Type";
        exit(Connector.FileExists(Setup, Path));
    end;
}
