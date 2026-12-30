namespace Origo.Bifrost.Attachments.Test;

using Microsoft.EServices.EDocument;
using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.IO;
using System.TestLibraries.Utilities;

/// <summary>
/// Phase 1 (#24): generic import. DataExchange.Import.Run and Storage.Upload.CommitToDataExchange
/// create a parsed Data Exch. entry; DataExchange.Entry.Process applies the mappings;
/// DataExchange.Entry.Delete removes an entry unless an incoming document uses it.
/// </summary>
codeunit 96242 "DataExch Import Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        EventListener301: Codeunit "Storage Event Listener301 ori";
        Fixture: Codeunit "DataExch Fixture ori";
        LibraryAssert: Codeunit "Library Assert";
        BankStatementError1033Tok: Label 'Data Exchange definition %1 is a Bank Statement Import definition. Bank statements are imported into a bank account reconciliation, not into a generic entry.', Locked = true;
        BankStatementError1039Tok: Label 'Skilgreining gagnaskipta %1 er skilgreining fyrir innflutning bankayfirlita (Bank Statement Import). Bankayfirlit eru flutt inn í afstemmingu bankareiknings, ekki í almenna færslu.', Locked = true;

    [Test]
    procedure AC01_CommitToDataExchange_ParsesWithoutProcessing()
    var
        Session: Record "Storage Upload Session ori";
        Response: JsonObject;
        DataObject: JsonObject;
        DefCode: Code[20];
        UploadId: Text;
        UploadGuid: Guid;
        EntryNo: Integer;
    begin
        // [SCENARIO] AC01: a chunked upload commits into a parsed entry; nothing is processed.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(0);
        UploadId := BeginAndAppend('ac01.csv', Fixture.TwoLineCsv(false));

        Response := CommitToDataExchange(UploadId, DefCode, false, false);

        LibraryAssert.AreEqual('Success', Fixture.ReadText(Response, 'status'), 'AC01 status. ' + Fixture.ReadText(Response, 'error'));
        DataObject := Fixture.Data(Response);
        EntryNo := Fixture.ReadInt(DataObject, 'entryNo');
        LibraryAssert.AreNotEqual(0, EntryNo, 'AC01 returns the entry.');
        LibraryAssert.AreEqual(DefCode, Fixture.ReadText(DataObject, 'dataExchDefCode'), 'AC01 definition.');
        LibraryAssert.AreEqual(2, Fixture.ReadInt(DataObject, 'lineCount'), 'AC01 two lines.');
        LibraryAssert.AreEqual(6, Fixture.ReadInt(DataObject, 'fieldCount'), 'AC01 fieldCount = rows x columns.');
        LibraryAssert.IsFalse(Fixture.ReadBool(DataObject, 'processed'), 'AC01 processed is false.');
        LibraryAssert.AreEqual(0, Fixture.TargetCount(EntryNo), 'AC01 writes no target rows.');
        Evaluate(UploadGuid, UploadId);
        Session.Get(UploadGuid);
        LibraryAssert.AreEqual(Session.Status::Committed, Session.Status, 'AC01 commits the session.');
        AssertEntryFields(EntryNo, 6);
    end;

    [Test]
    procedure AC01_CommitToDataExchange_KeepFileWritesSessionPath()
    var
        MockState: Codeunit "Storage Mock State";
        Response: JsonObject;
        DataObject: JsonObject;
        DefCode: Code[20];
        UploadId: Text;
    begin
        EventListener301.Reset();
        BindSubscription(EventListener301);
        // [SCENARIO] AC01 / A2: keepFileInStorage also writes the assembled file to the session path.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(0);
        UploadId := BeginAndAppend('keep.csv', Fixture.TwoLineCsv(false));

        Response := CommitToDataExchange(UploadId, DefCode, false, true);

        LibraryAssert.AreEqual('Success', Fixture.ReadText(Response, 'status'), 'Keep status. ' + Fixture.ReadText(Response, 'error'));
        DataObject := Fixture.Data(Response);
        LibraryAssert.AreEqual('bifrost-uploads/keep.csv', Fixture.ReadText(DataObject, 'path'), 'Keep returns the session path.');
        LibraryAssert.IsTrue(MockState.HasFile('bifrost-uploads/keep.csv'), 'Keep writes the file.');
        LibraryAssert.AreEqual(Fixture.TwoLineCsv(false), Fixture.Decode(MockState.GetFileContent('bifrost-uploads/keep.csv')), 'Keep writes the exact bytes.');
        EventListener301.AssertFileCount(1);
        UnbindSubscription(EventListener301);
    end;

    [Test]
    procedure AC02_ImportRun_ProcessTrue_InsertsTargets()
    var
        Target: Record "DataExch Test Target ori";
        Response: JsonObject;
        ProcessResult: JsonObject;
        Targets: JsonArray;
        TargetToken: JsonToken;
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        // [SCENARIO] AC02: process true applies the mappings and lists the written records.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(1);

        Response := ImportInline(DefCode, Fixture.TwoLineCsv(true), true);

        LibraryAssert.AreEqual('Success', Fixture.ReadText(Response, 'status'), 'AC02 status. ' + Fixture.ReadText(Response, 'error'));
        EntryNo := Fixture.ReadInt(Fixture.Data(Response), 'entryNo');
        LibraryAssert.AreEqual(6, Fixture.ReadInt(Fixture.Data(Response), 'fieldCount'), 'AC02 header line is skipped.');
        LibraryAssert.IsTrue(Fixture.ReadBool(Fixture.Data(Response), 'processed'), 'AC02 processed. ' + Format(Fixture.ReadObject(Fixture.Data(Response), 'processResult')));
        ProcessResult := Fixture.ReadObject(Fixture.Data(Response), 'processResult');
        Targets := Fixture.ReadArray(ProcessResult, 'targets');
        LibraryAssert.AreEqual(1, Targets.Count(), 'AC02 one target table.');
        Targets.Get(0, TargetToken);
        LibraryAssert.AreEqual(Database::"DataExch Test Target ori", Fixture.ReadInt(TargetToken.AsObject(), 'tableId'), 'AC02 target table.');
        LibraryAssert.AreEqual(2, Fixture.ReadInt(TargetToken.AsObject(), 'recordsInserted'), 'AC02 two records inserted.');
        LibraryAssert.AreEqual(2, Fixture.ReadArray(TargetToken.AsObject(), 'recordIds').Count(), 'AC02 two record ids.');
        Target.SetRange("Data Exch. No.", EntryNo);
        LibraryAssert.AreEqual(2, Target.Count(), 'AC02 rows exist.');
        Target.SetRange(Code, 'A1');
        Target.FindFirst();
        LibraryAssert.AreEqual('Alpha', Target.Name, 'AC02 name mapped.');
        LibraryAssert.AreEqual(10.5, Target.Amount, 'AC02 amount mapped.');
    end;

    [Test]
    procedure AC03_ImportRunFromStorage_LeavesFileUntouched()
    var
        MockState: Codeunit "Storage Mock State";
        Response: JsonObject;
        Request: JsonObject;
        DefCode: Code[20];
        Content: Text;
    begin
        // [SCENARIO] AC03: Import.Run reads a stored file; the file stays unchanged.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(0);
        Content := Fixture.Encode(Fixture.TwoLineCsv(false));
        MockState.PutFile('in/ac03.csv', Content);
        Request.Add('dataExchDefCode', DefCode);
        Request.Add('storageCode', Fixture.StorageCode());
        Request.Add('path', 'in/ac03.csv');

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Import.Run", Request);

        LibraryAssert.AreEqual('Success', Fixture.ReadText(Response, 'status'), 'AC03 status. ' + Fixture.ReadText(Response, 'error'));
        LibraryAssert.AreEqual(6, Fixture.ReadInt(Fixture.Data(Response), 'fieldCount'), 'AC03 fieldCount.');
        LibraryAssert.AreEqual('ac03.csv', Fixture.ReadText(Fixture.Data(Response), 'fileName'), 'AC03 file name from the path.');
        LibraryAssert.AreEqual('in/ac03.csv', Fixture.ReadText(Fixture.Data(Response), 'path'), 'AC03 echoes the path.');
        LibraryAssert.IsFalse(Fixture.ReadBool(Fixture.Data(Response), 'processed'), 'AC03 not processed.');
        LibraryAssert.AreEqual(Content, MockState.GetFileContent('in/ac03.csv'), 'AC03 file untouched.');
        AssertEntryFields(Fixture.ReadInt(Fixture.Data(Response), 'entryNo'), 6);
    end;

    [Test]
    procedure AC03_ImportRunMissingStoredFile_AnswersError()
    var
        Response: JsonObject;
        Request: JsonObject;
        DefCode: Code[20];
        BeforeCount: Integer;
    begin
        // [SCENARIO] AC03 edge: a path that does not exist answers an error and writes nothing.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(0);
        BeforeCount := EntryCount(DefCode);
        Request.Add('dataExchDefCode', DefCode);
        Request.Add('storageCode', Fixture.StorageCode());
        Request.Add('path', 'in/missing.csv');

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Import.Run", Request);

        LibraryAssert.AreEqual('Error', Fixture.ReadText(Response, 'status'), 'Missing file status.');
        LibraryAssert.AreEqual(BeforeCount, EntryCount(DefCode), 'Missing file writes no entry.');
    end;

    [Test]
    procedure Scenario_AC01_ImportRun_BankStatement_NextStep_1033()
    begin
        // [SCENARIO] #338 AC01: the next step names the Web Client reconciliation and a bank connection (1033).
        Fixture.InitializeStorage();
        AssertBankStatementNextStep(ImportBankStatement(Fixture.CreateBareDefinition("Data Exchange Definition Type"::"Bank Statement Import"), 1033), 'dataExchDefCode', 1033);
    end;

    [Test]
    procedure Scenario_AC02_ImportRun_BankStatement_NextStep_1039()
    begin
        // [SCENARIO] #338 AC02: the same next step in Icelandic (1039).
        Fixture.InitializeStorage();
        AssertBankStatementNextStep(ImportBankStatement(Fixture.CreateBareDefinition("Data Exchange Definition Type"::"Bank Statement Import"), 1039), 'dataExchDefCode', 1039);
    end;

    [Test]
    procedure Scenario_AC03_ImportRun_BankStatement_RefusalUnchanged()
    var
        Response: JsonObject;
        DefCode: Code[20];
        LanguageId: Integer;
    begin
        // [SCENARIO] #338 AC03: code, parameter, error, received and expected are unchanged in 1033 and 1039.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateBareDefinition("Data Exchange Definition Type"::"Bank Statement Import");
        foreach LanguageId in BankStatementLanguages() do begin
            Response := ImportBankStatement(DefCode, LanguageId);

            Fixture.AssertRefusal(Response, 'InvalidParameter', 'dataExchDefCode');
            LibraryAssert.AreEqual(DefCode, Fixture.ReadText(Response, 'received'), 'AC03 received.');
            if LanguageId = 1039 then begin
                LibraryAssert.AreEqual(StrSubstNo(BankStatementError1039Tok, DefCode), Fixture.ReadText(Response, 'error'), 'AC03 error 1039.');
                LibraryAssert.AreEqual('fyrirliggjandi skilgreining fyrir almennan innflutning (Generic Import) eða launainnflutning (Payroll Import)', Fixture.ReadText(Response, 'expected'), 'AC03 expected 1039.');
            end else begin
                LibraryAssert.AreEqual(StrSubstNo(BankStatementError1033Tok, DefCode), Fixture.ReadText(Response, 'error'), 'AC03 error 1033.');
                LibraryAssert.AreEqual('an existing Generic Import or Payroll Import definition', Fixture.ReadText(Response, 'expected'), 'AC03 expected 1033.');
            end;
        end;
    end;

    [Test]
    procedure Scenario_AC04_ImportRun_BankStatement_WritesNothing()
    var
        DefCode: Code[20];
    begin
        // [SCENARIO] #338 AC04: the refused request creates no Data Exch. entry.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateBareDefinition("Data Exchange Definition Type"::"Bank Statement Import");

        Fixture.AssertRefusal(ImportBankStatement(DefCode, 1033), 'InvalidParameter', 'dataExchDefCode');

        LibraryAssert.AreEqual(0, EntryCount(DefCode), 'AC04 writes nothing.');
    end;

    [Test]
    procedure Scenario_AC05_CommitToDataExchange_BankStatement_NextStep()
    var
        Session: Record "Storage Upload Session ori";
        Request: JsonObject;
        DefCode: Code[20];
        UploadId: Text;
        UploadGuid: Guid;
        LanguageId: Integer;
    begin
        // [SCENARIO] #338 AC05: a chunked upload gets the same next step and the session stays open.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateBareDefinition("Data Exchange Definition Type"::"Bank Statement Import");
        UploadId := BeginAndAppend('ac05.csv', Fixture.TwoLineCsv(false));
        Evaluate(UploadGuid, UploadId);
        Request.Add('uploadId', UploadId);
        Request.Add('dataExchDefCode', DefCode);
        foreach LanguageId in BankStatementLanguages() do begin
            AssertBankStatementNextStep(DispatchLocale("Message Type ori"::"Storage.Upload.CommitToDataExchange", Request, LanguageId), 'dataExchDefCode', LanguageId);
            Session.Get(UploadGuid);
            LibraryAssert.AreEqual(Session.Status::Open, Session.Status, 'AC05 session stays open.');
        end;
    end;

    [Test]
    procedure Scenario_AC06_EntryProcess_BankStatement_NextStep()
    var
        DataExchDef: Record "Data Exch. Def";
        Request: JsonObject;
        DefCode: Code[20];
        EntryNo: Integer;
        LanguageId: Integer;
    begin
        // [SCENARIO] #338 AC06: an entry whose definition became Bank Statement Import gets the same next step.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(0);
        EntryNo := Fixture.ReadInt(Fixture.Data(ImportInline(DefCode, Fixture.TwoLineCsv(false), false)), 'entryNo');
        DataExchDef.Get(DefCode);
        DataExchDef.Type := DataExchDef.Type::"Bank Statement Import";
        DataExchDef.Modify();
        Request.Add('entryNo', EntryNo);
        foreach LanguageId in BankStatementLanguages() do
            AssertBankStatementNextStep(DispatchLocale("Message Type ori"::"DataExchange.Entry.Process", Request, LanguageId), 'entryNo', LanguageId);
    end;

    [Test]
    procedure AC04_ExportDefinition_IsRefusedForImport()
    var
        Response: JsonObject;
        DefCode: Code[20];
    begin
        // [SCENARIO] AC04: an export definition cannot import a file.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateExportDefinition();

        Response := ImportInline(DefCode, Fixture.TwoLineCsv(false), false);

        Fixture.AssertRefusal(Response, 'InvalidParameter', 'dataExchDefCode');
        LibraryAssert.AreEqual(0, EntryCount(DefCode), 'Export definition writes nothing.');
    end;

    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC05_MalformedFile_LeavesNoHalfParsedEntry()
    var
        DataExchField: Record "Data Exch. Field";
        DefCode: Code[20];
        FieldsBefore: Integer;
    begin
        // [SCENARIO] AC05: a file the reader refuses (only a header line) rolls back the entry and every parsed field.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(1);
        FieldsBefore := DataExchField.Count();
        // asserterror rolls back the open transaction; commit the fixture so only the import is undone.
        Commit();

        asserterror ImportInline(DefCode, 'code,name,amount', false);

        LibraryAssert.AreEqual(0, EntryCount(DefCode), 'AC05 leaves no entry.');
        LibraryAssert.AreEqual(FieldsBefore, DataExchField.Count(), 'AC05 leaves no parsed field.');
    end;

    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC05_MalformedUpload_KeepsSessionOpen()
    var
        Session: Record "Storage Upload Session ori";
        DefCode: Code[20];
        UploadId: Text;
        UploadGuid: Guid;
    begin
        // [SCENARIO] AC05: an unreadable upload refuses before writes and retains chunks for retry.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(1);
        UploadId := BeginAndAppend('bad.csv', 'code,name,amount');
        // asserterror rolls back the open transaction; commit the session so only the commit attempt is undone.
        Commit();

        Fixture.AssertRefusal(CommitToDataExchange(UploadId, DefCode, false, false), 'InvalidParameterFormat', 'uploadId');

        LibraryAssert.AreEqual(0, EntryCount(DefCode), 'AC05 upload leaves no entry.');
        Evaluate(UploadGuid, UploadId);
        Session.Get(UploadGuid);
        LibraryAssert.AreEqual(Session.Status::Open, Session.Status, 'AC05 session stays open.');
        LibraryAssert.AreEqual(1, Session."Chunk Count", 'AC05 chunks stay.');
    end;

    [Test]
    procedure AC06_EntryDelete_RefusedForIncomingDocument()
    var
        DataExch: Record "Data Exch.";
        IncomingDocument: Record "Incoming Document";
        Request: JsonObject;
        Response: JsonObject;
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        // [SCENARIO] AC06: an entry that an incoming document uses cannot be deleted.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(0);
        EntryNo := Fixture.ReadInt(Fixture.Data(ImportInline(DefCode, Fixture.TwoLineCsv(false), false)), 'entryNo');
        DataExch.Get(EntryNo);
        DataExch."Incoming Entry No." := IncomingDocument.CreateIncomingDocument('DXI AC06', '');
        DataExch.Modify();
        Request.Add('entryNo', EntryNo);

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Entry.Delete", Request);

        Fixture.AssertRefusal(Response, 'PreconditionFailed', 'entryNo');
        LibraryAssert.IsTrue(DataExch.Get(EntryNo), 'AC06 entry stays.');
        AssertEntryFields(EntryNo, 6);
    end;

    [Test]
    procedure EntryDelete_RemovesEntryFieldsAndMarker()
    var
        DataExch: Record "Data Exch.";
        EntryLink: Record "DataExch Entry Link ori";
        Request: JsonObject;
        Response: JsonObject;
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        // [SCENARIO] Entry.Delete removes the entry, its parsed fields and the Bifröst marker.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(0);
        EntryNo := Fixture.ReadInt(Fixture.Data(ImportInline(DefCode, Fixture.TwoLineCsv(false), false)), 'entryNo');
        LibraryAssert.IsTrue(EntryLink.Get(EntryNo), 'The import marks the entry as created by Bifröst.');
        Request.Add('entryNo', EntryNo);

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Entry.Delete", Request);

        LibraryAssert.AreEqual('Success', Fixture.ReadText(Response, 'status'), 'Delete status. ' + Fixture.ReadText(Response, 'error'));
        LibraryAssert.AreEqual(6, Fixture.ReadInt(Fixture.Data(Response), 'deletedFieldCount'), 'Delete reports the fields.');
        LibraryAssert.IsFalse(DataExch.Get(EntryNo), 'Entry deleted.');
        LibraryAssert.IsFalse(EntryLink.Get(EntryNo), 'Marker deleted.');
        AssertEntryFields(EntryNo, 0);
    end;

    [Test]
    procedure EntryDelete_UnknownEntry_RecordNotFound()
    var
        Request: JsonObject;
    begin
        // [SCENARIO] Entry.Delete refuses an entry number that does not exist.
        Request.Add('entryNo', 2147483000);
        Fixture.AssertRefusal(Fixture.Dispatch("Message Type ori"::"DataExchange.Entry.Delete", Request), 'RecordNotFound', 'entryNo');
    end;

    [Test]
    procedure EntryProcess_WritesTargets_ThenRefusesSecondRun()
    var
        Request: JsonObject;
        Response: JsonObject;
        DataObject: JsonObject;
        TargetToken: JsonToken;
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        // [SCENARIO] Entry.Process applies the mappings once; a second run is refused so nothing is written twice.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(0);
        EntryNo := Fixture.ReadInt(Fixture.Data(ImportInline(DefCode, Fixture.TwoLineCsv(false), false)), 'entryNo');
        Request.Add('entryNo', EntryNo);

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Entry.Process", Request);

        LibraryAssert.AreEqual('Success', Fixture.ReadText(Response, 'status'), 'Process status. ' + Fixture.ReadText(Response, 'error'));
        DataObject := Fixture.Data(Response);
        LibraryAssert.IsTrue(Fixture.ReadBool(DataObject, 'processed'), 'Processed.');
        Fixture.ReadArray(DataObject, 'targets').Get(0, TargetToken);
        LibraryAssert.AreEqual(2, Fixture.ReadInt(TargetToken.AsObject(), 'recordsInserted'), 'Two records inserted.');
        LibraryAssert.AreEqual(2, Fixture.TargetCount(EntryNo), 'Rows exist.');

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Entry.Process", Request);
        Fixture.AssertRefusal(Response, 'PreconditionFailed', 'entryNo');
        LibraryAssert.AreEqual(2, Fixture.TargetCount(EntryNo), 'The second run writes nothing.');
    end;

    [Test]
    procedure EntryProcess_IntermediateMapping_PointsToIncomingDocument()
    var
        Request: JsonObject;
        Response: JsonObject;
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        // [SCENARIO] An intermediate-table mapping is refused and points to the incoming document path.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(0);
        Fixture.UseIntermediateTable(DefCode);
        EntryNo := Fixture.ReadInt(Fixture.Data(ImportInline(DefCode, Fixture.TwoLineCsv(false), false)), 'entryNo');
        Request.Add('entryNo', EntryNo);

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Entry.Process", Request);

        Fixture.AssertRefusal(Response, 'PreconditionFailed', 'entryNo');
        LibraryAssert.IsTrue(Fixture.ReadText(Response, 'nextStep').Contains('Storage.Upload.CommitToRecord'), 'Points to CommitToRecord.');
        LibraryAssert.AreEqual(0, Fixture.TargetCount(EntryNo), 'Nothing is written.');
    end;

    [Test]
    procedure ImportRun_ProcessTrueWithIntermediateMapping_KeepsEntry()
    var
        Response: JsonObject;
        ProcessResult: JsonObject;
        DefCode: Code[20];
    begin
        // [SCENARIO] process true with a blocked mapping keeps the imported entry and reports the error in processResult.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(0);
        Fixture.UseIntermediateTable(DefCode);

        Response := ImportInline(DefCode, Fixture.TwoLineCsv(false), true);

        LibraryAssert.AreEqual('Success', Fixture.ReadText(Response, 'status'), 'The import succeeds.');
        LibraryAssert.IsFalse(Fixture.ReadBool(Fixture.Data(Response), 'processed'), 'Not processed.');
        ProcessResult := Fixture.ReadObject(Fixture.Data(Response), 'processResult');
        LibraryAssert.AreEqual(1, Fixture.ReadArray(ProcessResult, 'errors').Count(), 'One processing error.');
        LibraryAssert.AreEqual(1, EntryCount(DefCode), 'The entry stays.');
    end;

    [Test]
    procedure EntryProcess_InvalidInput_RefusedBeforeWrite()
    var
        Request: JsonObject;
    begin
        // [SCENARIO] Entry.Process refuses a missing, zero and unknown entry number.
        Fixture.AssertRefusal(Fixture.Dispatch("Message Type ori"::"DataExchange.Entry.Process", Request), 'MissingParameter', 'entryNo');
        Request.Add('entryNo', 0);
        Fixture.AssertRefusal(Fixture.Dispatch("Message Type ori"::"DataExchange.Entry.Process", Request), 'InvalidParameter', 'entryNo');
        Clear(Request);
        Request.Add('entryNo', 2147483000);
        Fixture.AssertRefusal(Fixture.Dispatch("Message Type ori"::"DataExchange.Entry.Process", Request), 'RecordNotFound', 'entryNo');
    end;

    [Test]
    procedure ImportRun_InlineOverOneMegabyte_LimitExceeded()
    var
        Request: JsonObject;
        Response: JsonObject;
        DefCode: Code[20];
    begin
        // [SCENARIO] Inline content over 1 MB is refused with a pointer to storage.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(0);
        Request.Add('dataExchDefCode', DefCode);
        Request.Add('contentBase64', Fixture.Encode(PadStr('', 1100000, 'A')));

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Import.Run", Request);

        Fixture.AssertRefusal(Response, 'LimitExceeded', 'contentBase64');
        LibraryAssert.AreEqual(0, EntryCount(DefCode), 'Nothing is written.');
    end;

    [Test]
    procedure ImportRun_TwoSources_Refused()
    var
        Request: JsonObject;
        Response: JsonObject;
        DefCode: Code[20];
    begin
        // [SCENARIO] contentBase64 together with storageCode and path is refused.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(0);
        Request.Add('dataExchDefCode', DefCode);
        Request.Add('contentBase64', Fixture.Encode(Fixture.TwoLineCsv(false)));
        Request.Add('storageCode', Fixture.StorageCode());
        Request.Add('path', 'in/x.csv');

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Import.Run", Request);

        Fixture.AssertRefusal(Response, 'InvalidParameter', 'contentBase64');
        LibraryAssert.AreEqual(0, EntryCount(DefCode), 'Nothing is written.');
    end;

    [Test]
    procedure CommitToDataExchange_UnknownDefinition_SessionStaysOpen()
    var
        Session: Record "Storage Upload Session ori";
        Response: JsonObject;
        UploadId: Text;
        UploadGuid: Guid;
    begin
        // [SCENARIO] An unknown definition is refused before any write; the session stays open.
        Fixture.InitializeStorage();
        UploadId := BeginAndAppend('x.csv', Fixture.TwoLineCsv(false));

        Response := CommitToDataExchange(UploadId, 'DXNOSUCHDEF', false, false);

        Fixture.AssertRefusal(Response, 'RecordNotFound', 'dataExchDefCode');
        Evaluate(UploadGuid, UploadId);
        Session.Get(UploadGuid);
        LibraryAssert.AreEqual(Session.Status::Open, Session.Status, 'Session stays open.');
    end;

    local procedure BankStatementLanguages() Languages: List of [Integer]
    begin
        Languages.Add(1033);
        Languages.Add(1039);
    end;

    local procedure ImportBankStatement(DefCode: Code[20]; LanguageId: Integer): JsonObject
    var
        Request: JsonObject;
    begin
        Request.Add('dataExchDefCode', DefCode);
        Request.Add('contentBase64', Fixture.Encode(Fixture.TwoLineCsv(false)));
        Request.Add('fileName', 'statement.csv');
        exit(DispatchLocale("Message Type ori"::"DataExchange.Import.Run", Request, LanguageId));
    end;

    local procedure DispatchLocale(MessageType: Enum "Message Type ori"; Request: JsonObject; LanguageId: Integer): JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        Confirmation: Codeunit "Storage Test Confirmation ori";
    begin
        exit(Confirmation.Dispatch(Dispatcher, MessageType, Request, LanguageId, false));
    end;

    local procedure AssertBankStatementNextStep(Response: JsonObject; ParameterName: Text; LanguageId: Integer)
    var
        Expected: Text;
    begin
        if LanguageId = 1039 then
            Expected := 'Lestu bankayfirlitsskrána inn í afstemmingu bankareiknings í vefbiðlaranum eða í gegnum bankatengingu.'
        else
            Expected := 'Load the bank statement file on the bank account reconciliation in the Web Client, or through a bank connection.';
        Fixture.AssertRefusal(Response, 'InvalidParameter', ParameterName);
        LibraryAssert.AreEqual(Expected, Fixture.ReadText(Response, 'nextStep'), 'nextStep ' + Format(LanguageId));
    end;

    local procedure ImportInline(DefCode: Code[20]; Content: Text; Process: Boolean): JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        Confirmation: Codeunit "Storage Test Confirmation ori";
        Request: JsonObject;
    begin
        Request.Add('dataExchDefCode', DefCode);
        Request.Add('contentBase64', Fixture.Encode(Content));
        Request.Add('fileName', 'inline.csv');
        if Process then
            Request.Add('process', true);
        // process:true deliberately owns its commit; #282 tests caller-owned refusal separately.
        if Process then
            exit(Confirmation.Dispatch(Dispatcher, "Message Type ori"::"DataExchange.Import.Run", Request, 0, true));
        exit(Fixture.Dispatch("Message Type ori"::"DataExchange.Import.Run", Request));
    end;

    local procedure BeginAndAppend(FileName: Text; Content: Text) UploadId: Text
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        Request.Add('storageCode', Fixture.StorageCode());
        Request.Add('fileName', FileName);
        Response := Fixture.Dispatch("Message Type ori"::"Storage.Upload.Begin", Request);
        LibraryAssert.AreEqual('Success', Fixture.ReadText(Response, 'status'), 'Begin succeeds.');
        UploadId := Fixture.ReadText(Fixture.Data(Response), 'uploadId');
        Clear(Request);
        Request.Add('uploadId', UploadId);
        Request.Add('sequence', 1);
        Request.Add('contentBase64', Fixture.Encode(Content));
        Response := Fixture.Dispatch("Message Type ori"::"Storage.Upload.Append", Request);
        LibraryAssert.AreEqual('Success', Fixture.ReadText(Response, 'status'), 'Append succeeds.');
    end;

    local procedure CommitToDataExchange(UploadId: Text; DefCode: Code[20]; Process: Boolean; KeepFile: Boolean): JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        Confirmation: Codeunit "Storage Test Confirmation ori";
        Request: JsonObject;
    begin
        Request.Add('uploadId', UploadId);
        Request.Add('dataExchDefCode', DefCode);
        Request.Add('process', Process);
        Request.Add('keepFileInStorage', KeepFile);
        if Process then
            exit(Confirmation.Dispatch(Dispatcher, "Message Type ori"::"Storage.Upload.CommitToDataExchange", Request, 0, true));
        exit(Fixture.Dispatch("Message Type ori"::"Storage.Upload.CommitToDataExchange", Request));
    end;

    [Test]
    procedure EntryProcess_DefinitionDeleted_RefusesRecordNotFound()
    var
        DataExch: Record "Data Exch.";
        DataExchDef: Record "Data Exch. Def";
        Request: JsonObject;
        Response: JsonObject;
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        // [SCENARIO] The definition disappears after import; Entry.Process refuses with a structured
        // RecordNotFound for the entry's definition instead of a raw platform error.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(0);
        Response := ImportInline(DefCode, Fixture.TwoLineCsv(false), true);
        LibraryAssert.AreEqual('Success', Fixture.ReadText(Response, 'status'), 'The import succeeds. ' + Fixture.ReadText(Response, 'error'));
        DataExch.SetRange("Data Exch. Def Code", DefCode);
        DataExch.FindFirst();
        EntryNo := DataExch."Entry No.";
        DefCode := DataExch."Data Exch. Def Code";
        DataExchDef.Init();
        DataExchDef.Code := DefCode;
        DataExchDef.Delete();
        Clear(Request);
        Request.Add('entryNo', EntryNo);
        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Entry.Process", Request);

        Fixture.AssertRefusal(Response, 'RecordNotFound', 'entryNo');
        LibraryAssert.AreEqual(1, EntryCount(DefCode), 'The entry stays for inspection.');
    end;

    [Test]
    /// <summary>A named-line success refuses a named retry without duplicating its target.</summary>
    procedure Issue312_NamedThenNamed_IsRefused()
    begin
        AssertRetry312(true, true);
    end;

    [Test]
    /// <summary>A named-line success refuses an unfiltered retry without duplicating its target.</summary>
    procedure Issue312_NamedThenOmitted_IsRefused()
    begin
        AssertRetry312(true, false);
    end;

    [Test]
    /// <summary>An unfiltered success refuses a named retry without duplicating its target.</summary>
    procedure Issue312_OmittedThenNamed_IsRefused()
    begin
        AssertRetry312(false, true);
    end;

    [Test]
    /// <summary>An unfiltered success refuses another unfiltered retry.</summary>
    procedure Issue312_OmittedThenOmitted_IsRefused()
    begin
        AssertRetry312(false, false);
    end;

    [Test]
    /// <summary>Automatic import completion refuses both explicit processing forms.</summary>
    procedure Issue312_AutomaticImport_RefusesBothRetries()
    begin
        AssertAutomaticRetries312(false);
    end;

    [Test]
    /// <summary>Automatic upload completion refuses both explicit processing forms.</summary>
    procedure Issue312_AutomaticUpload_RefusesBothRetries()
    begin
        AssertAutomaticRetries312(true);
    end;

    [Test]
    /// <summary>An unmapped extra line does not prevent entry completion.</summary>
    procedure Issue312_UnmappedExtraLine_MarksProcessed()
    var
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(0);
        EntryNo := ImportOneRow312(DefCode);
        AddSecondLine312(DefCode, EntryNo, false);

        AssertProcessed312(Process312(EntryNo, true), EntryNo);
        AssertRetryRefused312(EntryNo, true);
        AssertRetryRefused312(EntryNo, false);
        Cleanup312(DefCode, EntryNo);
    end;

    [Test]
    /// <summary>Several mappings on one line still complete the entry.</summary>
    procedure Issue312_SeveralMappingsOnOneLine_MarksProcessed()
    var
        Mapping: Record "Data Exch. Mapping";
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(0);
        // A second target on the same line must not be counted as another mapped line.
        Mapping.Init();
        Mapping."Data Exch. Def Code" := DefCode;
        Mapping."Data Exch. Line Def Code" := 'LINES';
        Mapping."Table ID" := Database::"Data Exch. Field";
        Mapping.Insert();
        EntryNo := ImportOneRow312(DefCode);

        AssertProcessed312(Process312(EntryNo, true), EntryNo);
        AssertRetryRefused312(EntryNo, false);
        Cleanup312(DefCode, EntryNo);
    end;

    [Test]
    /// <summary>Different mapped lines remain independently selectable on one entry.</summary>
    procedure Issue312_TwoMappedLines_CanProcessAThenB()
    var
        EntryLink: Record "DataExch Entry Link ori";
        Request: JsonObject;
        Response: JsonObject;
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(0);
        EntryNo := ImportOneRow312(DefCode);
        AddSecondLine312(DefCode, EntryNo, true);

        AssertProcessed312(Process312(EntryNo, true), EntryNo);
        EntryLink.Get(EntryNo);
        LibraryAssert.IsFalse(EntryLink.Processed, 'A selected line does not consume another mapped line.');
        Request.Add('entryNo', EntryNo);
        Request.Add('mappingLineDef', 'XOTHER');
        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Entry.Process", Request);
        LibraryAssert.AreEqual('Success', Fixture.ReadText(Response, 'status'), 'B still runs after A.');
        LibraryAssert.AreEqual(2, Fixture.TargetCount(EntryNo), 'A and B each write their own row.');
        EntryLink.Get(EntryNo);
        LibraryAssert.IsTrue(EntryLink.Processed, 'The entry is processed when its last mapped line completes (#320).');
        Cleanup312(DefCode, EntryNo);
    end;

    [Test]
    /// <summary>A mapping failure rolls back writes and completion before a corrected retry.</summary>
    procedure Issue312_MappingFailure_RollsBackAndCanRetry()
    var
        DataExch: Record "Data Exch.";
        EntryLink: Record "DataExch Entry Link ori";
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(0);
        EntryNo := ImportOneRow312(DefCode);
        DataExch.Get(EntryNo);
        // The test mapper raises after writing for this explicitly selected failure fixture.
        DataExch."File Name" := 'X312-fail.csv';
        DataExch.Modify();
        Commit();

        asserterror Process312(EntryNo, true);
        LibraryAssert.IsTrue(GetLastErrorText() <> '', 'The post-mapping failed.');
        LibraryAssert.AreEqual(0, Fixture.TargetCount(EntryNo), 'Every mapping write is rolled back.');
        EntryLink.Get(EntryNo);
        LibraryAssert.IsFalse(EntryLink.Processed, 'Failure does not mark the entry.');
        AssertEntryFields(EntryNo, 3);
        DataExch.Get(EntryNo);
        DataExch."File Name" := 'X312.csv';
        DataExch.Modify();

        AssertProcessed312(Process312(EntryNo, true), EntryNo);
        AssertRetryRefused312(EntryNo, true);
        Cleanup312(DefCode, EntryNo);
    end;

    local procedure AssertRetry312(FirstNamed: Boolean; RetryNamed: Boolean)
    var
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(0);
        EntryNo := ImportOneRow312(DefCode);
        AssertProcessed312(Process312(EntryNo, FirstNamed), EntryNo);
        AssertRetryRefused312(EntryNo, RetryNamed);
        Cleanup312(DefCode, EntryNo);
    end;

    local procedure AssertAutomaticRetries312(Upload: Boolean)
    var
        Response: JsonObject;
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(0);
        if Upload then
            Response := CommitToDataExchange(BeginAndAppend('X312.csv', 'X1,Example,10.5'), DefCode, true, false)
        else
            Response := ImportInline(DefCode, 'X1,Example,10.5', true);
        EntryNo := Fixture.ReadInt(Fixture.Data(Response), 'entryNo');
        LibraryAssert.IsTrue(Fixture.ReadBool(Fixture.Data(Response), 'processed'), 'Automatic processing succeeds.');
        LibraryAssert.AreEqual(1, Fixture.TargetCount(EntryNo), 'Automatic processing inserts one row.');
        AssertRetryRefused312(EntryNo, true);
        AssertRetryRefused312(EntryNo, false);
        Cleanup312(DefCode, EntryNo);
    end;

    local procedure ImportOneRow312(DefCode: Code[20]): Integer
    begin
        exit(Fixture.ReadInt(Fixture.Data(ImportInline(DefCode, 'X1,Example,10.5', false)), 'entryNo'));
    end;

    local procedure Process312(EntryNo: Integer; Named: Boolean): JsonObject
    var
        Request: JsonObject;
    begin
        Request.Add('entryNo', EntryNo);
        if Named then
            Request.Add('mappingLineDef', 'LINES');
        exit(Fixture.Dispatch("Message Type ori"::"DataExchange.Entry.Process", Request));
    end;

    local procedure AssertProcessed312(Response: JsonObject; EntryNo: Integer)
    var
        Target: JsonToken;
        FoundTarget: Boolean;
    begin
        LibraryAssert.IsTrue(Fixture.ReadBool(Fixture.Data(Response), 'processed'), 'The response reports a successful run.');
        foreach Target in Fixture.ReadArray(Fixture.Data(Response), 'targets') do
            if Fixture.ReadInt(Target.AsObject(), 'tableId') = Database::"DataExch Test Target ori" then begin
                LibraryAssert.AreEqual(1, Fixture.ReadInt(Target.AsObject(), 'recordsInserted'), 'One data row inserts one target.');
                FoundTarget := true;
            end;
        LibraryAssert.IsTrue(FoundTarget, 'The response includes the mapped target.');
        LibraryAssert.AreEqual(1, Fixture.TargetCount(EntryNo), 'Exactly one target row exists for this entry.');
    end;

    local procedure AssertRetryRefused312(EntryNo: Integer; Named: Boolean)
    begin
        Fixture.AssertRefusal(Process312(EntryNo, Named), 'PreconditionFailed', 'entryNo');
        LibraryAssert.AreEqual(1, Fixture.TargetCount(EntryNo), 'Every refusal leaves exactly one target row.');
        AssertEntryFields(EntryNo, 3);
    end;

    local procedure AddSecondLine312(DefCode: Code[20]; EntryNo: Integer; WithMapping: Boolean)
    var
        LineDef: Record "Data Exch. Line Def";
        ColumnDef: Record "Data Exch. Column Def";
        ColumnDefCopy: Record "Data Exch. Column Def";
        Mapping: Record "Data Exch. Mapping";
        FieldMapping: Record "Data Exch. Field Mapping";
        FieldMappingCopy: Record "Data Exch. Field Mapping";
        ExchField: Record "Data Exch. Field";
        ExchFieldCopy: Record "Data Exch. Field";
    begin
        LineDef.Get(DefCode, 'LINES');
        LineDef.Code := 'XOTHER';
        LineDef.Insert();
        if not WithMapping then
            exit;
        ColumnDef.SetRange("Data Exch. Def Code", DefCode);
        ColumnDef.SetRange("Data Exch. Line Def Code", 'LINES');
        if ColumnDef.FindSet() then
            repeat
                ColumnDefCopy := ColumnDef;
                ColumnDefCopy."Data Exch. Line Def Code" := 'XOTHER';
                ColumnDefCopy.Insert();
            until ColumnDef.Next() = 0;
        Mapping.Get(DefCode, 'LINES', Database::"DataExch Test Target ori");
        Mapping."Data Exch. Line Def Code" := 'XOTHER';
        Mapping.Insert();
        FieldMapping.SetRange("Data Exch. Def Code", DefCode);
        FieldMapping.SetRange("Data Exch. Line Def Code", 'LINES');
        if FieldMapping.FindSet() then
            repeat
                FieldMappingCopy := FieldMapping;
                FieldMappingCopy."Data Exch. Line Def Code" := 'XOTHER';
                FieldMappingCopy.Insert();
            until FieldMapping.Next() = 0;
        ExchField.SetRange("Data Exch. No.", EntryNo);
        ExchField.SetRange("Data Exch. Line Def Code", 'LINES');
        if ExchField.FindSet() then
            repeat
                ExchFieldCopy := ExchField;
                ExchFieldCopy."Data Exch. Line Def Code" := 'XOTHER';
                ExchFieldCopy."Line No." := 2;
                ExchFieldCopy.Insert();
            until ExchField.Next() = 0;
    end;

    local procedure Cleanup312(DefCode: Code[20]; EntryNo: Integer)
    var
        Definition: Record "Data Exch. Def";
        Target: Record "DataExch Test Target ori";
        Request: JsonObject;
        Response: JsonObject;
    begin
        Target.SetRange("Data Exch. No.", EntryNo);
        Target.DeleteAll();
        Request.Add('entryNo', EntryNo);
        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Entry.Delete", Request);
        LibraryAssert.AreEqual('Success', Fixture.ReadText(Response, 'status'), 'Clean up the caller-owned entry.');
        Definition.Get(DefCode);
        Definition.Delete(true);
    end;

    [Test]
    /// <summary>Removes only the reserved caller-owned MCP fixtures for issue 312.</summary>
    procedure Issue312_CleanupMcpFixtures()
    var
        Definition: Record "Data Exch. Def";
        DataExch: Record "Data Exch.";
        Target: Record "DataExch Test Target ori";
    begin
        // The MCP runner uses this reserved prefix; delete only this caller's synthetic entries.
        Definition.SetFilter(Code, 'X312MCP*');
        while Definition.FindFirst() do begin
            DataExch.SetRange("Data Exch. Def Code", Definition.Code);
            DataExch.SetRange(SystemCreatedBy, UserSecurityId());
            while DataExch.FindFirst() do begin
                Target.SetRange("Data Exch. No.", DataExch."Entry No.");
                Target.DeleteAll();
                DataExch.Delete(true);
            end;
            LibraryAssert.IsTrue(DataExch.IsEmpty(), 'Every caller-owned MCP entry was removed.');
            Definition.Delete(true);
        end;
    end;

    [Test]
    /// <summary>A completed line is refused on mappingLineDef.</summary>
    procedure Scenario_AC01_RepeatLine_IsRefused()
    var
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        EntryNo := TwoLines320(DefCode);
        AssertSuccess320(Run320(EntryNo, 'LINES'));
        Fixture.AssertRefusal(Run320(EntryNo, 'LINES'), 'PreconditionFailed', 'mappingLineDef');
        Cleanup312(DefCode, EntryNo);
    end;

    [Test]
    /// <summary>The refused repeat writes no target row.</summary>
    procedure Scenario_AC02_RepeatLine_WritesNothing()
    var
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        EntryNo := TwoLines320(DefCode);
        AssertSuccess320(Run320(EntryNo, 'LINES'));
        Run320(EntryNo, 'LINES');
        LibraryAssert.AreEqual(1, Fixture.TargetCount(EntryNo), 'Only the first run of A wrote a row.');
        Cleanup312(DefCode, EntryNo);
    end;

    [Test]
    /// <summary>B runs after A and writes its own row.</summary>
    procedure Scenario_AC03_OtherLine_Runs()
    var
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        EntryNo := TwoLines320(DefCode);
        AssertSuccess320(Run320(EntryNo, 'LINES'));
        AssertSuccess320(Run320(EntryNo, 'XOTHER'));
        LibraryAssert.AreEqual(2, Fixture.TargetCount(EntryNo), 'A and B each write their own row.');
        Cleanup312(DefCode, EntryNo);
    end;

    [Test]
    /// <summary>The entry is processed after the last mapped line.</summary>
    procedure Scenario_AC04_AllLines_MarkEntry()
    var
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        EntryNo := TwoLines320(DefCode);
        AssertSuccess320(Run320(EntryNo, 'LINES'));
        LibraryAssert.IsFalse(Processed320(EntryNo), 'One line remains after A.');
        AssertSuccess320(Run320(EntryNo, 'XOTHER'));
        LibraryAssert.IsTrue(Processed320(EntryNo), 'Every mapped line is completed.');
        Fixture.AssertRefusal(Run320(EntryNo, 'LINES'), 'PreconditionFailed', 'entryNo');
        Fixture.AssertRefusal(Run320(EntryNo, ''), 'PreconditionFailed', 'entryNo');
        Cleanup312(DefCode, EntryNo);
    end;

    [Test]
    /// <summary>A call without mappingLineDef is refused after a partial run.</summary>
    procedure Scenario_AC05_OmittedAfterLine_IsRefused()
    var
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        EntryNo := TwoLines320(DefCode);
        AssertSuccess320(Run320(EntryNo, 'LINES'));
        Fixture.AssertRefusal(Run320(EntryNo, ''), 'PreconditionFailed', 'mappingLineDef');
        Fixture.AssertRefusal(Run320(EntryNo, ' '), 'PreconditionFailed', 'mappingLineDef');
        Cleanup312(DefCode, EntryNo);
    end;

    [Test]
    /// <summary>The refusal names the remaining line.</summary>
    procedure Scenario_AC06_OmittedAfterLine_NamesRemaining()
    var
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        EntryNo := TwoLines320(DefCode);
        AssertSuccess320(Run320(EntryNo, 'LINES'));
        AssertNextStepNames320(Run320(EntryNo, ''), 'XOTHER', 'LINES');
        Cleanup312(DefCode, EntryNo);
    end;

    [Test]
    /// <summary>The refused omitted call writes no target row.</summary>
    procedure Scenario_AC07_OmittedAfterLine_WritesNothing()
    var
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        EntryNo := TwoLines320(DefCode);
        AssertSuccess320(Run320(EntryNo, 'LINES'));
        Run320(EntryNo, '');
        LibraryAssert.AreEqual(1, Fixture.TargetCount(EntryNo), 'Only A wrote a row.');
        Cleanup312(DefCode, EntryNo);
    end;

    [Test]
    /// <summary>A failed mapping records nothing and can be retried.</summary>
    procedure Scenario_AC08_FailedLine_IsNotRecorded()
    var
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        EntryNo := TwoLines320(DefCode);
        SetFileName320(EntryNo, 'X312-fail.csv');

        asserterror Run320(EntryNo, 'LINES');
        LibraryAssert.IsTrue(GetLastErrorText() <> '', 'The post-mapping failed.');
        LibraryAssert.AreEqual(0, LineRows320(EntryNo), 'A failed line is not recorded.');
        LibraryAssert.AreEqual(0, Fixture.TargetCount(EntryNo), 'The writes of A are rolled back.');
        SetFileName320(EntryNo, 'X312.csv');
        AssertSuccess320(Run320(EntryNo, 'LINES'));
        LibraryAssert.AreEqual(1, Fixture.TargetCount(EntryNo), 'The retry of A writes its row.');
        Cleanup312(DefCode, EntryNo);
    end;

    [Test]
    /// <summary>A failure of B keeps the committed completion of A.</summary>
    procedure Scenario_AC09_LaterFailure_KeepsFirstLine()
    var
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        EntryNo := TwoLines320(DefCode);
        AssertSuccess320(Run320(EntryNo, 'LINES'));
        SetFileName320(EntryNo, 'X312-fail.csv');

        asserterror Run320(EntryNo, 'XOTHER');
        LibraryAssert.IsTrue(GetLastErrorText() <> '', 'The post-mapping failed.');
        LibraryAssert.AreEqual(1, LineRows320(EntryNo), 'Only A stays recorded.');
        LibraryAssert.AreEqual(1, Fixture.TargetCount(EntryNo), 'The row of A stays and B leaves none.');
        Fixture.AssertRefusal(Run320(EntryNo, 'LINES'), 'PreconditionFailed', 'mappingLineDef');
        SetFileName320(EntryNo, 'X312.csv');
        AssertSuccess320(Run320(EntryNo, 'XOTHER'));
        LibraryAssert.AreEqual(2, Fixture.TargetCount(EntryNo), 'B can be retried.');
        Cleanup312(DefCode, EntryNo);
    end;

    [Test]
    /// <summary>Omitting mappingLineDef on a fresh entry runs both lines.</summary>
    procedure Scenario_AC10_OmittedFresh_RunsAll()
    var
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        EntryNo := TwoLines320(DefCode);
        AssertSuccess320(Run320(EntryNo, ''));
        LibraryAssert.AreEqual(2, Fixture.TargetCount(EntryNo), 'Both lines ran.');
        LibraryAssert.IsTrue(Processed320(EntryNo), 'The entry is processed.');
        Cleanup312(DefCode, EntryNo);
    end;

    [Test]
    /// <summary>A blank mappingLineDef counts as omitted.</summary>
    procedure Scenario_AC11_BlankLine_IsOmitted()
    var
        Response: JsonObject;
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        EntryNo := TwoLines320(DefCode);
        Response := Run320(EntryNo, ' ');
        AssertSuccess320(Response);
        LibraryAssert.IsFalse(Fixture.Data(Response).Contains('mappingLineDef'), 'Blank text is not echoed.');
        LibraryAssert.AreEqual(2, Fixture.TargetCount(EntryNo), 'Both lines ran.');
        LibraryAssert.IsTrue(Processed320(EntryNo), 'The entry is processed.');
        Cleanup312(DefCode, EntryNo);
    end;

    [Test]
    /// <summary>With no mapped line left the entry counts as processed, without storing it.</summary>
    procedure Scenario_AC12_NoLineRemains_IsProcessed()
    var
        Mapping: Record "Data Exch. Mapping";
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        EntryNo := TwoLines320(DefCode);
        AssertSuccess320(Run320(EntryNo, 'LINES'));
        Mapping.Get(DefCode, 'XOTHER', Database::"DataExch Test Target ori");
        Mapping.Delete();
        Fixture.AssertRefusal(Run320(EntryNo, 'XOTHER'), 'PreconditionFailed', 'entryNo');
        Fixture.AssertRefusal(Run320(EntryNo, ''), 'PreconditionFailed', 'entryNo');
        LibraryAssert.IsFalse(Processed320(EntryNo), 'The refusal writes nothing.');
        Mapping.Insert();
        AssertSuccess320(Run320(EntryNo, 'XOTHER'));
        LibraryAssert.AreEqual(2, Fixture.TargetCount(EntryNo), 'B runs once its mapping is back.');
        Cleanup312(DefCode, EntryNo);
    end;

    [Test]
    /// <summary>A definition without mappings keeps its own refusal.</summary>
    procedure Scenario_AC13_NoMappings_IsRefused()
    var
        Mapping: Record "Data Exch. Mapping";
        DataExch: Record "Data Exch.";
        FieldMapping: Record "Data Exch. Field Mapping";
        ImportMgt: Codeunit "DataExch Import Mgt ori";
        ErrorCode: Enum "Bifrost Error Code ori";
        ErrorText: Text;
        Expected: Text;
        NextStep: Text;
        Response: JsonObject;
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(0);
        EntryNo := ImportOneRow312(DefCode);
        Mapping.SetRange("Data Exch. Def Code", DefCode);
        Mapping.DeleteAll();
        FieldMapping.SetRange("Data Exch. Def Code", DefCode);
        FieldMapping.DeleteAll();
        Response := Run320(EntryNo, '');
        Fixture.AssertRefusal(Response, 'PreconditionFailed', 'entryNo');
        DataExch.Get(EntryNo);
        LibraryAssert.IsTrue(ImportMgt.FindProcessBlocker(DataExch, '', ErrorCode, ErrorText, Expected, NextStep), 'The no-mappings blocker applies.');
        LibraryAssert.AreEqual(ErrorText, Fixture.ReadText(Response, 'error'), 'The refusal is the no-mappings one.');
        Cleanup312(DefCode, EntryNo);
    end;

    [Test]
    /// <summary>Entry.Delete removes the completion rows.</summary>
    procedure Scenario_AC14_EntryDelete_RemovesLines()
    var
        Target: Record "DataExch Test Target ori";
        Request: JsonObject;
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        EntryNo := TwoLines320(DefCode);
        AssertSuccess320(Run320(EntryNo, 'LINES'));
        LibraryAssert.AreEqual(1, LineRows320(EntryNo), 'A is recorded.');
        Target.SetRange("Data Exch. No.", EntryNo);
        Target.DeleteAll();
        Request.Add('entryNo', EntryNo);
        AssertSuccess320(Fixture.Dispatch("Message Type ori"::"DataExchange.Entry.Delete", Request));
        LibraryAssert.AreEqual(0, LineRows320(EntryNo), 'The completion rows are gone.');
        DeleteDefinition320(DefCode);
    end;

    [Test]
    /// <summary>Deleting the marker with its trigger (retention) removes the rows.</summary>
    procedure Scenario_AC15_MarkerDelete_RemovesLines()
    var
        Target: Record "DataExch Test Target ori";
        EntryLink: Record "DataExch Entry Link ori";
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        EntryNo := TwoLines320(DefCode);
        AssertSuccess320(Run320(EntryNo, 'LINES'));
        LibraryAssert.AreEqual(1, LineRows320(EntryNo), 'A is recorded.');
        EntryLink.Get(EntryNo);
        EntryLink.Delete(true);
        LibraryAssert.AreEqual(0, LineRows320(EntryNo), 'The completion rows are gone.');
        Target.SetRange("Data Exch. No.", EntryNo);
        Target.DeleteAll();
        DeleteDefinition320(DefCode);
    end;

    [Test]
    /// <summary>Data.Records.Set cannot write a completion row.</summary>
    procedure Scenario_AC16_GenericWrite_IsRefused()
    var
        PrimaryKey: JsonObject;
        Fields: JsonObject;
        RecordObject: JsonObject;
        Records: JsonArray;
        Request: JsonObject;
        Response: JsonObject;
        ResponseText: Text;
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        EntryNo := TwoLines320(DefCode);
        PrimaryKey.Add('EntryNo', EntryNo);
        PrimaryKey.Add('LineDefCode', 'LINES');
        RecordObject.Add('primaryKey', PrimaryKey);
        RecordObject.Add('fields', Fields);
        Records.Add(RecordObject);
        Request.Add('tableName', 'DataExch Entry Line ori');
        Request.Add('data', Records);

        Response := Fixture.Dispatch("Message Type ori"::"Data.Records.Set", Request);

        LibraryAssert.AreEqual('Error', Fixture.ReadText(Response, 'status'), 'The generic write is refused.');
        Response.WriteTo(ResponseText);
        LibraryAssert.IsTrue(ResponseText.Contains('DataExchange.Entry.Delete'), 'The refusal names the dedicated type. ' + ResponseText);
        LibraryAssert.AreEqual(0, LineRows320(EntryNo), 'No row was written.');
        Cleanup312(DefCode, EntryNo);
    end;

    [Test]
    /// <summary>The help notes state the per-line rule.</summary>
    procedure Scenario_AC18_Help_StatesLineRule()
    var
        ProcessImpl: Codeunit "DataExch Entry Proc Impl ori";
        Notes: Text;
    begin
        LibraryAssert.IsTrue(ProcessImpl.GetNotes(Notes), 'Notes are supplied.');
        LibraryAssert.IsTrue(Notes.Contains('Each line definition with mappings is processed once.'), 'Per-line rule.');
        LibraryAssert.IsTrue(Notes.Contains('a call without mappingLineDef is refused'), 'Omitted-call rule.');
        LibraryAssert.IsFalse(Notes.Contains('do not send the same line again'), 'The #312 limitation is gone.');
    end;

    [Test]
    /// <summary>The no-mappings refusal stores nothing.</summary>
    procedure Scenario_AC19_NoMappings_StaysUnprocessed()
    var
        Mapping: Record "Data Exch. Mapping";
        FieldMapping: Record "Data Exch. Field Mapping";
        Response: JsonObject;
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(0);
        EntryNo := ImportOneRow312(DefCode);
        Mapping.SetRange("Data Exch. Def Code", DefCode);
        Mapping.DeleteAll();
        FieldMapping.SetRange("Data Exch. Def Code", DefCode);
        FieldMapping.DeleteAll();
        Response := Run320(EntryNo, '');
        LibraryAssert.IsFalse(Processed320(EntryNo), 'The entry is not marked processed.');
        LibraryAssert.AreEqual(0, LineRows320(EntryNo), 'No line is recorded.');
        LibraryAssert.AreEqual(0, Fixture.TargetCount(EntryNo), 'Nothing was written.');
        Cleanup312(DefCode, EntryNo);
    end;

    [Test]
    /// <summary>The repeat refusal names the remaining line.</summary>
    procedure Scenario_AC20_RepeatLine_NamesRemaining()
    var
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        EntryNo := TwoLines320(DefCode);
        AssertSuccess320(Run320(EntryNo, 'LINES'));
        AssertNextStepNames320(Run320(EntryNo, 'LINES'), 'XOTHER', 'LINES');
        Cleanup312(DefCode, EntryNo);
    end;

    [Test]
    /// <summary>No line runs alone beside a mapped line without a code.</summary>
    procedure Scenario_AC21_BlankMappedLine_IsRefused()
    var
        Mapping: Record "Data Exch. Mapping";
        Response: JsonObject;
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        EntryNo := TwoLines320(DefCode);
        // XOTHER loses its mapping and a mapping without a line code takes its place.
        Mapping.Get(DefCode, 'XOTHER', Database::"DataExch Test Target ori");
        Mapping.Delete();
        AddBlankMapping320(DefCode);
        Response := Run320(EntryNo, 'LINES');
        Fixture.AssertRefusal(Response, 'PreconditionFailed', 'mappingLineDef');
        LibraryAssert.IsTrue(Fixture.ReadText(Response, 'nextStep').Contains('mappingLineDef'), 'Omitting is offered on a fresh entry.');
        LibraryAssert.AreEqual(0, Fixture.TargetCount(EntryNo), 'Nothing was written.');
        LibraryAssert.AreEqual(0, LineRows320(EntryNo), 'No line is recorded.');

        // The blank line is added after A completed: both forms are refused, and omitting is not offered.
        RemoveBlankMapping320(DefCode);
        Mapping.Init();
        Mapping."Data Exch. Def Code" := DefCode;
        Mapping."Data Exch. Line Def Code" := 'XOTHER';
        Mapping."Table ID" := Database::"DataExch Test Target ori";
        Mapping.Insert();
        AssertSuccess320(Run320(EntryNo, 'LINES'));
        AddBlankMapping320(DefCode);
        Response := Run320(EntryNo, 'XOTHER');
        Fixture.AssertRefusal(Response, 'PreconditionFailed', 'mappingLineDef');
        LibraryAssert.IsFalse(Fixture.ReadText(Response, 'nextStep').Contains('mappingLineDef'), 'Only a code is offered.');
        Response := Run320(EntryNo, '');
        Fixture.AssertRefusal(Response, 'PreconditionFailed', 'mappingLineDef');
        LibraryAssert.IsFalse(Fixture.ReadText(Response, 'nextStep').Contains('mappingLineDef'), 'Only a code is offered.');
        LibraryAssert.AreEqual(1, Fixture.TargetCount(EntryNo), 'Only A wrote a row.');
        RemoveBlankMapping320(DefCode);
        Cleanup312(DefCode, EntryNo);
    end;

    local procedure TwoLines320(var DefCode: Code[20]) EntryNo: Integer
    begin
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(0);
        EntryNo := ImportOneRow312(DefCode);
        AddSecondLine312(DefCode, EntryNo, true);
    end;

    local procedure Run320(EntryNo: Integer; LineDef: Text): JsonObject
    var
        Request: JsonObject;
    begin
        Request.Add('entryNo', EntryNo);
        if LineDef <> '' then
            Request.Add('mappingLineDef', LineDef);
        exit(Fixture.Dispatch("Message Type ori"::"DataExchange.Entry.Process", Request));
    end;

    local procedure AssertSuccess320(Response: JsonObject)
    begin
        LibraryAssert.AreEqual('Success', Fixture.ReadText(Response, 'status'), 'The call succeeds. ' + Fixture.ReadText(Response, 'error'));
    end;

    local procedure AssertNextStepNames320(Response: JsonObject; Remaining: Text; Completed: Text)
    var
        NextStep: Text;
    begin
        Fixture.AssertRefusal(Response, 'PreconditionFailed', 'mappingLineDef');
        NextStep := Fixture.ReadText(Response, 'nextStep');
        LibraryAssert.IsTrue(NextStep.Contains(Remaining), 'The remaining line is named. ' + NextStep);
        LibraryAssert.IsFalse(NextStep.Contains(Completed + '.'), 'The completed line is not listed. ' + NextStep);
    end;

    local procedure Processed320(EntryNo: Integer): Boolean
    var
        EntryLink: Record "DataExch Entry Link ori";
    begin
        EntryLink.Get(EntryNo);
        exit(EntryLink.Processed);
    end;

    local procedure LineRows320(EntryNo: Integer): Integer
    var
        EntryLine: Record "DataExch Entry Line ori";
    begin
        EntryLine.SetRange("Entry No.", EntryNo);
        exit(EntryLine.Count());
    end;

    local procedure SetFileName320(EntryNo: Integer; FileName: Text)
    var
        DataExch: Record "Data Exch.";
    begin
        // The test mapper raises after writing for X312-fail.csv. Committed so a rollback keeps the setup.
        DataExch.Get(EntryNo);
        DataExch."File Name" := CopyStr(FileName, 1, MaxStrLen(DataExch."File Name"));
        DataExch.Modify();
        Commit();
    end;

    local procedure AddBlankMapping320(DefCode: Code[20])
    var
        Mapping: Record "Data Exch. Mapping";
    begin
        Mapping.Init();
        Mapping."Data Exch. Def Code" := DefCode;
        Mapping."Data Exch. Line Def Code" := '';
        Mapping."Table ID" := Database::"DataExch Test Target ori";
        Mapping.Insert();
    end;

    local procedure RemoveBlankMapping320(DefCode: Code[20])
    var
        Mapping: Record "Data Exch. Mapping";
    begin
        Mapping.Get(DefCode, '', Database::"DataExch Test Target ori");
        Mapping.Delete();
    end;

    local procedure DeleteDefinition320(DefCode: Code[20])
    var
        Definition: Record "Data Exch. Def";
    begin
        Definition.Get(DefCode);
        Definition.Delete(true);
    end;

    local procedure EntryCount(DefCode: Code[20]): Integer
    var
        DataExch: Record "Data Exch.";
    begin
        DataExch.SetRange("Data Exch. Def Code", DefCode);
        exit(DataExch.Count());
    end;

    local procedure AssertEntryFields(EntryNo: Integer; Expected: Integer)
    var
        DataExchField: Record "Data Exch. Field";
    begin
        DataExchField.SetRange("Data Exch. No.", EntryNo);
        LibraryAssert.AreEqual(Expected, DataExchField.Count(), 'Parsed field count of the entry.');
    end;
}
