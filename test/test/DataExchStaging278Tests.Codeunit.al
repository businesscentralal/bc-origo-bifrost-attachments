namespace Origo.Bifrost.Attachments.Test;

using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.IO;
using System.TestLibraries.Utilities;
using System.Utilities;

/// <summary>Story #278: staged imports through the public dispatcher, with real readers, rollback and cleanup.</summary>
codeunit 96289 "DataExch Staging 278 Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Fixture: Codeunit "DataExch Fixture ori";
        LibraryAssert: Codeunit "Library Assert";
        Staging: Codeunit "Blob Staging ori";

    /// <summary>AC01: verifies csv fieldsmatchinline in English and Icelandic.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC01_Csv_FieldsMatchInline()
    var
        LanguageId: Integer;
    begin
        // Story #278, AC01 | Time: independent of Today/WorkDate | Risk: real Foundation staging transaction.
        foreach LanguageId in Languages() do
            CheckParity(false, false, LanguageId);
    end;

    /// <summary>AC02: verifies xml fieldsmatchinline in English and Icelandic.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC02_Xml_FieldsMatchInline()
    var
        LanguageId: Integer;
    begin
        // Story #278, AC02 | Time: independent of Today/WorkDate | Risk: real Foundation staging transaction.
        foreach LanguageId in Languages() do
            CheckParity(true, false, LanguageId);
    end;

    /// <summary>AC02: verifies contenttype doesnotselectparser in English and Icelandic.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC02_ContentType_DoesNotSelectParser()
    var
        LanguageId: Integer;
    begin
        // Story #278, AC02 | Time: independent of Today/WorkDate | Risk: real Foundation staging transaction.
        foreach LanguageId in Languages() do
            CheckParity(false, true, LanguageId);
    end;

    /// <summary>AC02: verifies jsonwithoutreader keepsstaging in English and Icelandic.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC02_JsonWithoutReader_KeepsStaging()
    var
        LanguageId: Integer;
    begin
        // Story #278, AC02 | Time: independent of Today/WorkDate | Risk: real Foundation staging transaction.
        foreach LanguageId in Languages() do
            CheckMissingReader(LanguageId);
    end;

    /// <summary>AC03: verifies formatfailure retrysameid in English and Icelandic.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC03_FormatFailure_RetrySameId()
    var
        LanguageId: Integer;
    begin
        // Story #278, AC03 | Time: independent of Today/WorkDate | Risk: real Foundation staging transaction.
        foreach LanguageId in Languages() do
            CheckRollback(false, LanguageId);
    end;

    /// <summary>AC03: verifies readerfailure retrysameid in English and Icelandic.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC03_ReaderFailure_RetrySameId()
    var
        LanguageId: Integer;
    begin
        // Story #278, AC03 | Time: independent of Today/WorkDate | Risk: real Foundation staging transaction.
        foreach LanguageId in Languages() do
            CheckRollback(true, LanguageId);
    end;

    /// <summary>AC04: verifies unknownandused samerefusal in English and Icelandic.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC04_UnknownAndUsed_SameRefusal()
    var
        LanguageId: Integer;
    begin
        // Story #278, AC04 | Time: independent of Today/WorkDate | Risk: real Foundation staging transaction.
        foreach LanguageId in Languages() do
            CheckMissingStaging(LanguageId);
    end;

    /// <summary>AC05: verifies competingsources notake in English and Icelandic.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC05_CompetingSources_NoTake()
    var
        LanguageId: Integer;
    begin
        // Story #278, AC05 | Time: independent of Today/WorkDate | Risk: real Foundation staging transaction.
        foreach LanguageId in Languages() do
            CheckSources(LanguageId);
    end;

    /// <summary>AC05: verifies invalidstaging refused in English and Icelandic.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC05_InvalidStaging_Refused()
    var
        LanguageId: Integer;
    begin
        // Story #278, AC05 | Time: independent of Today/WorkDate | Risk: real Foundation staging transaction.
        foreach LanguageId in Languages() do
            CheckInvalidStaging(LanguageId);
    end;

    /// <summary>AC06: verifies emptystaging kept in English and Icelandic.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC06_EmptyStaging_Kept()
    var
        LanguageId: Integer;
    begin
        // Story #278, AC06 | Time: independent of Today/WorkDate | Risk: real Foundation staging transaction.
        foreach LanguageId in Languages() do
            CheckEmpty(LanguageId);
    end;

    /// <summary>AC07: verifies processingerror consumesstaging in English and Icelandic.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC07_ProcessingError_ConsumesStaging()
    var
        LanguageId: Integer;
    begin
        // Story #278, AC07 | Time: independent of Today/WorkDate | Risk: real Foundation staging transaction.
        foreach LanguageId in Languages() do
            CheckProcessing(LanguageId);
    end;

    /// <summary>AC08: verifies storageresponse unchanged in English and Icelandic.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC08_StorageResponse_Unchanged()
    var
        LanguageId: Integer;
    begin
        // Story #278, AC08 | Time: independent of Today/WorkDate | Risk: real Foundation staging transaction.
        foreach LanguageId in Languages() do
            CheckStorage(LanguageId);
    end;

    /// <summary>AC08: verifies filenameoverride used in English and Icelandic.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC08_FileNameOverride_Used()
    var
        LanguageId: Integer;
    begin
        // Story #278, AC08 | Time: independent of Today/WorkDate | Risk: real Foundation staging transaction.
        foreach LanguageId in Languages() do
            CheckFileName(LanguageId);
    end;

    /// <summary>AC03: verifies definitionfailure keepsstaging in English and Icelandic.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC03_DefinitionFailure_KeepsStaging()
    var
        LanguageId: Integer;
    begin
        // Story #278, AC03 | Time: independent of Today/WorkDate | Risk: real Foundation staging transaction.
        foreach LanguageId in Languages() do
            CheckDefinition(LanguageId);
    end;

    local procedure Languages() Result: List of [Integer]
    begin
        Result.Add(1033);
        Result.Add(1039);
    end;

    local procedure Dispatch(Request: JsonObject; LanguageId: Integer): JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        Confirmation: Codeunit "Storage Test Confirmation ori";
    begin
        // The public API is the user surface; no page action implements Import.Run.
        exit(Confirmation.Dispatch(Dispatcher, "Message Type ori"::"DataExchange.Import.Run", Request, LanguageId, false));
    end;

    local procedure Stage(Content: Text; ContentType: Text; FileName: Text) StagingId: Guid
    var
        Blob: Codeunit "Temp Blob";
        Output: OutStream;
        Input: InStream;
    begin
        Blob.CreateOutStream(Output, TextEncoding::UTF8);
        if Content <> '' then
            Output.WriteText(Content);
        Blob.CreateInStream(Input);
        StagingId := Staging.Create(Input, FileName, ContentType, 'X278');
        Commit();
    end;

    local procedure RequestFor(DefCode: Code[20]; StagingId: Guid) Request: JsonObject
    begin
        Request.Add('dataExchDefCode', DefCode);
        Request.Add('stagingId', Format(StagingId, 0, 4));
    end;

    local procedure CheckParity(XmlSource: Boolean; UnrelatedType: Boolean; LanguageId: Integer)
    var
        Request: JsonObject;
        StagedData: JsonObject;
        InlineData: JsonObject;
        DefCode: Code[20];
        StagingId: Guid;
        Content: Text;
        ContentType: Text;
    begin
        DefCode := Fixture.CreateImportDefinition(0);
        Content := Fixture.TwoLineCsv(false);
        ContentType := 'text/csv';
        if XmlSource then begin
            ConfigureXml(DefCode);
            Content := '<rows><row><code>X1</code><name>First</name><amount>12.5</amount></row><row><code>X2</code><name>Second</name><amount>7</amount></row></rows>';
            ContentType := 'application/xml';
        end;
        if UnrelatedType then
            ContentType := 'application/octet-stream';
        StagingId := Stage(Content, ContentType, 'X278-source.dat');
        StagedData := Fixture.Data(Dispatch(RequestFor(DefCode, StagingId), LanguageId));
        LibraryAssert.AreEqual(Format(StagingId, 0, 4), Fixture.ReadText(StagedData, 'stagingId'), 'Canonical staging id.');
        LibraryAssert.IsTrue(Fixture.ReadBool(StagedData, 'stagingConsumed'), 'Success consumes staging.');
        LibraryAssert.IsFalse(Staging.Exists(StagingId), 'Staging no longer exists.');
        LibraryAssert.AreEqual('X278-source.dat', Fixture.ReadText(StagedData, 'fileName'), 'Staging file name is the default.');
        Request.Add('dataExchDefCode', DefCode);
        Request.Add('contentBase64', Fixture.Encode(Content));
        InlineData := Fixture.Data(Dispatch(Request, LanguageId));
        AssertLegacyShape(InlineData);
        CompareFields(Fixture.ReadInt(InlineData, 'entryNo'), Fixture.ReadInt(StagedData, 'entryNo'));
        AssertOwnerAndMarker(Fixture.ReadInt(InlineData, 'entryNo'));
        AssertOwnerAndMarker(Fixture.ReadInt(StagedData, 'entryNo'));
        Cleanup(DefCode);
    end;

    local procedure ConfigureXml(DefCode: Code[20])
    var
        Definition: Record "Data Exch. Def";
        Line: Record "Data Exch. Line Def";
        Column: Record "Data Exch. Column Def";
    begin
        Definition.Get(DefCode);
        Definition."File Type" := Definition."File Type"::Xml;
        Definition."Reading/Writing XMLport" := 0;
        Definition."Reading/Writing Codeunit" := Codeunit::"Import XML File to Data Exch.";
        Definition.Modify();
        Line.SetRange("Data Exch. Def Code", DefCode);
        Line.FindFirst();
        Line."Data Line Tag" := '/rows/row';
        Line.Modify();
        Column.SetRange("Data Exch. Def Code", DefCode);
        if Column.FindSet() then
            repeat
                case Column."Column No." of
                    1: Column.Path := '/rows/row/code';
                    2: Column.Path := '/rows/row/name';
                    3: Column.Path := '/rows/row/amount';
                end;
                Column.Modify();
            until Column.Next() = 0;
    end;

    local procedure CompareFields(InlineNo: Integer; StagedNo: Integer)
    var
        InlineField: Record "Data Exch. Field";
        StagedField: Record "Data Exch. Field";
    begin
        InlineField.SetRange("Data Exch. No.", InlineNo);
        StagedField.SetRange("Data Exch. No.", StagedNo);
        LibraryAssert.IsTrue(InlineField.Count() > 0, 'The real reader produced fields.');
        LibraryAssert.AreEqual(InlineField.Count(), StagedField.Count(), 'Same field count.');
        InlineField.FindSet();
        StagedField.FindSet();
        repeat
            LibraryAssert.AreEqual(InlineField."Line No.", StagedField."Line No.", 'Same line.');
            LibraryAssert.AreEqual(InlineField."Column No.", StagedField."Column No.", 'Same column.');
            LibraryAssert.AreEqual(InlineField."Data Exch. Line Def Code", StagedField."Data Exch. Line Def Code", 'Same line definition.');
            LibraryAssert.AreEqual(InlineField.Value, StagedField.Value, 'Same parsed value.');
            StagedField.Next();
        until InlineField.Next() = 0;
    end;

    local procedure AssertOwnerAndMarker(EntryNo: Integer)
    var
        Entry: Record "Data Exch.";
        Link: Record "DataExch Entry Link ori";
    begin
        Entry.SetLoadFields(SystemCreatedBy);
        Entry.Get(EntryNo);
        LibraryAssert.AreEqual(UserSecurityId(), Entry.SystemCreatedBy, 'Platform owner is the caller.');
        LibraryAssert.IsTrue(Link.Get(EntryNo), 'Same Bifrost entry marker as an uploaded file.');
    end;

    local procedure CheckMissingReader(LanguageId: Integer)
    var
        Definition: Record "Data Exch. Def";
        DefCode: Code[20];
        StagingId: Guid;
    begin
        DefCode := Fixture.CreateImportDefinition(0);
        Definition.Get(DefCode);
        Definition."File Type" := Definition."File Type"::Json;
        Definition."Reading/Writing XMLport" := 0;
        Definition."Reading/Writing Codeunit" := 0;
        Definition.Modify();
        StagingId := Stage('{"rows":[]}', 'application/json', 'X278.json');
        Fixture.AssertRefusal(Dispatch(RequestFor(DefCode, StagingId), LanguageId), 'PreconditionFailed', 'dataExchDefCode');
        AssertKept(StagingId, DefCode);
        ReleaseStaging(StagingId);
        Cleanup(DefCode);
    end;

    local procedure CheckRollback(ReaderFailure: Boolean; LanguageId: Integer)
    var
        Definition: Record "Data Exch. Def";
        Response: JsonObject;
        DefCode: Code[20];
        StagingId: Guid;
        Content: Text;
    begin
        DefCode := Fixture.CreateImportDefinition(0);
        Definition.Get(DefCode);
        Content := Fixture.TwoLineCsv(false);
        if ReaderFailure then begin
            Definition."Header Lines" := 1;
            Content := 'code,name,amount';
        end else
            Definition."File Type" := Definition."File Type"::Xml;
        Definition.Modify();
        StagingId := Stage(Content, 'text/csv', 'X278-retry.csv');
        // Native dispatch raises after Take; the external API builds the error envelope.
        asserterror Dispatch(RequestFor(DefCode, StagingId), LanguageId);
        if not ReaderFailure then begin
            LibraryAssert.ExpectedError('stagingId');
            LibraryAssert.ExpectedError('XML');
        end else
            LibraryAssert.IsTrue(GetLastErrorText() <> '', 'The configured reader failed after insertion.');
        AssertKept(StagingId, DefCode);
        Definition.Get(DefCode);
        Definition."File Type" := Definition."File Type"::"Variable Text";
        Definition."Header Lines" := 0;
        Definition.Modify();
        Response := Fixture.Data(Dispatch(RequestFor(DefCode, StagingId), LanguageId));
        LibraryAssert.IsTrue(Fixture.ReadBool(Response, 'stagingConsumed'), 'Retry with same id succeeds.');
        LibraryAssert.IsFalse(Staging.Exists(StagingId), 'Successful retry takes the row.');
        Cleanup(DefCode);
    end;

    local procedure CheckMissingStaging(LanguageId: Integer)
    var
        UnknownResponse: JsonObject;
        UsedResponse: JsonObject;
        DefCode: Code[20];
        UnknownId: Guid;
        StagingId: Guid;
    begin
        DefCode := Fixture.CreateImportDefinition(0);
        UnknownId := CreateGuid();
        UnknownResponse := Dispatch(RequestFor(DefCode, UnknownId), LanguageId);
        Fixture.AssertRefusal(UnknownResponse, 'RecordNotFound', 'stagingId');
        StagingId := Stage(Fixture.TwoLineCsv(false), 'text/csv', 'X278.csv');
        Fixture.Data(Dispatch(RequestFor(DefCode, StagingId), LanguageId));
        UsedResponse := Dispatch(RequestFor(DefCode, StagingId), LanguageId);
        Fixture.AssertRefusal(UsedResponse, 'RecordNotFound', 'stagingId');
        LibraryAssert.AreEqual(Fixture.ReadText(UnknownResponse, 'error').Replace(Format(UnknownId, 0, 4), ''), Fixture.ReadText(UsedResponse, 'error').Replace(Format(StagingId, 0, 4), ''), 'Unknown and used ids have identical refusal text.');
        LibraryAssert.AreEqual(Fixture.ReadText(UnknownResponse, 'nextStep'), Fixture.ReadText(UsedResponse, 'nextStep'), 'Same nextStep.');
        // Foreign ids take the same Foundation Take=false branch. Manual two-user check per core PR #1197.
        Cleanup(DefCode);
    end;

    local procedure CheckSources(LanguageId: Integer)
    var
        Request: JsonObject;
        DefCode: Code[20];
        StagingId: Guid;
        SourceKey: Text;
        SourceKeys: List of [Text];
    begin
        DefCode := Fixture.CreateImportDefinition(0);
        StagingId := Stage(Fixture.TwoLineCsv(false), 'text/csv', 'X278.csv');
        SourceKeys.Add('contentBase64');
        SourceKeys.Add('storageCode');
        SourceKeys.Add('path');
        foreach SourceKey in SourceKeys do begin
            Request := RequestFor(DefCode, StagingId);
            Request.Add(SourceKey, '');
            Fixture.AssertRefusal(Dispatch(Request, LanguageId), 'InvalidParameter', 'contentBase64');
            AssertKept(StagingId, DefCode);
        end;
        Request.ReadFrom('{"stagingId":null,"contentBase64":null}');
        Request.Add('dataExchDefCode', DefCode);
        Fixture.AssertRefusal(Dispatch(Request, LanguageId), 'InvalidParameter', 'contentBase64');
        Clear(Request);
        Request.Add('dataExchDefCode', DefCode);
        Fixture.AssertRefusal(Dispatch(Request, LanguageId), 'MissingParameter', 'contentBase64');
        Request.Add('storageCode', '');
        LibraryAssert.AreEqual('Error', Fixture.ReadText(Dispatch(Request, LanguageId), 'status'), 'Incomplete storage pair retains reader validation.');
        ReleaseStaging(StagingId);
        Cleanup(DefCode);
    end;

    local procedure CheckInvalidStaging(LanguageId: Integer)
    var
        Request: JsonObject;
        DefCode: Code[20];
        Value: Text;
        Values: List of [Text];
    begin
        DefCode := Fixture.CreateImportDefinition(0);
        Values.Add('null');
        Values.Add('42');
        Values.Add('""');
        Values.Add('"not-a-guid"');
        foreach Value in Values do begin
            Request.ReadFrom('{"stagingId":' + Value + '}');
            Request.Add('dataExchDefCode', DefCode);
            LibraryAssert.AreEqual('Error', Fixture.ReadText(Dispatch(Request, LanguageId), 'status'), 'Invalid staging value is refused.');
        end;
        Cleanup(DefCode);
    end;

    local procedure CheckEmpty(LanguageId: Integer)
    var
        DefCode: Code[20];
        StagingId: Guid;
    begin
        DefCode := Fixture.CreateImportDefinition(0);
        StagingId := Stage('', 'text/csv', 'X278-empty.csv');
        asserterror Dispatch(RequestFor(DefCode, StagingId), LanguageId);
        LibraryAssert.ExpectedError('stagingId');
        AssertKept(StagingId, DefCode);
        ReleaseStaging(StagingId);
        Cleanup(DefCode);
    end;

    local procedure CheckProcessing(LanguageId: Integer)
    var
        Request: JsonObject;
        DataObject: JsonObject;
        ProcessResult: JsonObject;
        DefCode: Code[20];
        StagingId: Guid;
    begin
        DefCode := Fixture.CreateImportDefinition(0);
        Fixture.UseIntermediateTable(DefCode);
        StagingId := Stage(Fixture.TwoLineCsv(false), 'text/csv', 'X278.csv');
        Request := RequestFor(DefCode, StagingId);
        Request.Add('process', true);
        DataObject := Fixture.Data(Dispatch(Request, LanguageId));
        ProcessResult := Fixture.ReadObject(DataObject, 'processResult');
        LibraryAssert.IsFalse(Fixture.ReadBool(DataObject, 'processed'), 'Processing refused.');
        LibraryAssert.IsTrue(Fixture.ReadArray(ProcessResult, 'errors').Count() > 0, 'Processing error details retained.');
        LibraryAssert.IsTrue(Fixture.ReadBool(DataObject, 'stagingConsumed'), 'Successful import consumes staging despite processing errors.');
        LibraryAssert.IsFalse(Staging.Exists(StagingId), 'Take committed before processing.');
        AssertOwnerAndMarker(Fixture.ReadInt(DataObject, 'entryNo'));
        Cleanup(DefCode);
    end;

    local procedure CheckStorage(LanguageId: Integer)
    var
        MockState: Codeunit "Storage Mock State";
        Request: JsonObject;
        DataObject: JsonObject;
        DefCode: Code[20];
    begin
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(0);
        MockState.PutFile('X278/legacy.csv', Fixture.Encode(Fixture.TwoLineCsv(false)));
        Request.Add('dataExchDefCode', DefCode);
        Request.Add('storageCode', Fixture.StorageCode());
        Request.Add('path', 'X278/legacy.csv');
        DataObject := Fixture.Data(Dispatch(Request, LanguageId));
        AssertLegacyShape(DataObject);
        LibraryAssert.AreEqual(Fixture.StorageCode(), Fixture.ReadText(DataObject, 'storageCode'), 'Legacy storageCode.');
        LibraryAssert.AreEqual('X278/legacy.csv', Fixture.ReadText(DataObject, 'path'), 'Legacy path.');
        LibraryAssert.IsTrue(MockState.HasFile('X278/legacy.csv'), 'Storage source is unchanged.');
        MockState.RemoveFile('X278/legacy.csv');
        Cleanup(DefCode);
        Fixture.CleanupStorage(CopyStr(Fixture.StorageCode(), 1, 20));
    end;

    local procedure CheckFileName(LanguageId: Integer)
    var
        Request: JsonObject;
        DataObject: JsonObject;
        DefCode: Code[20];
        StagingId: Guid;
    begin
        DefCode := Fixture.CreateImportDefinition(0);
        StagingId := Stage(Fixture.TwoLineCsv(false), 'text/csv', 'X278-original.csv');
        Request := RequestFor(DefCode, StagingId);
        Request.Add('fileName', 'X278-override.csv');
        DataObject := Fixture.Data(Dispatch(Request, LanguageId));
        LibraryAssert.AreEqual('X278-override.csv', Fixture.ReadText(DataObject, 'fileName'), 'Explicit fileName overrides staging metadata.');
        Cleanup(DefCode);
    end;

    local procedure CheckDefinition(LanguageId: Integer)
    var
        Request: JsonObject;
        DefCode: Code[20];
        StagingId: Guid;
    begin
        DefCode := Fixture.CreateImportDefinition(0);
        StagingId := Stage(Fixture.TwoLineCsv(false), 'text/csv', 'X278.csv');
        Request := RequestFor('X278-NOT-FOUND', StagingId);
        Fixture.AssertRefusal(Dispatch(Request, LanguageId), 'RecordNotFound', 'dataExchDefCode');
        AssertKept(StagingId, DefCode);
        Fixture.Data(Dispatch(RequestFor(DefCode, StagingId), LanguageId));
        LibraryAssert.IsFalse(Staging.Exists(StagingId), 'Same id remains usable.');
        Cleanup(DefCode);
    end;

    local procedure ReleaseStaging(StagingId: Guid)
    var
        Blob: Codeunit "Temp Blob";
    begin
        LibraryAssert.IsTrue(Staging.Take(StagingId, Blob), 'Cleanup consumes only this test-owned row.');
        Commit();
    end;

    local procedure AssertLegacyShape(DataObject: JsonObject)
    begin
        LibraryAssert.IsFalse(DataObject.Contains('stagingId'), 'Legacy response has no stagingId.');
        LibraryAssert.IsFalse(DataObject.Contains('stagingConsumed'), 'Legacy response has no stagingConsumed.');
    end;

    local procedure AssertKept(StagingId: Guid; DefCode: Code[20])
    var
        Entry: Record "Data Exch.";
    begin
        LibraryAssert.IsTrue(Staging.Exists(StagingId), 'Failed import retains staging.');
        Entry.SetRange("Data Exch. Def Code", DefCode);
        LibraryAssert.IsTrue(Entry.IsEmpty(), 'Failed import creates no entry.');
    end;

    local procedure Cleanup(DefCode: Code[20])
    var
        Entry: Record "Data Exch.";
        Field: Record "Data Exch. Field";
        Link: Record "DataExch Entry Link ori";
        Definition: Record "Data Exch. Def";
    begin
        Entry.SetRange("Data Exch. Def Code", DefCode);
        if Entry.FindSet() then
            repeat
                Field.SetRange("Data Exch. No.", Entry."Entry No.");
                Field.DeleteAll(true);
                if Link.Get(Entry."Entry No.") then
                    Link.Delete();
                Entry.Delete(true);
            until Entry.Next() = 0;
        if Definition.Get(DefCode) then
            Definition.Delete(true);
        Commit();
    end;
}
