namespace Origo.Bifrost.Attachments.Test;

using Microsoft.Sales.Customer;
using Origo.Bifrost;
using System.IO;
using System.TestLibraries.Utilities;
using System.Text;
using System.Utilities;

/// <summary>Story #299: DataExchange.Export.Run with output staged, through the public dispatcher.</summary>
codeunit 96298 "DataExch Export Staged299 ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Fixture: Codeunit "DataExch Fixture ori";
        LibraryAssert: Codeunit "Library Assert";
        Staging: Codeunit "Blob Staging ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        CustomerViewTok: Label 'WHERE(No.=FILTER(%1))', Locked = true;

    /// <summary>AC1: a file above 1 MB is staged with the same bytes that storage delivery writes.</summary>
    [Test]
    procedure AC01_OverOneMegabyte_StagedEqualsStorage()
    var
        Writer: Codeunit "DataExch Test Big Writer ori";
        MockState: Codeunit "Storage Mock State";
        Request: JsonObject;
        Stored: JsonObject;
        Staged: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := Prepare(Request, true);
        Writer.SetMode(0);
        Request.Add('storageCode', Fixture.StorageCode());
        Request.Add('path', 'out/s299big.csv');
        Stored := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);
        AssertSuccess(Stored);

        Request.Remove('storageCode');
        Request.Remove('path');
        Request.Add('output', 'staged');
        Writer.SetMode(0);
        Staged := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);
        AssertSuccess(Staged);

        LibraryAssert.IsTrue(Fixture.ReadInt(Fixture.Data(Staged), 'byteSize') > 1048576, 'The file is above 1 MB.');
        LibraryAssert.AreEqual(MockState.GetFileContent('out/s299big.csv'), StagedBase64(Staged), 'Staged bytes equal the storage bytes.');
        LibraryAssert.AreEqual(Fixture.ReadInt(Fixture.Data(Stored), 'contentLength'), Fixture.ReadInt(Fixture.Data(Staged), 'byteSize'), 'Same size.');
        LibraryAssert.AreEqual(1, Fixture.ReadInt(Fixture.Data(Staged), 'recordCount'), 'recordCount.');
        LibraryAssert.AreEqual(2, EntryCount(DefCode), 'Each successful export keeps its entry.');
    end;

    /// <summary>AC1: the standard CSV export answers the staging fields and no inline or storage fields.</summary>
    [Test]
    procedure AC01_Csv_AnswerFieldsAndDefaults()
    var
        TempBlob: Codeunit "Temp Blob";
        Request: JsonObject;
        Response: JsonObject;
        Data: JsonObject;
        ContentType: Text;
        FileName: Text;
        StagingId: Guid;
    begin
        Prepare(Request, false);
        Request.Add('output', 'Staged');
        Request.Add('inline', false);
        Request.Add('fileName', 's299.csv');

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);

        AssertSuccess(Response);
        Data := Fixture.Data(Response);
        LibraryAssert.IsTrue(Fixture.ReadBool(Data, 'staged'), 'staged.');
        LibraryAssert.AreEqual('s299.csv', Fixture.ReadText(Data, 'fileName'), 'fileName.');
        LibraryAssert.AreEqual('text/csv', Fixture.ReadText(Data, 'contentType'), 'Default for Variable Text.');
        LibraryAssert.IsFalse(Data.Contains('contentBase64'), 'Nothing inline.');
        LibraryAssert.IsFalse(Data.Contains('storageCode'), 'Nothing in storage.');
        LibraryAssert.AreEqual(Fixture.ReadText(Data, 'stagingId'), LowerCase(Fixture.ReadText(Data, 'stagingId')), 'Lowercase id.');
        LibraryAssert.AreEqual(36, StrLen(Fixture.ReadText(Data, 'stagingId')), 'GUID without braces.');
        Evaluate(StagingId, Fixture.ReadText(Data, 'stagingId'));
        LibraryAssert.IsTrue(Staging.Take(StagingId, TempBlob, ContentType, FileName), 'The caller consumes the staged file.');
        LibraryAssert.IsFalse(Staging.Exists(StagingId), 'The consumed file is cleaned up.');
        LibraryAssert.AreEqual('text/csv', ContentType, 'Stored content type.');
        LibraryAssert.AreEqual('s299.csv', FileName, 'Stored file name.');
        LibraryAssert.AreEqual(Fixture.ReadInt(Data, 'byteSize'), TempBlob.Length(), 'byteSize.');
        LibraryAssert.AreEqual(Fixture.ReadInt(Data, 'byteSize'), Fixture.ReadInt(Data, 'contentLength'), 'contentLength stays.');
    end;

    /// <summary>Default content type follows the file type of the definition; a caller contentType wins.</summary>
    [Test]
    procedure ContentType_DefaultsByFileTypeAndCallerWins()
    var
        DataExchDef: Record "Data Exch. Def";
    begin
        CheckContentType(DataExchDef."File Type"::Xml, '', 'application/xml');
        CheckContentType(DataExchDef."File Type"::Json, '', 'application/json');
        CheckContentType(DataExchDef."File Type"::"Fixed Text", '', 'application/octet-stream');
        CheckContentType(DataExchDef."File Type"::Xml, 'text/plain; charset=utf-8', 'text/plain; charset=utf-8');
        CheckContentType(DataExchDef."File Type"::Xml, PadStr('a/', 100, 'b'), PadStr('a/', 100, 'b'));
    end;

    /// <summary>AC2: output staged is exclusive and no other value is accepted; nothing is written, in both languages.</summary>
    [Test]
    procedure AC02_UnclearRequests_RefusedBeforeWrite()
    var
        Value: JsonValue;
        LanguageId: Integer;
    begin
        foreach LanguageId in Languages() do begin
            CheckRefusal(LanguageId, 'storageCode', Text(Fixture.StorageCode()), 'InvalidParameter', 'storageCode');
            CheckRefusal(LanguageId, 'storageCode', Text(''), 'InvalidParameter', 'storageCode');
            CheckRefusal(LanguageId, 'path', Text('out/x.csv'), 'InvalidParameter', 'path');
            CheckRefusal(LanguageId, 'folderPath', Text('out'), 'InvalidParameter', 'folderPath');
            CheckRefusal(LanguageId, 'inline', Bool(true), 'InvalidParameter', 'inline');
            CheckRefusal(LanguageId, 'inline', Text('maybe'), 'InvalidParameterFormat', 'inline');
            CheckRefusal(LanguageId, 'output', Text('base64'), 'InvalidParameter', 'output');
            CheckRefusal(LanguageId, 'output', Text('text'), 'InvalidParameter', 'output');
            CheckRefusal(LanguageId, 'output', Text(''), 'MissingParameter', 'output');
            Value.SetValueToNull();
            CheckRefusal(LanguageId, 'output', Value.AsToken(), 'MissingParameter', 'output');
            CheckRefusal(LanguageId, 'output', Bool(true), 'InvalidParameterFormat', 'output');
            CheckRefusal(LanguageId, 'contentType', Bool(true), 'InvalidParameterFormat', 'contentType');
            CheckRefusal(LanguageId, 'contentType', Text(PadStr('a/', 101, 'b')), 'InvalidParameterFormat', 'contentType');
        end;
    end;

    /// <summary>AC3: a writer failure leaves no staged file and no entry.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC03_WriterFailure_LeavesNothing()
    begin
        CheckFailure(4, 'Test writer failure.');
    end;

    /// <summary>AC3: an empty file leaves no staged file and no entry.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC03_EmptyFile_LeavesNothing()
    begin
        CheckFailure(3, '');
    end;

    /// <summary>AC5: without output the request behaves as before; contentType is not read.</summary>
    [Test]
    procedure AC05_WithoutOutput_Unchanged()
    var
        Request: JsonObject;
        Response: JsonObject;
        StagedRows: Integer;
    begin
        Prepare(Request, false);
        Request.Add('inline', true);
        Request.Add('contentType', 'application/pdf');
        StagedRows := StagingCount();

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);

        AssertSuccess(Response);
        LibraryAssert.AreNotEqual('', Fixture.ReadText(Fixture.Data(Response), 'contentBase64'), 'Inline content.');
        LibraryAssert.IsFalse(Fixture.Data(Response).Contains('staged'), 'No staging fields.');
        LibraryAssert.IsFalse(Fixture.Data(Response).Contains('contentType'), 'No contentType field.');
        LibraryAssert.AreEqual(StagedRows, StagingCount(), 'Nothing staged.');
    end;

    /// <summary>The Data Exchange role stages an export with source read permission, without source write permission.</summary>
    [Test]
    procedure Permission_DataExchRole_StagesExport()
    var
        Customer: Record Customer;
        Request: JsonObject;
        Response: JsonObject;
    begin
        Prepare(Request, false);
        Request.Add('output', 'staged');
        LowerPermissions.StopLoggingNAVPermissions();
        Commit();
        LowerPermissions.StartLoggingNAVPermissions();
        LowerPermissions.SetExactPermissionSet('Storage79 Test ori');
        LowerPermissions.AddPermissionSet('BIFROST API ori');
        LowerPermissions.AddPermissionSet('BIFROST DataExch ori');
        LowerPermissions.AddPermissionSet('Storage79 DxRows ori');
        LibraryAssert.IsFalse(Customer.ReadPermission(), 'Source read is not included in the Data Exchange role.');
        LibraryAssert.IsFalse(Customer.WritePermission(), 'Restricted permissions are active.');

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);
        LibraryAssert.AreEqual('Error', Fixture.ReadText(Response, 'status'), 'Source read is required.');
        LibraryAssert.AreEqual('PermissionDenied', Fixture.ReadText(Response, 'code'), 'Missing source read is denied.');

        LowerPermissions.AddPermissionSet('Storage79 Target ori');
        LibraryAssert.IsTrue(Customer.ReadPermission(), 'The export can read its source records.');
        LibraryAssert.IsFalse(Customer.WritePermission(), 'Source write remains denied.');

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);

        LowerPermissions.SetOutsideO365Scope();
        AssertSuccess(Response);
        LibraryAssert.IsTrue(Fixture.ReadBool(Fixture.Data(Response), 'staged'), 'staged.');
    end;

    local procedure CheckContentType(FileType: Option; Sent: Text; Expected: Text)
    var
        DataExchDef: Record "Data Exch. Def";
        ColumnDef: Record "Data Exch. Column Def";
        Writer: Codeunit "DataExch Test Big Writer ori";
        Request: JsonObject;
        Response: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := Prepare(Request, true);
        DataExchDef.Get(DefCode);
        DataExchDef."File Type" := FileType;
        DataExchDef.Modify();
        // A fixed-width definition needs a width on every column.
        ColumnDef.SetRange("Data Exch. Def Code", DefCode);
        ColumnDef.ModifyAll(Length, 100);
        Writer.SetMode(1);
        Request.Add('output', 'staged');
        if Sent <> '' then
            Request.Add('contentType', Sent);
        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);
        AssertSuccess(Response);
        LibraryAssert.AreEqual(Expected, Fixture.ReadText(Fixture.Data(Response), 'contentType'), 'contentType.');
    end;

    local procedure CheckRefusal(LanguageId: Integer; ParameterName: Text; Value: JsonToken; ExpectedCode: Text; Parameter: Text)
    var
        MockState: Codeunit "Storage Mock State";
        Dispatcher: Codeunit "Dispatcher ori";
        Confirmation: Codeunit "Storage Test Confirmation ori";
        Request: JsonObject;
        Response: JsonObject;
        DefCode: Code[20];
        StagedRows: Integer;
    begin
        DefCode := Prepare(Request, false);
        if ParameterName <> 'output' then
            Request.Add('output', 'staged');
        Request.Add(ParameterName, Value);
        StagedRows := StagingCount();

        Response := Confirmation.Dispatch(Dispatcher, "Message Type ori"::"DataExchange.Export.Run", Request, LanguageId, false);

        Fixture.AssertRefusal(Response, ExpectedCode, Parameter);
        LibraryAssert.AreEqual(0, EntryCount(DefCode), 'No entry: ' + ParameterName);
        LibraryAssert.AreEqual(StagedRows, StagingCount(), 'Nothing staged: ' + ParameterName);
        LibraryAssert.IsFalse(MockState.HasFile('out/x.csv'), 'Nothing in storage: ' + ParameterName);
    end;

    local procedure CheckFailure(Mode: Integer; ErrorPart: Text)
    var
        Writer: Codeunit "DataExch Test Big Writer ori";
        Request: JsonObject;
        DefCode: Code[20];
        StagedRows: Integer;
    begin
        DefCode := Prepare(Request, true);
        Request.Add('output', 'staged');
        StagedRows := StagingCount();
        Commit();
        Writer.SetMode(Mode);

        asserterror Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);

        if ErrorPart <> '' then
            LibraryAssert.IsTrue(GetLastErrorText().Contains(ErrorPart), GetLastErrorText())
        else
            LibraryAssert.IsTrue(GetLastErrorText().Contains(DefCode), GetLastErrorText());
        LibraryAssert.AreEqual(0, EntryCount(DefCode), 'No entry.');
        LibraryAssert.AreEqual(StagedRows, StagingCount(), 'No staged file.');
    end;

    local procedure Prepare(var Request: JsonObject; TestWriter: Boolean) DefCode: Code[20]
    var
        DataExchDef: Record "Data Exch. Def";
        CustomerNos: List of [Code[20]];
    begin
        Clear(Request);
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateExportDefinition();
        if TestWriter then begin
            DataExchDef.Get(DefCode);
            DataExchDef."Reading/Writing Codeunit" := Codeunit::"DataExch Test Big Writer ori";
            DataExchDef.Modify();
        end;
        CustomerNos := Fixture.CreateCustomers(1, 'DXE 299');
        Request.Add('dataExchDefCode', DefCode);
        Request.Add('tableId', Database::Customer);
        Request.Add('tableView', StrSubstNo(CustomerViewTok, CustomerNos.Get(1)));
    end;

    local procedure StagedBase64(Response: JsonObject): Text
    var
        Base64Convert: Codeunit "Base64 Convert";
        TempBlob: Codeunit "Temp Blob";
        ContentInStream: InStream;
        StagingId: Guid;
    begin
        Evaluate(StagingId, Fixture.ReadText(Fixture.Data(Response), 'stagingId'));
        LibraryAssert.IsTrue(Staging.Take(StagingId, TempBlob), 'Staged file.');
        LibraryAssert.IsFalse(Staging.Exists(StagingId), 'The consumed file is cleaned up.');
        TempBlob.CreateInStream(ContentInStream);
        exit(Base64Convert.ToBase64(ContentInStream));
    end;

    local procedure StagingCount(): Integer
    var
        BlobStaging: RecordRef;
    begin
        // Foundation's "Blob Staging ori" table is internal to Foundation; count it by number.
        BlobStaging.Open(10078382);
        exit(BlobStaging.Count());
    end;

    local procedure EntryCount(DefCode: Code[20]): Integer
    var
        DataExch: Record "Data Exch.";
    begin
        DataExch.SetRange("Data Exch. Def Code", DefCode);
        exit(DataExch.Count());
    end;

    local procedure AssertSuccess(Response: JsonObject)
    begin
        LibraryAssert.AreEqual('Success', Fixture.ReadText(Response, 'status'), Fixture.ReadText(Response, 'error'));
    end;

    local procedure Text(Content: Text): JsonToken
    var
        Value: JsonValue;
    begin
        Value.SetValue(Content);
        exit(Value.AsToken());
    end;

    local procedure Bool(Content: Boolean): JsonToken
    var
        Value: JsonValue;
    begin
        Value.SetValue(Content);
        exit(Value.AsToken());
    end;

    local procedure Languages() Result: List of [Integer]
    begin
        Result.Add(1033);
        Result.Add(1039);
    end;
}
