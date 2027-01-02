namespace Origo.Bifrost.Attachments.Test;

using Microsoft.Finance.Currency;
using Microsoft.Finance.GeneralLedger.Journal;
using Microsoft.Sales.Customer;
using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.IO;
using System.TestLibraries.Utilities;

/// <summary>
/// Phase 3 (#25): DataExchange.Export.Run runs a Generic Export definition over a table view or
/// record SystemIds and delivers the file to storage or inline; DataExchange.PaymentExport.Run
/// (3b) refuses batches it cannot export before anything is written.
/// </summary>
codeunit 96243 "DataExch Export Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        EventListener301: Codeunit "Storage Event Listener301 ori";
        Fixture: Codeunit "DataExch Fixture ori";
        LibraryAssert: Codeunit "Library Assert";
        OneCustomerViewTok: Label 'WHERE(No.=FILTER(%1))', Locked = true;
        ThreeCustomersViewTok: Label 'WHERE(No.=FILTER(%1|%2|%3))', Locked = true;

    [Test]
    procedure AC01_ExportThreeCustomers_ToStorage()
    var
        Customer: Record Customer;
        MockState: Codeunit "Storage Mock State";
        CustomerNos: List of [Code[20]];
        Request: JsonObject;
        Response: JsonObject;
        DefCode: Code[20];
        Content: Text;
        Lines: List of [Text];
    begin
        EventListener301.Reset();
        BindSubscription(EventListener301);
        // [SCENARIO] AC01: a view on three customers writes a file with three data lines to storage.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateExportDefinition();
        CustomerNos := Fixture.CreateCustomers(3, 'DXE AC01');
        Request.Add('dataExchDefCode', DefCode);
        Request.Add('tableId', Database::Customer);
        Request.Add('tableView', StrSubstNo(ThreeCustomersViewTok, CustomerNos.Get(1), CustomerNos.Get(2), CustomerNos.Get(3)));
        Request.Add('storageCode', Fixture.StorageCode());
        Request.Add('path', 'out/ac01.csv');

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);

        LibraryAssert.AreEqual('Success', Fixture.ReadText(Response, 'status'), 'AC01 status. ' + Fixture.ReadText(Response, 'error'));
        LibraryAssert.AreEqual(3, Fixture.ReadInt(Fixture.Data(Response), 'recordCount'), 'AC01 recordCount 3.');
        LibraryAssert.AreEqual('out/ac01.csv', Fixture.ReadText(Fixture.Data(Response), 'path'), 'AC01 path.');
        LibraryAssert.AreNotEqual(0, Fixture.ReadInt(Fixture.Data(Response), 'entryNo'), 'AC01 entry.');
        LibraryAssert.IsFalse(Fixture.Data(Response).Contains('contentBase64'), 'AC01 nothing inline.');
        LibraryAssert.IsTrue(MockState.HasFile('out/ac01.csv'), 'AC01 file in storage.');
        Content := Fixture.Decode(MockState.GetFileContent('out/ac01.csv'));
        Lines := Content.TrimEnd().Split(LineBreak());
        LibraryAssert.AreEqual(3, Lines.Count(), 'AC01 three data lines.');
        Customer.Get(CustomerNos.Get(1));
        LibraryAssert.IsTrue(Content.Contains(Customer."No."), 'AC01 file carries the customer number.');
        LibraryAssert.IsTrue(Content.Contains(Customer.Name), 'AC01 file carries the customer name.');
        LibraryAssert.AreEqual(StrLen(Content), Fixture.ReadInt(Fixture.Data(Response), 'contentLength'), 'AC01 contentLength.');
        EventListener301.AssertFileCount(1);
        UnbindSubscription(EventListener301);
    end;

    [Test]
    procedure AC02_RecordIds_InlineAndStorage()
    var
        Customer: Record Customer;
        MockState: Codeunit "Storage Mock State";
        CustomerNos: List of [Code[20]];
        Request: JsonObject;
        Response: JsonObject;
        RecordIds: JsonArray;
        CustomerNo: Code[20];
        DefCode: Code[20];
        Inline: Text;
    begin
        // [SCENARIO] AC02: recordIds with inline true returns the file and also stores it when storageCode is given.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateExportDefinition();
        CustomerNos := Fixture.CreateCustomers(2, 'DXE AC02');
        foreach CustomerNo in CustomerNos do begin
            Customer.Get(CustomerNo);
            RecordIds.Add(Format(Customer.SystemId, 0, 4));
        end;
        Request.Add('dataExchDefCode', DefCode);
        Request.Add('recordIds', RecordIds);
        Request.Add('storageCode', Fixture.StorageCode());
        Request.Add('folderPath', 'out');
        Request.Add('fileName', 'ac02.csv');
        Request.Add('inline', true);

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);

        LibraryAssert.AreEqual('Success', Fixture.ReadText(Response, 'status'), 'AC02 status. ' + Fixture.ReadText(Response, 'error'));
        LibraryAssert.AreEqual(2, Fixture.ReadInt(Fixture.Data(Response), 'recordCount'), 'AC02 recordCount 2.');
        LibraryAssert.AreEqual('out/ac02.csv', Fixture.ReadText(Fixture.Data(Response), 'path'), 'AC02 folderPath plus file name.');
        Inline := Fixture.ReadText(Fixture.Data(Response), 'contentBase64');
        LibraryAssert.AreNotEqual('', Inline, 'AC02 inline content.');
        LibraryAssert.AreEqual(Inline, MockState.GetFileContent('out/ac02.csv'), 'AC02 stored and inline bytes are the same.');
    end;

    [Test]
    procedure RecordIdsNotArray_RefusedWithParameter_1033()
    begin
        // [SCENARIO] #358: recordIds that is not a usable array is refused by name, not with a .NET conversion error.
        AssertRecordIdsNotArrayRefused(1033, 'must be an array of 1 to 1000 SystemId strings');
    end;

    [Test]
    procedure RecordIdsNotArray_RefusedWithParameter_1039()
    begin
        // [SCENARIO] #358: the same refusal in the language of the call.
        AssertRecordIdsNotArrayRefused(1039, 'verður að vera fylki með 1 til 1000 SystemId-strengjum');
    end;

    local procedure AssertRecordIdsNotArrayRefused(LanguageId: Integer; ExpectedText: Text)
    var
        Dispatcher: Codeunit "Dispatcher ori";
        TestConfirmation: Codeunit "Storage Test Confirmation ori";
        Values: JsonArray;
        EmptyObject: JsonObject;
        EmptyList: JsonArray;
        TooLongList: JsonArray;
        Request: JsonObject;
        Response: JsonObject;
        Value: JsonToken;
        DefCode: Code[20];
        ItemNo: Integer;
    begin
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateExportDefinition();
        Values.Add('x');
        Values.Add(5);
        Values.Add(true);
        Values.Add(EmptyObject);
        Values.Add(EmptyList);
        for ItemNo := 1 to 1001 do
            TooLongList.Add(Format(CreateGuid(), 0, 4));
        Values.Add(TooLongList);

        foreach Value in Values do begin
            Clear(Request);
            Request.Add('dataExchDefCode', DefCode);
            Request.Add('tableId', Database::Customer);
            Request.Add('inline', true);
            Request.Add('recordIds', Value);

            // The dispatcher applies the language of the call, as for a real caller.
            Response := TestConfirmation.Dispatch(Dispatcher, "Message Type ori"::"DataExchange.Export.Run", Request, LanguageId, false);

            Fixture.AssertRefusal(Response, 'InvalidParameterFormat', 'recordIds');
            LibraryAssert.IsTrue(Fixture.ReadText(Response, 'error').Contains(ExpectedText), 'Refusal text: ' + Fixture.ReadText(Response, 'error'));
            LibraryAssert.AreNotEqual('', Fixture.ReadText(Response, 'expected'), 'The refusal names the expected form.');
            LibraryAssert.AreNotEqual('', Fixture.ReadText(Response, 'nextStep'), 'The refusal says what to do.');
        end;

        LibraryAssert.AreEqual(0, EntryCount(DefCode), 'A refused export leaves no entry.');
    end;

    /// <summary>#372: missing SystemIds identify recordIds and leave no export entry, in English.</summary>
    [Test]
    procedure Issue372_RecordIds_1033()
    begin
        AssertEmptySelectionRefused(1033, true, 'Check the recordIds: send SystemIds of existing records in the table, then retry.');
    end;

    /// <summary>#372: missing SystemIds identify recordIds and leave no export entry, in Icelandic.</summary>
    [Test]
    procedure Issue372_RecordIds_1039()
    begin
        AssertEmptySelectionRefused(1039, true, 'Athugaðu recordIds: sendu SystemId-gildi færslna sem eru til í töflunni og reyndu svo aftur.');
    end;

    /// <summary>#372: an empty view keeps tableView and leaves no export entry, also with restricted permissions.</summary>
    [Test]
    [TestPermissions(TestPermissions::Restrictive)]
    procedure Issue372_TableView_1033()
    begin
        AssertEmptySelectionRefused(1033, false, 'Widen the tableView, then retry.');
    end;

    /// <summary>#372: an empty view keeps tableView and leaves no export entry, in Icelandic.</summary>
    [Test]
    procedure Issue372_TableView_1039()
    begin
        AssertEmptySelectionRefused(1039, false, 'Víkkaðu tableView og reyndu svo aftur.');
    end;

    local procedure AssertEmptySelectionRefused(LanguageId: Integer; UseRecordIds: Boolean; ExpectedNextStep: Text)
    var
        Customer: Record Customer;
        Dispatcher: Codeunit "Dispatcher ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        TestConfirmation: Codeunit "Storage Test Confirmation ori";
        Request: JsonObject;
        Response: JsonObject;
        RecordIds: JsonArray;
        DefCode: Code[20];
        MissingId: Guid;
        MissingNo: Code[20];
        ParameterName: Text;
        Received: Text;
    begin
        // [GIVEN] An isolated Generic Export definition on Customer and a selection matching no record.
        LowerPermissions.SetOutsideO365Scope();
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateExportDefinition();
        Request.Add('dataExchDefCode', DefCode);
        Request.Add('tableId', Database::Customer);
        Request.Add('inline', true);
        if UseRecordIds then begin
            MissingId := CreateGuid();
            LibraryAssert.IsFalse(Customer.GetBySystemId(MissingId), 'First SystemId must not exist.');
            RecordIds.Add(Format(MissingId, 0, 4));
            MissingId := CreateGuid();
            LibraryAssert.IsFalse(Customer.GetBySystemId(MissingId), 'Second SystemId must not exist.');
            RecordIds.Add(Format(MissingId, 0, 4));
            Request.Add('recordIds', RecordIds);
            RecordIds.WriteTo(Received);
            ParameterName := 'recordIds';
        end else begin
            MissingNo := CopyStr('X' + DelChr(Format(CreateGuid(), 0, 4), '=', '-'), 1, MaxStrLen(MissingNo));
            LibraryAssert.IsFalse(Customer.Get(MissingNo), 'Customer number must not exist.');
            Received := StrSubstNo(OneCustomerViewTok, MissingNo);
            Request.Add('tableView', Received);
            ParameterName := 'tableView';
        end;

        // [WHEN] The public dispatcher applies the requested language, as for an MCP caller.
        Response := TestConfirmation.Dispatch(Dispatcher, "Message Type ori"::"DataExchange.Export.Run", Request, LanguageId, false);

        // [THEN] The refusal names exactly the supplied selector and creates no Data Exch. entry.
        AssertEmptySelectionResponse(Response, DefCode, ParameterName, Received, ExpectedNextStep);
        if (LanguageId = 1033) and not UseRecordIds then begin
            LowerPermissions.SetExactPermissionSet('Storage79 Test ori');
            LowerPermissions.AddPermissionSet('BIFROST API ori');
            LowerPermissions.AddPermissionSet('BIFROST DataExch ori');
            LowerPermissions.AddPermissionSet('Storage79 DxRows ori');
            LowerPermissions.AddPermissionSet('Storage79 Source ori');
            LowerPermissions.AddPermissionSet('Storage79 Target ori');
            LibraryAssert.IsFalse(Customer.WritePermission(), 'The restricted caller cannot write customers.');
            Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);
            LowerPermissions.SetOutsideO365Scope();
            AssertEmptySelectionResponse(Response, DefCode, ParameterName, Received, ExpectedNextStep);
        end;
    end;

    local procedure AssertEmptySelectionResponse(Response: JsonObject; DefCode: Code[20]; ParameterName: Text; Received: Text; ExpectedNextStep: Text)
    begin
        Fixture.AssertRefusal(Response, 'PreconditionFailed', ParameterName);
        LibraryAssert.AreEqual(Received, Fixture.ReadText(Response, 'received'), 'The refusal preserves the supplied selector.');
        LibraryAssert.AreEqual(ExpectedNextStep, Fixture.ReadText(Response, 'nextStep'), 'The localized next step names only the selector used.');
        LibraryAssert.AreEqual(0, EntryCount(DefCode), 'The refused selection leaves no Data Exch. entry for its own definition.');
    end;

    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC03_InlineOverOneMegabyte_RollsBack()
    var
        DataExchDef: Record "Data Exch. Def";
        CustomerNos: List of [Code[20]];
        Request: JsonObject;
        DefCode: Code[20];
    begin
        // [SCENARIO] AC03: a result over 1 MB with inline true is refused and the export is rolled back.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateExportDefinition();
        DataExchDef.Get(DefCode);
        DataExchDef."Reading/Writing Codeunit" := Codeunit::"DataExch Test Big Writer ori";
        DataExchDef.Modify();
        CustomerNos := Fixture.CreateCustomers(1, 'DXE AC03');
        Request.Add('dataExchDefCode', DefCode);
        Request.Add('tableId', Database::Customer);
        Request.Add('tableView', StrSubstNo(OneCustomerViewTok, CustomerNos.Get(1)));
        Request.Add('inline', true);
        // asserterror rolls back the open transaction; commit the fixture so only the export is undone.
        Commit();

        asserterror Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);

        LibraryAssert.IsTrue(GetLastErrorText().Contains('1 MB'), 'AC03 names the 1 MB limit: ' + GetLastErrorText());
        LibraryAssert.AreEqual(0, EntryCount(DefCode), 'AC03 leaves no entry.');
    end;

    [Test]
    procedure AC04_ImportDefinition_Refused()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        // [SCENARIO] AC04: an import definition cannot export.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(0);
        Request.Add('dataExchDefCode', DefCode);
        Request.Add('tableId', Database::Customer);
        Request.Add('inline', true);

        Fixture.AssertRefusal(Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request), 'InvalidParameter', 'dataExchDefCode');
        LibraryAssert.AreEqual(0, EntryCount(DefCode), 'AC04 writes nothing.');
    end;

    [Test]
    procedure AC04_PaymentDefinition_PointsToPaymentExport()
    var
        Request: JsonObject;
        Response: JsonObject;
        DefCode: Code[20];
    begin
        // [SCENARIO] AC04: a payment export definition points to DataExchange.PaymentExport.Run.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateBareDefinition("Data Exchange Definition Type"::"Payment Export");
        Request.Add('tableId', Database::Customer);
        Request.Add('dataExchDefCode', DefCode);
        Request.Add('inline', true);

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);

        Fixture.AssertRefusal(Response, 'InvalidParameter', 'dataExchDefCode');
        LibraryAssert.IsTrue(Fixture.ReadText(Response, 'nextStep').Contains('DataExchange.PaymentExport.Run'), 'Names the payment export type.');
    end;

    [Test]
    procedure TableNotMappingTable_Refused()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        // [SCENARIO] A table other than the mapping table is refused.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateExportDefinition();
        Request.Add('dataExchDefCode', DefCode);
        Request.Add('tableId', Database::"Data Exch. Def");
        Request.Add('inline', true);

        Fixture.AssertRefusal(Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request), 'InvalidParameter', 'tableId');
        LibraryAssert.AreEqual(0, EntryCount(DefCode), 'Nothing is written.');
    end;

    [Test]
    procedure MissingSourceAndDelivery_CollectedTogether()
    var
        Request: JsonObject;
        Response: JsonObject;
        DefCode: Code[20];
    begin
        // [SCENARIO] Without a record selection and a delivery both problems are answered at once.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateExportDefinition();
        Request.Add('dataExchDefCode', DefCode);

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);

        Fixture.AssertRefusal(Response, 'MissingParameter', 'tableId');
        Fixture.AssertRefusal(Response, 'MissingParameter', 'storageCode');
    end;

    [Test]
    procedure NoMatchingRecords_PreconditionFailed()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        // [SCENARIO] A view that matches nothing is refused before any write.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateExportDefinition();
        Request.Add('dataExchDefCode', DefCode);
        Request.Add('tableId', Database::Customer);
        Request.Add('tableView', 'WHERE(No.=FILTER(ZZNOSUCHCUSTOMER))');
        Request.Add('inline', true);

        Fixture.AssertRefusal(Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request), 'PreconditionFailed', 'tableView');
        LibraryAssert.AreEqual(0, EntryCount(DefCode), 'Nothing is written.');
    end;

    [Test]
    procedure UnknownViewField_InvalidFilterField()
    var
        Request: JsonObject;
        Response: JsonObject;
        DefCode: Code[20];
    begin
        // [SCENARIO] The tableView is validated: an unknown field fails closed.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateExportDefinition();
        Request.Add('dataExchDefCode', DefCode);
        Request.Add('tableId', Database::Customer);
        Request.Add('tableView', 'WHERE(NoSuchField=FILTER(X))');
        Request.Add('inline', true);

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);

        LibraryAssert.AreEqual('Error', Fixture.ReadText(Response, 'status'), 'Unknown field refused.');
        LibraryAssert.AreEqual(0, EntryCount(DefCode), 'Nothing is written.');
    end;

    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure StorageWriteFailure_RollsBackEntry()
    var
        MockState: Codeunit "Storage Mock State";
        CustomerNos: List of [Code[20]];
        Request: JsonObject;
        DefCode: Code[20];
    begin
        // [SCENARIO] A failed storage write rolls the export back.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateExportDefinition();
        CustomerNos := Fixture.CreateCustomers(1, 'DXE FAIL');
        Request.Add('dataExchDefCode', DefCode);
        Request.Add('tableId', Database::Customer);
        Request.Add('tableView', StrSubstNo(OneCustomerViewTok, CustomerNos.Get(1)));
        Request.Add('storageCode', Fixture.StorageCode());
        Request.Add('path', 'out/fail.csv');
        MockState.FailNextWrite();
        Commit();

        asserterror Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);

        LibraryAssert.AreEqual(0, EntryCount(DefCode), 'No entry stays.');
        LibraryAssert.IsFalse(MockState.HasFile('out/fail.csv'), 'No file stays.');
    end;

    [Test]
    procedure PaymentExport_UnknownBatch_RecordNotFound()
    begin
        AssertMissingPaymentJournal369(false, false, 1033);
    end;

    [Test]
    /// <summary>#369: AC01 UnknownTemplate NamesTemplate 1033.</summary>
    procedure Scenario_AC01_UnknownTemplate_NamesTemplate_1033()
    begin
        AssertMissingPaymentJournal369(true, true, 1033);
    end;

    [Test]
    /// <summary>#369: AC01 UnknownTemplate NamesTemplate 1039.</summary>
    procedure Scenario_AC01_UnknownTemplate_NamesTemplate_1039()
    begin
        AssertMissingPaymentJournal369(true, true, 1039);
    end;

    [Test]
    /// <summary>#369: AC02 UnknownTemplate ReceivedIsTemplate.</summary>
    procedure Scenario_AC02_UnknownTemplate_ReceivedIsTemplate()
    begin
        AssertMissingPaymentJournal369(true, true, 1033);
    end;

    [Test]
    /// <summary>#369: AC03 UnknownBatch NamesBatch 1033.</summary>
    procedure Scenario_AC03_UnknownBatch_NamesBatch_1033()
    begin
        AssertMissingPaymentJournal369(false, false, 1033);
    end;

    [Test]
    /// <summary>#369: AC03 UnknownBatch NamesBatch 1039.</summary>
    procedure Scenario_AC03_UnknownBatch_NamesBatch_1039()
    begin
        AssertMissingPaymentJournal369(false, false, 1039);
    end;

    [Test]
    /// <summary>#369: AC04 BothUnknown NamesTemplateOnly.</summary>
    procedure Scenario_AC04_BothUnknown_NamesTemplateOnly()
    begin
        AssertMissingPaymentJournal369(true, false, 1033);
    end;

    [Test]
    /// <summary>#369: AC05 UnknownTemplate WritesNothing.</summary>
    procedure Scenario_AC05_UnknownTemplate_WritesNothing()
    begin
        AssertMissingPaymentJournal369(true, true, 1033);
    end;

    [Test]
    /// <summary>#369: AC08 Help ListsMissingTemplate.</summary>
    procedure Scenario_AC08_Help_ListsMissingTemplate()
    var
        Request: JsonObject;
        Response: JsonObject;
        ResponseText: Text;
    begin
        Request.ReadFrom('{"messageTypes":["DataExchange.PaymentExport.Run"],"chapters":["errors"]}');
        Response := Fixture.Dispatch("Message Type ori"::"Help.Implementation.Get", Request);
        LibraryAssert.AreEqual('Success', Fixture.ReadText(Response, 'status'), 'AC08 help succeeds.');
        Response.WriteTo(ResponseText);
        LibraryAssert.IsTrue(ResponseText.Contains('journalTemplate'), 'AC08 help names the missing template parameter.');
        LibraryAssert.IsTrue(ResponseText.Contains('RecordNotFound'), 'AC08 help documents RecordNotFound.');
    end;

    local procedure AssertMissingPaymentJournal369(MissingTemplate: Boolean; ExistingBatchName: Boolean; LanguageId: Integer)
    var
        GenJournalTemplate: Record "Gen. Journal Template";
        GenJournalBatch: Record "Gen. Journal Batch";
        DataExch: Record "Data Exch.";
        Dispatcher: Codeunit "Dispatcher ori";
        TestConfirmation: Codeunit "Storage Test Confirmation ori";
        Request: JsonObject;
        Response: JsonObject;
        Problem: JsonObject;
        Token: JsonToken;
        TemplateName: Code[10];
        BatchName: Code[10];
        SentTemplate: Code[10];
        SentBatch: Code[10];
        ExpectedParameter: Text;
        ExpectedReceived: Text;
        BeforeCount: Integer;
    begin
        // #369: the batch name exists under a different template, or neither name exists.
        Fixture.InitializeStorage();
        TemplateName := CopyStr('X369' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, 10);
        BatchName := 'EXISTS';
        GenJournalTemplate.Init();
        GenJournalTemplate.Name := TemplateName;
        GenJournalTemplate.Type := GenJournalTemplate.Type::Payments;
        GenJournalTemplate.Insert(false);
        GenJournalBatch.Init();
        GenJournalBatch."Journal Template Name" := TemplateName;
        GenJournalBatch.Name := BatchName;
        GenJournalBatch.Insert(false);
        SentTemplate := TemplateName;
        if MissingTemplate then
            SentTemplate := CopyStr('X369' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, 10);
        SentBatch := BatchName;
        if not ExistingBatchName then
            SentBatch := 'ABSENT';
        Request.Add('journalTemplate', SentTemplate);
        Request.Add('journalBatch', SentBatch);
        Request.Add('inline', true);
        BeforeCount := DataExch.Count();

        Response := TestConfirmation.Dispatch(Dispatcher, "Message Type ori"::"DataExchange.PaymentExport.Run", Request, LanguageId, false);

        ExpectedParameter := 'journalBatch';
        ExpectedReceived := SentBatch;
        if MissingTemplate then begin
            ExpectedParameter := 'journalTemplate';
            ExpectedReceived := SentTemplate;
        end;
        Fixture.AssertRefusal(Response, 'RecordNotFound', ExpectedParameter);
        Problem := Response;
        if Response.Get('errors', Token) then begin
            LibraryAssert.AreEqual(1, Token.AsArray().Count(), 'AC04 has exactly one problem.');
            Token.AsArray().Get(0, Token);
            Problem := Token.AsObject();
        end;
        LibraryAssert.AreEqual(ExpectedParameter, Fixture.ReadText(Problem, 'parameter'), 'The single problem points at the missing name.');
        LibraryAssert.AreEqual(ExpectedReceived, Fixture.ReadText(Problem, 'received'), 'AC02 received is the exact name sent.');
        LibraryAssert.AreEqual(BeforeCount, DataExch.Count(), 'AC05 refusal creates no Data Exch. entry.');
        GenJournalBatch.Delete(false);
        GenJournalTemplate.Delete(false);
    end;

    [Test]
    procedure PaymentExport_LowercaseName_InvalidParameterFormat()
    var
        Request: JsonObject;
    begin
        // [SCENARIO] Journal names are taken exactly as stored; a lowercase name is refused, not upper-cased.
        Fixture.InitializeStorage();
        Request.Add('journalTemplate', 'payment');
        Request.Add('journalBatch', 'DEFAULT');
        Request.Add('inline', true);

        Fixture.AssertRefusal(Fixture.Dispatch("Message Type ori"::"DataExchange.PaymentExport.Run", Request), 'InvalidParameterFormat', 'journalTemplate');
    end;

    [Test]
    procedure PaymentExport_EmptyBatch_PreconditionFailed()
    var
        GenJournalTemplate: Record "Gen. Journal Template";
        GenJournalBatch: Record "Gen. Journal Batch";
        Request: JsonObject;
    begin
        // [SCENARIO] A batch without lines has nothing to export.
        Fixture.InitializeStorage();
        GenJournalTemplate.Init();
        GenJournalTemplate.Name := 'ZZDXPAY';
        GenJournalTemplate.Type := GenJournalTemplate.Type::Payments;
        if GenJournalTemplate.Insert() then;
        GenJournalBatch.Init();
        GenJournalBatch."Journal Template Name" := 'ZZDXPAY';
        GenJournalBatch.Name := 'EMPTY';
        if GenJournalBatch.Insert() then;
        Request.Add('journalTemplate', 'ZZDXPAY');
        Request.Add('journalBatch', 'EMPTY');
        Request.Add('inline', true);

        Fixture.AssertRefusal(Fixture.Dispatch("Message Type ori"::"DataExchange.PaymentExport.Run", Request), 'PreconditionFailed', 'journalBatch');
    end;

    [Test]
    procedure PaymentExport_NoDelivery_MissingParameter()
    var
        Request: JsonObject;
    begin
        // [SCENARIO] A payment export without storageCode or inline is refused.
        Request.Add('journalTemplate', 'ZZDXPAY');
        Request.Add('journalBatch', 'EMPTY');

        Fixture.AssertRefusal(Fixture.Dispatch("Message Type ori"::"DataExchange.PaymentExport.Run", Request), 'MissingParameter', 'storageCode');
    end;

    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC04_PersistedWriter()
    var
        Writer: Codeunit "DataExch Test Big Writer ori";
        Response: JsonObject;
        DefCode: Code[20];
    begin
        // [SCENARIO] AC04: a small writer that persists its file returns exactly those bytes inline.
        DefCode := PrepareWriterExport(Response, 1, false, Writer);
        LibraryAssert.AreEqual('Success', Fixture.ReadText(Response, 'status'), 'AC04 status. ' + Fixture.ReadText(Response, 'error'));
        LibraryAssert.AreEqual(Writer.SmallContent(), Fixture.Decode(Fixture.ReadText(Fixture.Data(Response), 'contentBase64')), 'AC04 bytes.');
        LibraryAssert.AreEqual(StrLen(Writer.SmallContent()), Fixture.ReadInt(Fixture.Data(Response), 'contentLength'), 'AC04 length.');
        LibraryAssert.AreEqual(1, EntryCount(DefCode), 'AC04 entry kept.');
    end;

    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC01_UnpersistedWriter_Inline()
    var
        Writer: Codeunit "DataExch Test Big Writer ori";
        Response: JsonObject;
        DefCode: Code[20];
    begin
        // [SCENARIO] AC01: a writer that fills the entry file without Modify (as Export Generic XML) still delivers inline.
        DefCode := PrepareWriterExport(Response, 2, false, Writer);
        LibraryAssert.AreEqual('Success', Fixture.ReadText(Response, 'status'), 'AC01 status. ' + Fixture.ReadText(Response, 'error'));
        LibraryAssert.AreEqual(Writer.SmallContent(), Fixture.Decode(Fixture.ReadText(Fixture.Data(Response), 'contentBase64')), 'AC01 bytes.');
        LibraryAssert.AreNotEqual(0, Fixture.ReadInt(Fixture.Data(Response), 'entryNo'), 'AC01 entry no.');
        LibraryAssert.AreEqual(1, EntryCount(DefCode), 'AC01 entry kept.');
    end;

    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC02_UnpersistedWriter_Storage()
    var
        MockState: Codeunit "Storage Mock State";
        Writer: Codeunit "DataExch Test Big Writer ori";
        Response: JsonObject;
    begin
        EventListener301.Reset();
        BindSubscription(EventListener301);
        // [SCENARIO] AC02: the same writer delivers the XML to the Mock storage; the stored bytes are read back.
        PrepareWriterExport(Response, 2, true, Writer);
        LibraryAssert.AreEqual('Success', Fixture.ReadText(Response, 'status'), 'AC02 status. ' + Fixture.ReadText(Response, 'error'));
        LibraryAssert.IsTrue(MockState.HasFile('out/ac02xml.xml'), 'AC02 file in storage.');
        LibraryAssert.AreEqual(Writer.SmallContent(), Fixture.Decode(MockState.GetFileContent('out/ac02xml.xml')), 'AC02 stored bytes.');
        EventListener301.AssertFileCount(1);
        UnbindSubscription(EventListener301);
    end;

    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC06_EmptyWriter()
    var
        MockState: Codeunit "Storage Mock State";
        Writer: Codeunit "DataExch Test Big Writer ori";
        Request: JsonObject;
        DefCode: Code[20];
    begin
        // [SCENARIO] AC06: a writer without output is refused naming the definition and nothing is kept.
        DefCode := PrepareWriterRequest(Request, true);
        Writer.SetMode(3);
        asserterror Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);
        LibraryAssert.IsTrue(GetLastErrorText().Contains(DefCode), 'AC06 names the definition: ' + GetLastErrorText());
        LibraryAssert.AreEqual(0, EntryCount(DefCode), 'AC06 no entry.');
        LibraryAssert.IsFalse(MockState.HasFile('out/ac02xml.xml'), 'AC06 no file.');
    end;

    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC03_StepFailure()
    var
        MockState: Codeunit "Storage Mock State";
        Writer: Codeunit "DataExch Test Big Writer ori";
        Request: JsonObject;
        DefCode: Code[20];
    begin
        // [SCENARIO] AC03: a writer exception is raised and rolls the export back.
        DefCode := PrepareWriterRequest(Request, true);
        Writer.SetMode(4);
        asserterror Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);
        LibraryAssert.IsTrue(GetLastErrorText().Contains('Test writer failure.'), 'AC03 carries the cause: ' + GetLastErrorText());
        LibraryAssert.AreEqual(0, EntryCount(DefCode), 'AC03 no entry.');
        LibraryAssert.IsFalse(MockState.HasFile('out/ac02xml.xml'), 'AC03 no file.');
    end;

    /// <summary>#345: a standard Business Central post-mapping codeunit commits under Omit Commit, so Export.Run publishes commits true.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Issue345_StandardPostMapping_CommitsUnderOmitCommit()
    var
        Customer: Record Customer;
        DataExchMapping: Record "Data Exch. Mapping";
        CurrencyExchangeRate: Record "Currency Exchange Rate";
        Writer: Codeunit "DataExch Test Big Writer ori";
        Request: JsonObject;
        DefCode: Code[20];
        CustomerNos: List of [Code[20]];
        CallerNameTok: Label 'DXE 345 caller write', Locked = true;
    begin
        // [SCENARIO] #345 AC1: with Map Currency Exchange Rate as post-mapping, a writer error rolls back neither the caller's earlier write nor the export entry.
        // Scenario_AC03_StepFailure shows the opposite for a definition without a committing codeunit.
        DefCode := PrepareWriterRequest(Request, false);
        DataExchMapping.SetRange("Data Exch. Def Code", DefCode);
        DataExchMapping.FindFirst();
        DataExchMapping."Post-Mapping Codeunit" := Codeunit::"Map Currency Exchange Rate";
        DataExchMapping.Modify();
        AddRateFieldMapping(DataExchMapping, 1, CurrencyExchangeRate.FieldNo("Currency Code"));
        AddRateFieldMapping(DataExchMapping, 2, CurrencyExchangeRate.FieldNo("Relational Exch. Rate Amount"));
        CustomerNos := Fixture.CreateCustomers(1, 'DXE 345');
        Commit();
        Customer.Get(CustomerNos.Get(1));
        Customer.Name := CallerNameTok;
        Customer.Modify();
        Writer.SetMode(4);

        asserterror DispatchRaw("Message Type ori"::"DataExchange.Export.Run", Request);

        LibraryAssert.IsTrue(GetLastErrorText().Contains('Test writer failure.'), '#345 the writer failed after the mapping: ' + GetLastErrorText());
        LibraryAssert.AreEqual(1, EntryCount(DefCode), '#345 the export entry was committed.');
        Customer.Get(CustomerNos.Get(1));
        LibraryAssert.AreEqual(CallerNameTok, Customer.Name, '#345 the earlier write of the caller was committed.');
    end;

    local procedure AddRateFieldMapping(DataExchMapping: Record "Data Exch. Mapping"; ColumnNo: Integer; FieldNo: Integer)
    var
        FieldMapping: Record "Data Exch. Field Mapping";
    begin
        FieldMapping.Init();
        FieldMapping."Data Exch. Def Code" := DataExchMapping."Data Exch. Def Code";
        FieldMapping."Data Exch. Line Def Code" := DataExchMapping."Data Exch. Line Def Code";
        FieldMapping."Table ID" := Database::"Currency Exchange Rate";
        FieldMapping."Column No." := ColumnNo;
        FieldMapping."Field ID" := FieldNo;
        FieldMapping.Insert();
    end;

    local procedure PrepareWriterExport(var Response: JsonObject; Mode: Integer; ToStorage: Boolean; var Writer: Codeunit "DataExch Test Big Writer ori") DefCode: Code[20]
    var
        Request: JsonObject;
    begin
        DefCode := PrepareWriterRequest(Request, ToStorage);
        Writer.SetMode(Mode);
        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);
    end;

    /// <summary>#368 AC01: verifies EmptyTableId Refused through the public dispatcher.</summary>
    [Test]
    procedure Scenario_AC01_EmptyTableId_Refused()
    begin
        AssertSource368(1);
    end;

    /// <summary>#368 AC02: verifies NullTableId Refused through the public dispatcher.</summary>
    [Test]
    procedure Scenario_AC02_NullTableId_Refused()
    begin
        AssertSource368(2);
    end;

    /// <summary>#368 AC03: verifies ZeroTableId Refused through the public dispatcher.</summary>
    [Test]
    procedure Scenario_AC03_ZeroTableId_Refused()
    begin
        AssertSource368(3);
    end;

    /// <summary>#368 AC04: verifies EmptyTableName Refused through the public dispatcher.</summary>
    [Test]
    procedure Scenario_AC04_EmptyTableName_Refused()
    begin
        AssertSource368(4);
    end;

    /// <summary>#368 AC05: verifies NullRecordIds Refused through the public dispatcher.</summary>
    [Test]
    procedure Scenario_AC05_NullRecordIds_Refused()
    begin
        AssertSource368(5);
    end;

    /// <summary>#368 AC06: verifies EmptyTableId NoEntry through the public dispatcher.</summary>
    [Test]
    procedure Scenario_AC06_EmptyTableId_NoEntry()
    begin
        AssertSource368(6);
    end;

    /// <summary>#368 AC07: verifies RefusalText 1033 through the public dispatcher.</summary>
    [Test]
    procedure Scenario_AC07_RefusalText_1033()
    begin
        AssertSource368(7);
    end;

    /// <summary>#368 AC08: verifies RefusalText 1039 through the public dispatcher.</summary>
    [Test]
    procedure Scenario_AC08_RefusalText_1039()
    begin
        AssertSource368(8);
    end;

    /// <summary>#368 AC09: verifies EmptyTableId TableNameUsed through the public dispatcher.</summary>
    [Test]
    procedure Scenario_AC09_EmptyTableId_TableNameUsed()
    begin
        AssertSource368(9);
    end;

    /// <summary>#368 AC10: verifies EmptyTableId WrongTableName through the public dispatcher.</summary>
    [Test]
    procedure Scenario_AC10_EmptyTableId_WrongTableName()
    begin
        AssertSource368(10);
    end;

    /// <summary>#368 AC11: verifies EmptyTableId RecordIds through the public dispatcher.</summary>
    [Test]
    procedure Scenario_AC11_EmptyTableId_RecordIds()
    begin
        AssertSource368(11);
    end;

    /// <summary>#368 AC12: verifies InvalidTableId OneError through the public dispatcher.</summary>
    [Test]
    procedure Scenario_AC12_InvalidTableId_OneError()
    begin
        AssertSource368(12);
    end;

    /// <summary>#368 AC13: verifies InvalidRecordIds OneError through the public dispatcher.</summary>
    [Test]
    procedure Scenario_AC13_InvalidRecordIds_OneError()
    begin
        AssertSource368(13);
    end;

    /// <summary>#368 AC14: verifies InvalidTableName OneError through the public dispatcher.</summary>
    [Test]
    procedure Scenario_AC14_InvalidTableName_OneError()
    begin
        AssertSource368(14);
    end;

    /// <summary>#368 AC16: verifies NullTableName Refused through the public dispatcher.</summary>
    [Test]
    procedure Scenario_AC16_NullTableName_Refused()
    begin
        AssertSource368(16);
    end;

    /// <summary>#368 AC17: verifies EmptyTextRecordIds OneError through the public dispatcher.</summary>
    [Test]
    procedure Scenario_AC17_EmptyTextRecordIds_OneError()
    begin
        AssertSource368(17);
    end;

    /// <summary>#368 AC18: verifies EmptyArrayRecordIds OneError through the public dispatcher.</summary>
    [Test]
    procedure Scenario_AC18_EmptyArrayRecordIds_OneError()
    begin
        AssertSource368(18);
    end;

    /// <summary>#368 AC19: verifies ViewAndNullRecordIds OneError through the public dispatcher.</summary>
    [Test]
    procedure Scenario_AC19_ViewAndNullRecordIds_OneError()
    begin
        AssertSource368(19);
    end;

    /// <summary>#368 boundary: verifies NullTableId TableNameUsed.</summary>
    [Test]
    procedure Source368_NullTableId_TableNameUsed()
    begin
        AssertSource368(20);
    end;

    /// <summary>#368 boundary: verifies ZeroTableId TableNameUsed.</summary>
    [Test]
    procedure Source368_ZeroTableId_TableNameUsed()
    begin
        AssertSource368(21);
    end;

    /// <summary>#368 boundary: verifies ValidTableId WinsOverName.</summary>
    [Test]
    procedure Source368_ValidTableId_WinsOverName()
    begin
        AssertSource368(22);
    end;

    /// <summary>#368 boundary: verifies InvalidTableId WinsOverName.</summary>
    [Test]
    procedure Source368_InvalidTableId_WinsOverName()
    begin
        AssertSource368(23);
    end;

    /// <summary>#368 boundary: verifies ArrayTableName OneError.</summary>
    [Test]
    procedure Source368_ArrayTableName_OneError()
    begin
        AssertSource368(24);
    end;

    /// <summary>#368 boundary: verifies AllEmptySources OneError.</summary>
    [Test]
    procedure Source368_AllEmptySources_OneError()
    begin
        AssertSource368(25);
    end;

    /// <summary>#368 boundary: verifies AbsentSources OneError.</summary>
    [Test]
    procedure Source368_AbsentSources_OneError()
    begin
        AssertSource368(26);
    end;

    local procedure AssertSource368(Scenario: Integer)
    var
        Customer: Record Customer;
        Dispatcher: Codeunit "Dispatcher ori";
        TestConfirmation: Codeunit "Storage Test Confirmation ori";
        Request: JsonObject;
        Response: JsonObject;
        EmptyObject: JsonObject;
        RecordIds: JsonArray;
        NullValue: JsonValue;
        ErrorsToken: JsonToken;
        DefCode: Code[20];
        ExpectedCode: Text;
        ExpectedParameter: Text;
        LanguageId: Integer;
    begin
        // [GIVEN] A headless two-column definition and one synthetic customer.
        DefCode := PrepareSource368(Request, Customer);
        NullValue.SetValueToNull();
        ExpectedCode := 'MissingParameter';
        ExpectedParameter := 'tableId';
        LanguageId := GlobalLanguage();
        // [WHEN] A single source parameter is absent, empty, null or malformed.
        case Scenario of
            1, 6, 7, 8, 9, 10, 11:
                Request.Add('tableId', '');
            2, 20:
                Request.Add('tableId', NullValue);
            3, 21:
                Request.Add('tableId', 0);
            4:
                Request.Add('tableName', '');
            5:
                Request.Add('recordIds', NullValue);
            12, 23:
                Request.Add('tableId', 'abc');
            13:
                Request.Add('recordIds', 'x');
            14:
                Request.Add('tableName', EmptyObject);
            16:
                Request.Add('tableName', NullValue);
            17:
                Request.Add('recordIds', '');
            18:
                Request.Add('recordIds', RecordIds);
            22:
                Request.Add('tableId', Database::Customer);
            24:
                Request.Add('tableName', RecordIds);
            25:
                begin
                    Request.Add('tableId', '');
                    Request.Add('tableName', NullValue);
                    Request.Add('recordIds', NullValue);
                end;
            19:
                begin
                    Request.Add('tableId', Database::Customer);
                    Request.Add('recordIds', NullValue);
                end;
        end;
        if Scenario in [5, 11, 12, 13, 14, 17, 18, 23, 24, 25, 26] then
            Request.Remove('tableView');
        if Scenario = 7 then
            LanguageId := 1033;
        if Scenario = 8 then
            LanguageId := 1039;
        if Scenario in [9, 20, 21, 23] then
            Request.Add('tableName', 'Customer');
        if Scenario = 22 then
            Request.Add('tableName', 'Currency');
        if Scenario = 10 then begin
            Request.Add('tableName', 'Currency');
            ExpectedCode := 'InvalidParameter';
            ExpectedParameter := 'tableName';
        end;
        if Scenario = 11 then begin
            RecordIds.Add(Format(Customer.SystemId, 0, 4));
            Request.Add('recordIds', RecordIds);
        end;
        if Scenario in [12, 13, 14, 17, 18, 23, 24] then begin
            ExpectedCode := 'InvalidParameterFormat';
            case Scenario of
                13, 17, 18:
                    ExpectedParameter := 'recordIds';
                14, 24:
                    ExpectedParameter := 'tableName';
            end;
        end;
        if Scenario = 19 then begin
            ExpectedCode := 'InvalidParameter';
            ExpectedParameter := 'tableView';
        end;
        Response := TestConfirmation.Dispatch(Dispatcher, "Message Type ori"::"DataExchange.Export.Run", Request, LanguageId, false);
        // [THEN] Valid fallback selects exactly one customer; refusals never write an entry.
        if Scenario in [9, 11, 20, 21, 22] then begin
            LibraryAssert.AreEqual('Success', Fixture.ReadText(Response, 'status'), '#368 valid fallback succeeds. ' + Fixture.ReadText(Response, 'error'));
            LibraryAssert.AreEqual(1, Fixture.ReadInt(Fixture.Data(Response), 'recordCount'), '#368 fallback exports only the selected customer.');
            LibraryAssert.IsTrue(Fixture.Decode(Fixture.ReadText(Fixture.Data(Response), 'contentBase64')).Contains(Customer."No."), '#368 exports the selected customer number.');
        end else begin
            if Scenario = 6 then
                LibraryAssert.AreEqual(0, EntryCount(DefCode), '#368 AC06 refuses before creating an entry.');
            Fixture.AssertRefusal(Response, ExpectedCode, ExpectedParameter);
            if Response.Get('errors', ErrorsToken) then
                LibraryAssert.AreEqual(1, ErrorsToken.AsArray().Count(), '#368 exactly one source refusal.');
            LibraryAssert.AreEqual(0, EntryCount(DefCode), '#368 refused source creates no entry for its own definition.');
            if Scenario = 7 then
                LibraryAssert.AreEqual('Name the records to export with tableId or tableName (and an optional tableView), or with recordIds.', Fixture.ReadText(Response, 'error'), '#368 English source refusal.');
            if Scenario = 8 then
                LibraryAssert.AreEqual('Tilgreindu færslurnar sem á að flytja út með tableId eða tableName (og valfrjálsu tableView), eða með recordIds.', Fixture.ReadText(Response, 'error'), '#368 Icelandic source refusal.');
        end;
    end;

    local procedure PrepareSource368(var Request: JsonObject; var Customer: Record Customer) DefCode: Code[20]
    var
        DataExchDef: Record "Data Exch. Def";
        CustomerNos: List of [Code[20]];
    begin
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateExportDefinition();
        DataExchDef.Get(DefCode);
        DataExchDef."Reading/Writing Codeunit" := Codeunit::"DataExch Csv Writer ori";
        DataExchDef.Modify();
        CustomerNos := Fixture.CreateCustomers(1, 'DXE 368');
        Customer.Get(CustomerNos.Get(1));
        Request.Add('dataExchDefCode', DefCode);
        Request.Add('tableView', StrSubstNo(OneCustomerViewTok, Customer."No."));
        Request.Add('inline', true);
    end;

    local procedure PrepareWriterRequest(var Request: JsonObject; ToStorage: Boolean) DefCode: Code[20]
    var
        DataExchDef: Record "Data Exch. Def";
        CustomerNos: List of [Code[20]];
    begin
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateExportDefinition();
        DataExchDef.Get(DefCode);
        DataExchDef."Reading/Writing Codeunit" := Codeunit::"DataExch Test Big Writer ori";
        DataExchDef.Modify();
        CustomerNos := Fixture.CreateCustomers(1, 'DXE WRT');
        Request.Add('dataExchDefCode', DefCode);
        Request.Add('tableId', Database::Customer);
        Request.Add('tableView', StrSubstNo(OneCustomerViewTok, CustomerNos.Get(1)));
        if ToStorage then begin
            Request.Add('storageCode', Fixture.StorageCode());
            Request.Add('path', 'out/ac02xml.xml');
        end else
            Request.Add('inline', true);
        Commit();
    end;

    local procedure EntryCount(DefCode: Code[20]): Integer
    var
        DataExch: Record "Data Exch.";
    begin
        DataExch.SetRange("Data Exch. Def Code", DefCode);
        exit(DataExch.Count());
    end;

    /// <summary>#241 AC02: Export.Run is a write; it runs without expectedCount and without a confirmation preview.</summary>
    [Test]
    procedure Audit241_ExportRun_NeedsNoConfirmation()
    var
        MockState: Codeunit "Storage Mock State";
        CustomerNos: List of [Code[20]];
        Request: JsonObject;
        Confirmed: JsonObject;
        DefCode: Code[20];
    begin
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateExportDefinition();
        CustomerNos := Fixture.CreateCustomers(1, 'DXE 224');
        Request.Add('dataExchDefCode', DefCode);
        Request.Add('tableId', Database::Customer);
        Request.Add('tableView', StrSubstNo(OneCustomerViewTok, CustomerNos.Get(1)));
        Request.Add('storageCode', Fixture.StorageCode());
        Request.Add('path', 'out/audit224.csv');

        Confirmed := DispatchRaw("Message Type ori"::"DataExchange.Export.Run", Request);

        LibraryAssert.AreEqual('Success', Fixture.ReadText(Confirmed, 'status'), 'The export runs without a count. ' + Fixture.ReadText(Confirmed, 'error'));
        LibraryAssert.IsTrue(MockState.HasFile('out/audit224.csv'), 'The export writes the file.');
    end;

    /// <summary>#241 AC02: a wrong expectedCount is accepted and ignored; the export runs.</summary>
    [Test]
    procedure Audit241_ExportRun_WrongCount_IsIgnored()
    var
        MockState: Codeunit "Storage Mock State";
        CustomerNos: List of [Code[20]];
        Request: JsonObject;
        Response: JsonObject;
        DefCode: Code[20];
    begin
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateExportDefinition();
        CustomerNos := Fixture.CreateCustomers(1, 'DXE 224B');
        Request.Add('dataExchDefCode', DefCode);
        Request.Add('tableId', Database::Customer);
        Request.Add('tableView', StrSubstNo(OneCustomerViewTok, CustomerNos.Get(1)));
        Request.Add('storageCode', Fixture.StorageCode());
        Request.Add('path', 'out/audit224b.csv');
        Request.Add('expectedCount', 7);

        Response := DispatchRaw("Message Type ori"::"DataExchange.Export.Run", Request);

        LibraryAssert.AreEqual('Success', Fixture.ReadText(Response, 'status'), 'A wrong count is ignored, not refused. ' + Fixture.ReadText(Response, 'error'));
        LibraryAssert.IsTrue(MockState.HasFile('out/audit224b.csv'), 'The export ran despite the wrong count.');
    end;

    local procedure DispatchRaw(MessageType: Enum "Message Type ori"; RequestJson: JsonObject) ResponseJson: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseContentType: Text[100];
        MessageVersion: Enum "Message Version ori";
        RequestText: Text;
        ResponseText: Text;
    begin
        RequestJson.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        Dispatcher.Execute(MessageType, MessageVersion, '', '', 'application/json', RequestContent, ResponseContent, ResponseContentType);
        ResponseContent.GetSubText(ResponseText, 1);
        LibraryAssert.IsTrue(ResponseJson.ReadFrom(ResponseText), 'The public dispatcher must return JSON.');
    end;

    local procedure LineBreak(): Text
    var
        Lf: Text[1];
    begin
        Lf[1] := 10;
        exit(Lf);
    end;
}
