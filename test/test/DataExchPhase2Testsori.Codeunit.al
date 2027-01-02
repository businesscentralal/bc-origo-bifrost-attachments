namespace Origo.Bifrost.Attachments.Test;

using Microsoft.EServices.EDocument;
using Microsoft.Finance.GeneralLedger.Setup;
using Microsoft.Finance.Currency;
using Microsoft.Finance.VAT.Setup;
using Microsoft.Foundation.NoSeries;
using Microsoft.Foundation.Attachment;
using Microsoft.Foundation.PaymentTerms;
using Microsoft.Purchases.Document;
using Microsoft.Purchases.Setup;
using Microsoft.Purchases.Vendor;
using Microsoft.Sales.Customer;
using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.IO;
using System.Utilities;
using System.Text;

/// <summary>
/// Phase 2 (#23): incoming documents with Data Exchange Type on CommitToRecord and CreateLinked.
/// </summary>
codeunit 96237 "DataExch Phase2 Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        LibraryAssert: Codeunit System.TestLibraries.Utilities."Library Assert";
        MockCodeTok: Label 'MOCK', Locked = true;
        TypeSetHintTok: Label 'DataExchange.Type.Set', Locked = true;

    /// <summary>Verifies persisted processing errors are scoped to one document and have bilingual next steps.</summary>
    [Test]
    procedure PersistedProcessingErrors_AreScopedAndBilingual()
    begin
        AssertPersistedProcessingErrors(1033, 'Inspect Incoming.Document.Get');
        AssertPersistedProcessingErrors(1039, 'Skoðaðu Incoming.Document.Get');
    end;

    local procedure AssertPersistedProcessingErrors(LanguageId: Integer; ExpectedNextStep: Text)
    var
        IncomingDocument: Record "Incoming Document";
        OtherDocument: Record "Incoming Document";
        ErrorMessage: Record "Error Message";
        AttachmentMgt: Codeunit "Storage Attachment Mgt ori";
        ProcessErrors: JsonArray;
        Token: JsonToken;
        SavedLanguage: Integer;
    begin
        IncomingDocument.Get(IncomingDocument.CreateIncomingDocument('BIFT-167 error context', ''));
        OtherDocument.Get(OtherDocument.CreateIncomingDocument('BIFT-167 other context', ''));
        ErrorMessage.Init();
        ErrorMessage."Context Record ID" := OtherDocument.RecordId;
        ErrorMessage."Message Type" := ErrorMessage."Message Type"::Error;
        ErrorMessage.Message := 'Unrelated private failure';
        ErrorMessage.Insert(true);
        ErrorMessage.Init();
        ErrorMessage.ID := 0;
        ErrorMessage."Context Record ID" := IncomingDocument.RecordId;
        ErrorMessage."Message Type" := ErrorMessage."Message Type"::Error;
        ErrorMessage.Message := 'The selected definition has no target table.';
        ErrorMessage.Insert(true);
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        AttachmentMgt.CollectProcessErrors(IncomingDocument, '', ProcessErrors);
        GlobalLanguage(SavedLanguage);
        LibraryAssert.AreEqual(1, ProcessErrors.Count(), 'Only this document persisted error must be returned.');
        ProcessErrors.Get(0, Token);
        LibraryAssert.AreEqual('The selected definition has no target table.', ReadText(Token.AsObject(), 'message'), 'Return the actual persisted error.');
        LibraryAssert.AreEqual('BusinessCentralError', ReadText(Token.AsObject(), 'code'), 'Return a stable code.');
        LibraryAssert.IsTrue(ReadText(Token.AsObject(), 'nextStep').StartsWith(ExpectedNextStep), 'Next step must be translated.');
        ErrorMessage.SetRange("Context Record ID", IncomingDocument.RecordId);
        ErrorMessage.DeleteAll(true);
        ErrorMessage.SetRange("Context Record ID", OtherDocument.RecordId);
        ErrorMessage.DeleteAll(true);
        IncomingDocument.Delete(true);
        OtherDocument.Delete(true);
    end;

    [Test]
    procedure AC01_CommitToRecord_SetsDataExchangeType_LeavesUnprocessed()
    var
        IncomingDocument: Record "Incoming Document";
        Session: Record "Storage Upload Session ori";
        TempArgument: Record "Message Argument ori" temporary;
        TypeCode: Code[20];
        UploadId: Text;
        EntryNo: Integer;
        UploadGuid: Guid;
    begin
        // [SCENARIO] AC01: CommitToRecord IncomingDocument with an existing type sets the type and does not process.
        Initialize();
        TypeCode := SeedImportType();
        BeginAndAppend(UploadId, 'phase2-ac01.csv', 'vendor,amount');

        ExecuteCommit(TempArgument, UploadId, TypeCode, false, 'BIFT-P2-AC01');
        LibraryAssert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'AC01 status');
        EntryNo := ReadDataInt(TempArgument, 'incomingDocumentEntryNo');
        LibraryAssert.AreNotEqual(0, EntryNo, 'AC01 creates an incoming document.');
        LibraryAssert.AreEqual(TypeCode, ReadDataText(TempArgument, 'dataExchangeType'), 'AC01 echoes the type.');
        LibraryAssert.AreEqual(TypeCode, ReadDataText(TempArgument, 'requestedDataExchangeType'), '#197 AC02 requested type.');
        LibraryAssert.AreEqual(TypeCode, ReadDataText(TempArgument, 'appliedDataExchangeType'), '#197 AC02 no switch: applied equals requested.');
        LibraryAssert.AreEqual(false, ReadDataBool(TempArgument, 'processed'), 'AC01 processed is false.');

        IncomingDocument.Get(EntryNo);
        LibraryAssert.AreEqual(TypeCode, IncomingDocument."Data Exchange Type", 'AC01 stored type.');
        Evaluate(UploadGuid, UploadId);
        Session.Get(UploadGuid);
        LibraryAssert.AreEqual(Session.Status::Committed, Session.Status, 'AC01 session is committed.');
    end;

    [Test]
    procedure Issue197_CommitToRecord_ReportsRequestedAndAppliedType_WhenBcSwitchesType()
    var
        IncomingDocument: Record "Incoming Document";
        TempArgument: Record "Message Argument ori" temporary;
        SwitchSim: Codeunit "DataExch Type Switch Sim ori";
        RequestedType: Code[20];
        AppliedType: Code[20];
        UploadId: Text;
        EntryNo: Integer;
    begin
        // [SCENARIO] #197 AC01: BC re-detects the type on attachment insert; the answer reports both the requested and the applied type.
        Initialize();
        RequestedType := SeedImportType();
        AppliedType := SeedImportType();
        BeginAndAppend(UploadId, 'issue197-ac01.csv', 'vendor,amount');
        SwitchSim.SetSwitchToType(AppliedType);
        BindSubscription(SwitchSim);

        ExecuteCommit(TempArgument, UploadId, RequestedType, false, 'BIFT-197-AC01');
        UnbindSubscription(SwitchSim);

        LibraryAssert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), '#197 AC01 status');
        EntryNo := ReadDataInt(TempArgument, 'incomingDocumentEntryNo');
        LibraryAssert.AreEqual(RequestedType, ReadDataText(TempArgument, 'requestedDataExchangeType'), '#197 AC01 requested type is the one sent.');
        LibraryAssert.AreEqual(AppliedType, ReadDataText(TempArgument, 'appliedDataExchangeType'), '#197 AC01 applied type is the one BC chose.');
        LibraryAssert.AreEqual(AppliedType, ReadDataText(TempArgument, 'dataExchangeType'), '#197 AC01 legacy type reports the applied type.');
        IncomingDocument.Get(EntryNo);
        LibraryAssert.AreEqual(AppliedType, IncomingDocument."Data Exchange Type", '#197 AC01 stored type equals the applied type.');
    end;

    [Test]
    procedure AC02_CommitToRecord_ProcessTrue_KeepsDocumentOnProcessErrors()
    var
        IncomingDocument: Record "Incoming Document";
        TempArgument: Record "Message Argument ori" temporary;
        ResponseJson: JsonObject;
        ProcessErrors: JsonArray;
        Token: JsonToken;
        TypeCode: Code[20];
        UploadId: Text;
        EntryNo: Integer;
        DataObject: JsonObject;
    begin
        // [SCENARIO] AC02: process true returns Success with processErrors; the incoming document remains.
        Initialize();
        TypeCode := SeedImportType();
        BeginAndAppend(UploadId, 'phase2-ac02.csv', 'vendor,amount');

        ExecuteCommit(TempArgument, UploadId, TypeCode, true, 'BIFT-P2-AC02');
        ResponseJson := TempArgument.GetResponseJson();
        LibraryAssert.AreEqual('Success', ReadText(ResponseJson, 'status'), 'AC02 upload stays Success.');
        EntryNo := ReadDataInt(TempArgument, 'incomingDocumentEntryNo');
        LibraryAssert.AreNotEqual(0, EntryNo, 'AC02 keeps the incoming document.');
        LibraryAssert.IsTrue(IncomingDocument.Get(EntryNo), 'AC02 document exists after process.');
        DataObject := ReadData(ResponseJson);
        LibraryAssert.IsTrue(DataObject.Get('processErrors', Token), 'AC02 returns processErrors.');
        ProcessErrors := Token.AsArray();
        LibraryAssert.IsTrue(ProcessErrors.Count() > 0, 'Invalid processing must return its errors.');
        ProcessErrors.Get(0, Token);
        LibraryAssert.IsTrue(Token.IsObject(), 'Processing errors must be structured objects.');
        LibraryAssert.AreEqual('BusinessCentralError', ReadText(Token.AsObject(), 'code'), 'Stable processing error code.');
        LibraryAssert.AreNotEqual('', ReadText(Token.AsObject(), 'message'), 'Actual processing failure must be visible.');
        LibraryAssert.IsTrue(ReadText(Token.AsObject(), 'nextStep').Contains('Incoming.Document.Process'), 'Processing failure must offer a retry route.');
        LibraryAssert.AreNotEqual('', ReadText(DataObject, 'incomingDocumentStatus'), 'Return the incoming document status.');
        LibraryAssert.AreEqual(IncomingDocument."Document No." <> '', ReadDataBool(TempArgument, 'processed'), 'AC02 processed tracks a created document no.');
        if DataObject.Contains('createdDocument') then
            LibraryAssert.AreNotEqual('', IncomingDocument."Document No.", 'AC02 createdDocument matches a document no.');
    end;

    [Test]
    procedure AC03_UnknownType_RefusesBeforeWrite_SessionStaysOpen()
    var
        IncomingDocument: Record "Incoming Document";
        Session: Record "Storage Upload Session ori";
        TempArgument: Record "Message Argument ori" temporary;
        CommitReq: JsonObject;
        UploadId: Text;
        UploadGuid: Guid;
        BeforeCount: Integer;
    begin
        // [SCENARIO] AC03: unknown dataExchangeType is refused before any write; the session stays Open.
        Initialize();
        BeforeCount := IncomingDocument.Count();
        BeginAndAppend(UploadId, 'phase2-ac03.csv', 'vendor,amount');

        CommitReq.Add('uploadId', UploadId);
        CommitReq.Add('target', 'IncomingDocument');
        CommitReq.Add('description', 'BIFT-P2-AC03');
        CommitReq.Add('dataExchangeType', 'NO-SUCH-TYPE');
        ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"Storage.Upload.CommitToRecord", CommitReq);

        LibraryAssert.AreEqual('Error', ReadText(TempArgument.GetResponseJson(), 'status'), 'AC03 status');
        LibraryAssert.AreEqual('RecordNotFound', ReadText(TempArgument.GetResponseJson(), 'code'), 'AC03 code');
        LibraryAssert.AreEqual('dataExchangeType', ReadText(TempArgument.GetResponseJson(), 'parameter'), 'AC03 parameter');
        LibraryAssert.AreEqual(BeforeCount, IncomingDocument.Count(), 'AC03 creates no incoming document.');
        Evaluate(UploadGuid, UploadId);
        Session.Get(UploadGuid);
        LibraryAssert.AreEqual(Session.Status::Open, Session.Status, 'AC03 session stays Open.');
    end;

    [Test]
    procedure AC04_CreateLinked_SetsTypeOnIncomingDocument()
    var
        IncomingDocument: Record "Incoming Document";
        Link: Record "Storage Attachment Link ori";
        TempArgument: Record "Message Argument ori" temporary;
        LinkReq: JsonObject;
        TypeCode: Code[20];
        UploadId: Text;
        Path: Text;
        EntryNo: Integer;
    begin
        // [SCENARIO] AC04: CreateLinked with dataExchangeType sets the type on a linked incoming document.
        Initialize();
        TypeCode := SeedImportType();
        BeginUpload('phase2-ac04.csv', UploadId, Path);
        AppendChunk(UploadId, 1, 'vendor,amount');
        CommitUpload(TempArgument, UploadId);

        Clear(TempArgument);
        LinkReq.Add('storageCode', MockCodeTok);
        LinkReq.Add('path', Path);
        LinkReq.Add('fileName', 'phase2-ac04.csv');
        LinkReq.Add('description', 'BIFT-P2-AC04');
        LinkReq.Add('dataExchangeType', TypeCode);
        ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"Storage.Attachment.CreateLinked", LinkReq);

        LibraryAssert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'AC04 status');
        EntryNo := ReadDataInt(TempArgument, 'incomingDocumentEntryNo');
        IncomingDocument.Get(EntryNo);
        LibraryAssert.AreEqual(TypeCode, IncomingDocument."Data Exchange Type", 'AC04 stored type.');
        FilterIncomingLink(Link, EntryNo);
        LibraryAssert.AreEqual(1, Link.Count(), 'AC04 keeps the storage link.');
        LibraryAssert.AreEqual(false, ReadDataBool(TempArgument, 'processed'), 'AC04 does not process unless asked.');
        AssertLinkedContentServed(EntryNo, 'vendor,amount');
    end;

    [Test]
    procedure AC04_CreateLinked_ProcessTrue_KeepsDocumentAndLink()
    var
        IncomingDocument: Record "Incoming Document";
        Link: Record "Storage Attachment Link ori";
        TempArgument: Record "Message Argument ori" temporary;
        ResponseJson: JsonObject;
        DataObject: JsonObject;
        ProcessErrors: JsonArray;
        Token: JsonToken;
        LinkReq: JsonObject;
        TypeCode: Code[20];
        UploadId: Text;
        Path: Text;
        EntryNo: Integer;
    begin
        // [SCENARIO] AC04: CreateLinked with type and process keeps the incoming document and the storage link.
        Initialize();
        TypeCode := SeedImportType();
        BeginUpload('phase2-ac04-process.csv', UploadId, Path);
        AppendChunk(UploadId, 1, 'vendor,amount');
        CommitUpload(TempArgument, UploadId);

        Clear(TempArgument);
        LinkReq.Add('storageCode', MockCodeTok);
        LinkReq.Add('path', Path);
        LinkReq.Add('fileName', 'phase2-ac04-process.csv');
        LinkReq.Add('description', 'BIFT-P2-AC04P');
        LinkReq.Add('dataExchangeType', TypeCode);
        LinkReq.Add('process', true);
        ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"Storage.Attachment.CreateLinked", LinkReq);

        ResponseJson := TempArgument.GetResponseJson();
        LibraryAssert.AreEqual('Success', ReadText(ResponseJson, 'status'), 'AC04 process status stays Success.');
        EntryNo := ReadDataInt(TempArgument, 'incomingDocumentEntryNo');
        LibraryAssert.IsTrue(IncomingDocument.Get(EntryNo), 'AC04 process keeps the incoming document.');
        LibraryAssert.AreEqual(TypeCode, IncomingDocument."Data Exchange Type", 'AC04 process keeps the type.');
        FilterIncomingLink(Link, EntryNo);
        LibraryAssert.AreEqual(1, Link.Count(), 'AC04 process keeps the storage link.');
        AssertLinkedContentServed(EntryNo, 'vendor,amount');
        DataObject := ReadData(ResponseJson);
        LibraryAssert.IsTrue(DataObject.Get('processErrors', Token), 'AC04 process returns processErrors.');
        ProcessErrors := Token.AsArray();
        LibraryAssert.IsTrue(
            DataObject.Contains('createdDocument') or (ProcessErrors.Count() > 0),
            'AC04 process returns a created document or base-app process errors.');
    end;

    /// <summary>Proves linked bytes reach the base CSV reader and mapper in both supported languages.</summary>
    [Test]
    procedure Scenario_AC04_LinkedCsv_ProcessReadsAndMapsExactContent()
    begin
        // Story #23, AC04 | Time: no date dependency | Risk: base-app CSV import path
        AssertIncomingCsvProcessing(1033, true);
        AssertIncomingCsvProcessing(1039, true);
    end;

    /// <summary>Proves the standard unlinked attachment processing path still maps local bytes.</summary>
    [Test]
    procedure Scenario_AC04_LocalCsv_ProcessKeepsStandardContentPath()
    begin
        // Story #23, AC04 | Time: no date dependency | Risk: unlinked attachment regression
        AssertIncomingCsvProcessing(1033, false);
        AssertIncomingCsvProcessing(1039, false);
    end;

    local procedure AssertIncomingCsvProcessing(LanguageId: Integer; Linked: Boolean)
    var
        IncomingDocument: Record "Incoming Document";
        IncomingAttachment: Record "Incoming Document Attachment";
        ExchangeType: Record "Data Exchange Type";
        DataExch: Record "Data Exch.";
        Target: Record "DataExch Test Target ori";
        Link: Record "Storage Attachment Link ori";
        TempArgument: Record "Message Argument ori" temporary;
        Fixture: Codeunit "DataExch Fixture ori";
        MockState: Codeunit "Storage Mock State";
        RequestJson: JsonObject;
        DefinitionCode: Code[20];
        UploadId: Text;
        Path: Text;
        ExpectedBase64: Text;
        FileName: Text;
        EntryNo: Integer;
        SavedLanguage: Integer;
    begin
        // [GIVEN] An isolated CSV definition maps both rows through the real base-app CSV reader.
        Initialize();
        DefinitionCode := Fixture.CreateImportDefinition(1);
        ExchangeType.Init();
        ExchangeType.Code := DefinitionCode;
        ExchangeType."Data Exch. Def. Code" := DefinitionCode;
        ExchangeType.Insert();
        FileName := 'phase2-reader-' + LowerCase(Format(CreateGuid(), 0, 4)) + '.csv';
        BeginUpload(FileName, UploadId, Path);
        AppendChunk(UploadId, 1, Fixture.TwoLineCsv(true));
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);

        // [WHEN] The public upload/link path asks the built-in incoming-document processor to run.
        if Linked then begin
            CommitUpload(TempArgument, UploadId);
            ExpectedBase64 := MockState.GetFileContent(Path);
            RequestJson.Add('storageCode', MockCodeTok);
            RequestJson.Add('path', Path);
            RequestJson.Add('fileName', FileName);
            RequestJson.Add('dataExchangeType', DefinitionCode);
            RequestJson.Add('process', true);
            ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"Storage.Attachment.CreateLinked", RequestJson);
        end else
            ExecuteCommit(TempArgument, UploadId, DefinitionCode, true, 'BIFT-P2-reader-local');
        GlobalLanguage(SavedLanguage);

        // [THEN] Prove the bytes reached the reader and mapper, rather than accepting any processing error.
        LibraryAssert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'Incoming creation must succeed.');
        EntryNo := ReadDataInt(TempArgument, 'incomingDocumentEntryNo');
        IncomingDocument.Get(EntryNo);
        DataExch.SetRange("Incoming Entry No.", EntryNo);
        LibraryAssert.IsTrue(DataExch.FindFirst(), 'The real data-exchange runner must create a parsed entry.');
        LibraryAssert.AreEqual(2, Fixture.TargetCount(DataExch."Entry No."), 'The real mapper must receive both CSV rows.');
        Target.SetRange("Data Exch. No.", DataExch."Entry No.");
        Target.SetRange(Code, 'A1');
        Target.FindFirst();
        LibraryAssert.AreEqual('Alpha', Target.Name, 'Exact first-row text reaches mapping.');
        LibraryAssert.AreEqual(10.5, Target.Amount, 'Exact decimal reaches mapping in both languages.');
        LibraryAssert.IsTrue(IncomingDocument.GetMainAttachment(IncomingAttachment), 'Main attachment remains.');
        IncomingAttachment.CalcFields(Content);
        if Linked then begin
            LibraryAssert.IsFalse(IncomingAttachment.Content.HasValue(), 'Processing must not restore or persist the offloaded BLOB.');
            LibraryAssert.IsTrue(Link.Get(Database::"Incoming Document Attachment", IncomingAttachment.SystemId), 'The storage link remains.');
            LibraryAssert.AreEqual(ExpectedBase64, MockState.GetFileContent(Path), 'Processing must leave the stored bytes unchanged.');
        end else begin
            LibraryAssert.IsTrue(IncomingAttachment.Content.HasValue(), 'Unlinked content stays local.');
            LibraryAssert.IsFalse(Link.Get(Database::"Incoming Document Attachment", IncomingAttachment.SystemId), 'Unlinked processing creates no storage link.');
        end;
    end;

    /// <summary>Creates an unposted invoice through standard intermediate mapping from a linked CSV in both languages.</summary>
    [Test]
    [HandlerFunctions('ProcessingMessageHandler')]
    procedure Scenario_AC06_LinkedCsv_CreatesPurchaseInvoice()
    begin
        // Story #23, AC06 | Time: WorkDate() for owned exchange rate and unposted invoice | Risk: base-app purchase mapping
        AssertPurchaseInvoiceProcessing(1033);
        AssertPurchaseInvoiceProcessing(1039);
    end;

    local procedure AssertPurchaseInvoiceProcessing(LanguageId: Integer)
    var
        NoSeries: Record "No. Series";
        NoSeriesLine: Record "No. Series Line";
        PurchasesSetup: Record "Purchases & Payables Setup";
        Vendor: Record Vendor;
        Currency: Record Currency;
        CurrencyRate: Record "Currency Exchange Rate";
        GeneralBusinessGroup: Record "Gen. Business Posting Group";
        VendorPostingGroup: Record "Vendor Posting Group";
        VatBusinessGroup: Record "VAT Business Posting Group";
        PaymentTerms: Record "Payment Terms";
        PurchaseHeader: Record "Purchase Header";
        IncomingDocument: Record "Incoming Document";
        ExchangeType: Record "Data Exchange Type";
        ColumnDefinition: Record "Data Exch. Column Def";
        Mapping: Record "Data Exch. Mapping";
        FieldMapping: Record "Data Exch. Field Mapping";
        TempArgument: Record "Message Argument ori" temporary;
        Fixture: Codeunit "DataExch Fixture ori";
        RequestJson: JsonObject;
        CreatedDocument: JsonObject;
        DataObject: JsonObject;
        Token: JsonToken;
        DefinitionCode: Code[20];
        UploadId: Text;
        Path: Text;
        FileName: Text;
        Csv: Text;
        EntryNo: Integer;
        SavedLanguage: Integer;
    begin
        // [GIVEN] Self-created vendor and a standard CSV-to-purchase-header intermediate mapping.
        Initialize();
        // The standard mapper needs an available invoice series, independent of company demo setup.
        NoSeries.Code := CopyStr(NewFixtureCode(), 1, MaxStrLen(NoSeries.Code));
        NoSeries."Default Nos." := true;
        NoSeries.Insert(true);
        NoSeriesLine."Series Code" := NoSeries.Code;
        NoSeriesLine."Line No." := 10000;
        NoSeriesLine."Starting No." := CopyStr(NoSeries.Code, 1, 12) + '000001';
        NoSeriesLine."Ending No." := CopyStr(NoSeries.Code, 1, 12) + '999999';
        NoSeriesLine."Increment-by No." := 1;
        NoSeriesLine.Insert(true);
        PurchasesSetup.Get();
        PurchasesSetup."Invoice Nos." := NoSeries.Code;
        PurchasesSetup.Modify(true);
        GeneralBusinessGroup.Code := NewFixtureCode();
        GeneralBusinessGroup.Insert();
        VendorPostingGroup.Code := NewFixtureCode();
        VendorPostingGroup.Insert();
        VatBusinessGroup.Code := NewFixtureCode();
        VatBusinessGroup.Insert();
        // Localized Base Applications (for example ES) refuse a purchase document for a vendor without payment terms.
        PaymentTerms.Code := CopyStr(NewFixtureCode(), 1, MaxStrLen(PaymentTerms.Code));
        Evaluate(PaymentTerms."Due Date Calculation", '<0D>');
        PaymentTerms.Insert();
        Currency.Code := CopyStr(NewFixtureCode(), 1, MaxStrLen(Currency.Code));
        Currency."Amount Rounding Precision" := 0.01;
        Currency."Unit-Amount Rounding Precision" := 0.00001;
        Currency."Invoice Rounding Precision" := 0.01;
        Currency.Insert(true);
        CurrencyRate."Currency Code" := Currency.Code;
        CurrencyRate."Starting Date" := WorkDate();
        CurrencyRate."Exchange Rate Amount" := 1;
        CurrencyRate."Relational Exch. Rate Amount" := 1;
        CurrencyRate."Adjustment Exch. Rate Amount" := 1;
        CurrencyRate."Relational Adjmt Exch Rate Amt" := 1;
        CurrencyRate.Insert(true);
        Vendor.Init();
        Vendor."No." := NewFixtureCode();
        Vendor.Name := 'BIFT-P2 owned invoice vendor';
        Vendor."Gen. Bus. Posting Group" := GeneralBusinessGroup.Code;
        Vendor."Vendor Posting Group" := VendorPostingGroup.Code;
        Vendor."VAT Bus. Posting Group" := VatBusinessGroup.Code;
        Vendor."Payment Terms Code" := PaymentTerms.Code;
        Vendor.Insert(true);
        DefinitionCode := Fixture.CreateImportDefinition(0);
        ColumnDefinition.Get(DefinitionCode, 'LINES', 3);
        ColumnDefinition."Data Type" := ColumnDefinition."Data Type"::Text;
        ColumnDefinition.Modify();
        Mapping.SetRange("Data Exch. Def Code", DefinitionCode);
        Mapping.DeleteAll();
        FieldMapping.SetRange("Data Exch. Def Code", DefinitionCode);
        FieldMapping.DeleteAll();
        Mapping.Init();
        Mapping."Data Exch. Def Code" := DefinitionCode;
        Mapping."Data Exch. Line Def Code" := 'LINES';
        Mapping."Table ID" := Database::"Intermediate Data Import";
        Mapping."Use as Intermediate Table" := true;
        Mapping."Mapping Codeunit" := Codeunit::"Map DataExch To Intermediate";
        Mapping."Post-Mapping Codeunit" := Codeunit::"Map Incoming Doc to Purch Doc";
        Mapping.Insert();
        AddPurchaseFieldMapping(DefinitionCode, 1, PurchaseHeader.FieldNo("Document Type"));
        AddPurchaseFieldMapping(DefinitionCode, 2, PurchaseHeader.FieldNo("Buy-from Vendor No."));
        AddPurchaseFieldMapping(DefinitionCode, 3, PurchaseHeader.FieldNo("Currency Code"));
        ExchangeType.Init();
        ExchangeType.Code := DefinitionCode;
        ExchangeType."Data Exch. Def. Code" := DefinitionCode;
        ExchangeType.Insert();
        FileName := 'phase2-invoice-' + LowerCase(Format(CreateGuid(), 0, 4)) + '.csv';
        Csv := Format(PurchaseHeader."Document Type"::Invoice.AsInteger(), 0, 9) + ',' + Vendor."No." + ',' + Currency.Code;
        BeginUpload(FileName, UploadId, Path);
        AppendChunk(UploadId, 1, Csv);
        CommitUpload(TempArgument, UploadId);
        RequestJson.Add('storageCode', MockCodeTok);
        RequestJson.Add('path', Path);
        RequestJson.Add('fileName', FileName);
        RequestJson.Add('dataExchangeType', DefinitionCode);
        RequestJson.Add('process', true);

        // [WHEN] The real message runs the built-in incoming-document processing chain.
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"Storage.Attachment.CreateLinked", RequestJson);
        GlobalLanguage(SavedLanguage);

        // [THEN] Read the actual unposted invoice; response identifiers must identify that invoice.
        LibraryAssert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'Creation remains Success.');
        EntryNo := ReadDataInt(TempArgument, 'incomingDocumentEntryNo');
        IncomingDocument.Get(EntryNo);
        DataObject := ReadData(TempArgument.GetResponseJson());
        LibraryAssert.IsTrue(ReadDataBool(TempArgument, 'processed'), 'Standard mapping must create the purchase invoice. ' + Format(DataObject.GetArray('processErrors')));
        DataObject := ReadData(TempArgument.GetResponseJson());
        LibraryAssert.IsTrue(DataObject.Get('createdDocument', Token), 'Return the created invoice.');
        CreatedDocument := Token.AsObject();
        PurchaseHeader.Get(PurchaseHeader."Document Type"::Invoice, ReadText(CreatedDocument, 'no'));
        LibraryAssert.AreEqual(Vendor."No.", PurchaseHeader."Buy-from Vendor No.", 'The self-created vendor is used.');
        LibraryAssert.AreEqual(Currency.Code, PurchaseHeader."Currency Code", 'The self-created currency and rate are used.');
        LibraryAssert.AreEqual(EntryNo, PurchaseHeader."Incoming Document Entry No.", 'Invoice links to the incoming document.');
        LibraryAssert.AreEqual(Format(PurchaseHeader.SystemId, 0, 4), ReadText(CreatedDocument, 'systemId'), 'Response identifies the actual purchase invoice.');
    end;

    local procedure AddPurchaseFieldMapping(DefinitionCode: Code[20]; ColumnNo: Integer; TargetFieldId: Integer)
    var
        FieldMapping: Record "Data Exch. Field Mapping";
    begin
        FieldMapping.Init();
        FieldMapping."Data Exch. Def Code" := DefinitionCode;
        FieldMapping."Data Exch. Line Def Code" := 'LINES';
        FieldMapping."Table ID" := Database::"Intermediate Data Import";
        FieldMapping."Column No." := ColumnNo;
        FieldMapping."Target Table ID" := Database::"Purchase Header";
        FieldMapping."Target Field ID" := TargetFieldId;
        FieldMapping.Insert();
    end;

    /// <summary>Handles the standard base-app document-created notification during native processing.</summary>
    [MessageHandler]
    procedure ProcessingMessageHandler(Message: Text[1024])
    begin
    end;

    [Test]
    procedure AC05_TypeSet_ExportDefinition_IsRefused()
    var
        Definition: Record "Data Exch. Def";
        ExchangeType: Record "Data Exchange Type";
        TempArgument: Record "Message Argument ori" temporary;
        RequestJson: JsonObject;
        TypeCode: Code[20];
        ErrorText: Text;
    begin
        // [SCENARIO] AC05: DataExchange.Type.Set with an export definition is refused and inserts no type.
        Initialize();
        TypeCode := NewFixtureCode();
        SeedDefinition(Definition, Definition.Type::"Generic Export");
        RequestJson.Add('code', TypeCode);
        RequestJson.Add('dataExchDefCode', Definition.Code);
        ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"DataExchange.Type.Set", RequestJson);

        LibraryAssert.AreEqual('Error', ReadText(TempArgument.GetResponseJson(), 'status'), 'AC05 status');
        ErrorText := ReadText(TempArgument.GetResponseJson(), 'error');
        LibraryAssert.IsTrue(ErrorText.Contains('import') or ErrorText.Contains('accepted'), 'AC05 names the import restriction.');
        ExchangeType.SetRange(Code, TypeCode);
        LibraryAssert.IsTrue(ExchangeType.IsEmpty(), 'AC05 inserts no type.');
    end;

    [Test]
    procedure AC07_DataRecordsSet_BlocksIncomingTypeField_AndTypeTable()
    var
        IncomingDocument: Record "Incoming Document";
        TempArgument: Record "Message Argument ori" temporary;
        SetRequest: JsonObject;
        RecordObject: JsonObject;
        PrimaryKey: JsonObject;
        Fields: JsonObject;
        DataArray: JsonArray;
        ErrorText: Text;
        EntryNo: Integer;
        TypeCode: Code[20];
    begin
        // [SCENARIO] AC07: Data.Records.Set cannot write Incoming Document Data Exchange Type or Data Exchange Type rows.
        Initialize();
        TypeCode := SeedImportType();
        EntryNo := IncomingDocument.CreateIncomingDocument('BIFT-P2-AC07', '');
        LibraryAssert.IsTrue(TempArgument.IsTableWriteRestrictedForDataRecords(Database::"Data Exchange Type", false), 'Type table writes are restricted.');

        Fields.Add('Description', 'hack');
        RecordObject.Add('fields', Fields);
        DataArray.Add(RecordObject);
        SetRequest.Add('tableName', 'Data Exchange Type');
        SetRequest.Add('data', DataArray);
        ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"Data.Records.Set", SetRequest);
        ErrorText := ReadText(TempArgument.GetResponseJson(), 'error');
        LibraryAssert.AreEqual('Error', ReadText(TempArgument.GetResponseJson(), 'status'), 'AC07 type table status');
        LibraryAssert.IsTrue(ErrorText.Contains('cannot be written'), 'AC07 type table text');
        LibraryAssert.IsTrue(ErrorText.Contains(TypeSetHintTok), 'AC07 names Type.Set.');

        Clear(TempArgument);
        Clear(SetRequest);
        Clear(RecordObject);
        Clear(Fields);
        Clear(DataArray);
        PrimaryKey.Add('EntryNo', EntryNo);
        Fields.Add('DataExchangeType', TypeCode);
        RecordObject.Add('primaryKey', PrimaryKey);
        RecordObject.Add('fields', Fields);
        DataArray.Add(RecordObject);
        SetRequest.Add('tableName', 'Incoming Document');
        SetRequest.Add('data', DataArray);
        ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"Data.Records.Set", SetRequest);
        ErrorText := ReadText(TempArgument.GetResponseJson(), 'error');
        LibraryAssert.AreEqual('Error', ReadText(TempArgument.GetResponseJson(), 'status'), 'AC07 field status');
        LibraryAssert.IsTrue(ErrorText.Contains('cannot be written'), 'AC07 field text');
        LibraryAssert.IsTrue(
            ReadText(TempArgument.GetResponseJson(), 'nextStep').Contains('Storage.Upload.CommitToRecord') or
            ErrorText.Contains('Storage.Upload.CommitToRecord'),
            'AC07 names CommitToRecord.');
        IncomingDocument.Get(EntryNo);
        LibraryAssert.AreEqual('', IncomingDocument."Data Exchange Type", 'AC07 leaves the field empty.');
    end;

    local procedure AssertLinkedContentServed(EntryNo: Integer; Expected: Text)
    var
        Attachment: Record "Incoming Document Attachment";
        ContentBlob: Codeunit System.Utilities."Temp Blob";
        ContentInStream: InStream;
        ReadBack: Text;
    begin
        Attachment.ReadIsolation := IsolationLevel::ReadCommitted;
        Attachment.SetRange("Incoming Document Entry No.", EntryNo);
        LibraryAssert.AreEqual(1, Attachment.Count(), 'AC04 has one incoming attachment.');
        Attachment.FindFirst();
        LibraryAssert.IsFalse(Attachment.Content.HasValue(), 'AC04 clears local content so the read uses the storage link.');
        LibraryAssert.IsTrue(Attachment.GetContent(ContentBlob), 'AC04 GetContent serves the linked file.');
        ContentBlob.CreateInStream(ContentInStream);
        ContentInStream.ReadText(ReadBack);
        LibraryAssert.AreEqual(Expected, ReadBack, 'AC04 served bytes match the stored file.');
    end;

    local procedure FilterIncomingLink(var Link: Record "Storage Attachment Link ori"; EntryNo: Integer)
    var
        Attachment: Record "Incoming Document Attachment";
    begin
        Attachment.ReadIsolation := IsolationLevel::ReadCommitted;
        Link.ReadIsolation := IsolationLevel::ReadCommitted;
        Attachment.SetRange("Incoming Document Entry No.", EntryNo);
        LibraryAssert.IsTrue(Attachment.FindFirst(), 'The fixture owns an incoming attachment.');
        Link.SetRange("Inc. Doc. Entry No.", EntryNo);
        Link.SetRange("Table ID", Database::"Incoming Document Attachment");
        Link.SetRange("Record System Id", Attachment.SystemId);
    end;

    /// <summary>Unknown vendors refuse before writes, preserve the source and allow a corrected upload retry.</summary>
    [Test]
    procedure Vendor362_UnknownAndRetry()
    begin
        AssertVendorRefusal362(true, false);
        AssertVendorRefusal362(false, false);
    end;

    /// <summary>Supplying an existing incoming document never bypasses vendor validation.</summary>
    [Test]
    procedure Vendor362_ExistingDocumentUnchanged()
    begin
        AssertVendorRefusal362(true, true);
        AssertVendorRefusal362(false, true);
    end;

    local procedure AssertVendorRefusal362(Linked: Boolean; Existing: Boolean)
    var
        Vendor: Record Vendor;
        IncomingDocument: Record "Incoming Document";
        Attachment: Record "Incoming Document Attachment";
        Link: Record "Storage Attachment Link ori";
        Session: Record "Storage Upload Session ori";
        Chunk: Record "Storage Upload Chunk ori";
        TempArgument: Record "Message Argument ori" temporary;
        MockState: Codeunit "Storage Mock State";
        RequestJson: JsonObject;
        MessageType: Enum "Message Type ori";
        UploadId: Text;
        Path: Text;
        BeforeDocuments: Integer;
        BeforeAttachments: Integer;
        BeforeLinks: Integer;
        EntryNo: Integer;
        UploadGuid: Guid;
        OriginalVendorNo: Code[20];
    begin
        Initialize();
        Vendor."No." := NewFixtureCode();
        Vendor.Insert(false);
        OriginalVendorNo := Vendor."No.";
        PrepareVendorRequest362(Linked, RequestJson, MessageType, UploadId, Path);
        if Existing then begin
            EntryNo := IncomingDocument.CreateIncomingDocument('X362 unchanged', '');
            RequestJson.Add('incomingDocumentEntryNo', EntryNo);
            IncomingDocument.Get(EntryNo);
            IncomingDocument."Vendor No." := Vendor."No.";
            IncomingDocument.Modify(false);
        end;
        BeforeDocuments := IncomingDocument.Count();
        BeforeAttachments := Attachment.Count();
        BeforeLinks := Link.Count();
        RequestJson.Add('vendorNo', 'X362-NOT-FOUND');
        LibraryAssert.IsFalse(Vendor.Get('X362-NOT-FOUND'), 'The refused vendor does not exist.');
        ExecuteTypeWithRequest(TempArgument, MessageType, RequestJson);
        AssertVendorError362(TempArgument.GetResponseJson(), 'RecordNotFound', 'X362-NOT-FOUND');
        LibraryAssert.AreEqual(BeforeDocuments, IncomingDocument.Count(), 'Refusal creates no document.');
        LibraryAssert.AreEqual(BeforeAttachments, Attachment.Count(), 'Refusal creates no attachment.');
        LibraryAssert.AreEqual(BeforeLinks, Link.Count(), 'Refusal creates no link.');
        LibraryAssert.AreEqual(0, MockState.GetWriteCalls(), 'Refusal writes no stored file.');
        if Linked then
            LibraryAssert.AreEqual('eDM2MiBjb250ZW50', MockState.GetFileContent(Path), 'Stored bytes are untouched.')
        else begin
            Evaluate(UploadGuid, UploadId);
            Session.Get(UploadGuid);
            LibraryAssert.AreEqual(Session.Status::Open, Session.Status, 'Refused upload stays Open.');
            Chunk.SetRange("Upload Id", UploadGuid);
            LibraryAssert.AreEqual(1, Chunk.Count(), 'Refused upload keeps its chunk.');
        end;
        if Existing then begin
            IncomingDocument.Get(EntryNo);
            LibraryAssert.AreEqual('X362 unchanged', IncomingDocument.Description, 'Existing description is unchanged.');
            LibraryAssert.AreEqual(OriginalVendorNo, IncomingDocument."Vendor No.", 'Existing vendor is unchanged.');
        end;
        Vendor.Get(OriginalVendorNo);
        Vendor.Delete(false);
        Vendor.Init();
        Vendor."No." := NewFixtureCode();
        Vendor.Blocked := Vendor.Blocked::All;
        Vendor.Insert(false);
        RequestJson.Replace('vendorNo', Vendor."No.");
        ExecuteTypeWithRequest(TempArgument, MessageType, RequestJson);
        LibraryAssert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'Corrected request accepts even a blocked vendor.');
        EntryNo := ReadDataInt(TempArgument, 'incomingDocumentEntryNo');
        IncomingDocument.Get(EntryNo);
        LibraryAssert.AreEqual(Vendor."No.", IncomingDocument."Vendor No.", 'Existing vendor is stored.');
        IncomingDocument.Delete(true);
        Vendor.Delete(false);
    end;

    /// <summary>Empty, omitted, exact-length, overlength and combined invalid inputs follow the shared contract.</summary>
    [Test]
    procedure Vendor362_BoundariesAndCombined()
    begin
        AssertVendorInputs362(true);
        AssertVendorInputs362(false);
    end;

    local procedure AssertVendorInputs362(Linked: Boolean)
    var
        Vendor: Record Vendor;
        IncomingDocument: Record "Incoming Document";
        TempArgument: Record "Message Argument ori" temporary;
        RequestJson: JsonObject;
        MessageType: Enum "Message Type ori";
        UploadId: Text;
        Path: Text;
        EntryNo: Integer;
        Index: Integer;
    begin
        for Index := 1 to 4 do begin
            Initialize();
            PrepareVendorRequest362(Linked, RequestJson, MessageType, UploadId, Path);
            case Index of
                2:
                    RequestJson.Add('vendorNo', '');
                3:
                    begin
                        Vendor."No." := NewFixtureCode();
                        LibraryAssert.AreEqual(20, StrLen(Vendor."No."), 'Test the exact maximum length.');
                        Vendor.Insert(false);
                        RequestJson.Add('vendorNo', Vendor."No.");
                    end;
                4:
                    RequestJson.Add('vendorNo', 'X12345678901234567890');
            end;
            ExecuteTypeWithRequest(TempArgument, MessageType, RequestJson);
            if Index = 4 then
                AssertVendorError362(TempArgument.GetResponseJson(), 'InvalidParameterFormat', 'X12345678901234567890')
            else begin
                LibraryAssert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'Omitted, empty and boundary-length existing vendor succeed.');
                EntryNo := ReadDataInt(TempArgument, 'incomingDocumentEntryNo');
                IncomingDocument.Get(EntryNo);
                if Index = 3 then begin
                    LibraryAssert.AreEqual(Vendor."No.", IncomingDocument."Vendor No.", 'Boundary-length vendor is stored.');
                    Vendor.Delete(false);
                end else
                    LibraryAssert.AreEqual('', IncomingDocument."Vendor No.", 'Omitted or empty sets no vendor.');
                IncomingDocument.Delete(true);
            end;
        end;
        RequestJson.Replace('vendorNo', 'X362-NOT-FOUND');
        RequestJson.Add('dataExchangeType', 'X362-NOT-FOUND');
        ExecuteTypeWithRequest(TempArgument, MessageType, RequestJson);
        LibraryAssert.AreEqual('MultipleErrors', ReadText(TempArgument.GetResponseJson(), 'code'), 'Vendor and type errors are collected together.');
    end;

    local procedure PrepareVendorRequest362(Linked: Boolean; var RequestJson: JsonObject; var MessageType: Enum "Message Type ori"; var UploadId: Text; var Path: Text)
    var
        MockState: Codeunit "Storage Mock State";
    begin
        Clear(RequestJson);
        RequestJson.Add('description', 'X362 vendor validation');
        if Linked then begin
            Path := 'X362.txt';
            MockState.PutFile(Path, 'eDM2MiBjb250ZW50');
            RequestJson.Add('storageCode', MockCodeTok);
            RequestJson.Add('path', Path);
            RequestJson.Add('fileName', 'X362.txt');
            MessageType := MessageType::"Storage.Attachment.CreateLinked";
        end else begin
            BeginUpload('X362.txt', UploadId, Path);
            AppendChunk(UploadId, 1, 'x362 content');
            RequestJson.Add('uploadId', UploadId);
            RequestJson.Add('target', 'IncomingDocument');
            MessageType := MessageType::"Storage.Upload.CommitToRecord";
        end;
    end;

    local procedure AssertVendorError362(Response: JsonObject; ExpectedCode: Text; Received: Text)
    begin
        LibraryAssert.AreEqual('Error', ReadText(Response, 'status'), 'Vendor refusal status.');
        LibraryAssert.AreEqual(ExpectedCode, ReadText(Response, 'code'), 'Vendor refusal code.');
        LibraryAssert.AreEqual('vendorNo', ReadText(Response, 'parameter'), 'Vendor refusal parameter.');
        LibraryAssert.AreEqual(Received, ReadText(Response, 'received'), 'Vendor refusal preserves the received value.');
        LibraryAssert.AreNotEqual('', ReadText(Response, 'nextStep'), 'Vendor refusal has a next step.');
    end;

    /// <summary>DocumentAttachment ignores vendorNo, including a value that is invalid for IncomingDocument.</summary>
    [Test]
    procedure Vendor362_DocumentAttachmentIgnoresVendor()
    var
        Customer: Record Customer;
        Attachment: Record "Document Attachment";
        TempArgument: Record "Message Argument ori" temporary;
        RequestJson: JsonObject;
        UploadId: Text;
    begin
        Initialize();
        Customer."No." := NewFixtureCode();
        Customer.Insert(false);
        BeginAndAppend(UploadId, 'X362.txt', 'x362 content');
        RequestJson.Add('uploadId', UploadId);
        RequestJson.Add('target', 'DocumentAttachment');
        RequestJson.Add('tableId', Database::Customer);
        RequestJson.Add('no', Customer."No.");
        RequestJson.Add('vendorNo', 'X12345678901234567890');
        ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"Storage.Upload.CommitToRecord", RequestJson);
        LibraryAssert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'DocumentAttachment ignores vendorNo.');
        Attachment.SetRange("Table ID", Database::Customer);
        Attachment.SetRange("No.", Customer."No.");
        LibraryAssert.AreEqual(1, Attachment.Count(), 'DocumentAttachment is created.');
        Attachment.DeleteAll(true);
        Customer.Delete(false);
    end;

    local procedure Initialize()
    var
        StorageSetup: Record "Storage Setup ori";
        Session: Record "Storage Upload Session ori";
        MockState: Codeunit "Storage Mock State";
    begin
        MockState.Reset();
        Session.DeleteAll(true);
        StorageSetup.SetRange(Code, MockCodeTok);
        StorageSetup.DeleteAll();
        StorageSetup.Reset();
        StorageSetup.Init();
        StorageSetup."Code" := MockCodeTok;
        StorageSetup.Description := 'Mock storage connection';
        StorageSetup."Storage Type" := StorageSetup."Storage Type"::"Test Mock";
        StorageSetup.Enabled := true;
        StorageSetup.Insert();
    end;

    local procedure SeedImportType() TypeCode: Code[20]
    var
        Definition: Record "Data Exch. Def";
        ExchangeType: Record "Data Exchange Type";
        TempArgument: Record "Message Argument ori" temporary;
        RequestJson: JsonObject;
    begin
        SeedDefinition(Definition, Definition.Type::"Generic Import");
        TypeCode := Definition.Code;
        RequestJson.Add('code', TypeCode);
        RequestJson.Add('dataExchDefCode', Definition.Code);
        RequestJson.Add('description', 'Phase 2 test type');
        ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"DataExchange.Type.Set", RequestJson);
        LibraryAssert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'Type.Set must succeed for the fixture.');
        LibraryAssert.IsTrue(ExchangeType.Get(TypeCode), 'Fixture type exists.');
    end;

    local procedure SeedDefinition(var Definition: Record "Data Exch. Def"; DefinitionType: Enum "Data Exchange Definition Type")
    begin
        Definition.Init();
        Definition.Code := NewFixtureCode();
        Definition.Name := 'Phase 2 test';
        Definition.Type := DefinitionType;
        Definition."File Type" := Definition."File Type"::"Variable Text";
        Definition.Insert();
    end;

    local procedure NewFixtureCode(): Code[20]
    begin
        exit(CopyStr('P2' + DelChr(Format(CreateGuid(), 0, 4), '=', '-'), 1, 20));
    end;

    local procedure BeginAndAppend(var UploadId: Text; FileName: Text; Content: Text)
    var
        Path: Text;
    begin
        BeginUpload(FileName, UploadId, Path);
        AppendChunk(UploadId, 1, Content);
    end;

    local procedure BeginUpload(FileName: Text; var UploadId: Text; var Path: Text)
    var
        TempArgument: Record "Message Argument ori" temporary;
        BeginReq: JsonObject;
    begin
        BeginReq.Add('storageCode', MockCodeTok);
        BeginReq.Add('fileName', FileName);
        ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"Storage.Upload.Begin", BeginReq);
        LibraryAssert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'Begin should succeed.');
        UploadId := ReadDataText(TempArgument, 'uploadId');
        Path := ReadDataText(TempArgument, 'path');
    end;

    local procedure AppendChunk(UploadId: Text; SequenceNo: Integer; ContentText: Text)
    var
        TempArgument: Record "Message Argument ori" temporary;
        Base64Convert: Codeunit "Base64 Convert";
        AppendReq: JsonObject;
    begin
        AppendReq.Add('uploadId', UploadId);
        AppendReq.Add('sequence', SequenceNo);
        AppendReq.Add('contentBase64', Base64Convert.ToBase64(ContentText));
        ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"Storage.Upload.Append", AppendReq);
        LibraryAssert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'Append should succeed.');
    end;

    local procedure CommitUpload(var TempArgument: Record "Message Argument ori" temporary; UploadId: Text)
    var
        CommitReq: JsonObject;
        ResponseText: Text;
    begin
        Clear(TempArgument);
        CommitReq.Add('uploadId', UploadId);
        AddCountedConfirmation(CommitReq);
        ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"Storage.Upload.Commit", CommitReq);
        TempArgument.GetResponseJson().WriteTo(ResponseText);
        LibraryAssert.AreEqual('Success', ReadText(TempArgument.GetResponseJson(), 'status'), 'Commit should succeed. Response: ' + ResponseText);
    end;

    /// <summary>
    /// Foundation 28.0.11 and later requires an explicit counted confirmation (expectedCount = the one request subject) on the
    /// irreversible Storage.Upload.Commit. Older Foundation versions do not declare the parameter, so it is only sent when
    /// the installed Foundation declares it. The product's confirmation contract is not weakened.
    /// </summary>
    local procedure AddCountedConfirmation(var RequestJson: JsonObject)
    var
        FoundationInfo: ModuleInfo;
    begin
        if RequestJson.Contains('expectedCount') then
            exit;
        if not NavApp.GetModuleInfo('7505e808-6e52-4b96-a328-82573391297a', FoundationInfo) then
            exit;
        if FoundationInfo.AppVersion() < Version.Create(28, 0, 11, 0) then
            exit;
        RequestJson.Add('expectedCount', 1);
    end;

    local procedure ExecuteCommit(var TempArgument: Record "Message Argument ori" temporary; UploadId: Text; TypeCode: Code[20]; Process: Boolean; Description: Text)
    var
        CommitReq: JsonObject;
    begin
        Clear(TempArgument);
        CommitReq.Add('uploadId', UploadId);
        CommitReq.Add('target', 'IncomingDocument');
        CommitReq.Add('description', Description);
        CommitReq.Add('dataExchangeType', TypeCode);
        CommitReq.Add('process', Process);
        ExecuteTypeWithRequest(TempArgument, TempArgument."Type"::"Storage.Upload.CommitToRecord", CommitReq);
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

    local procedure ReadData(ResponseJson: JsonObject) DataObject: JsonObject
    var
        Token: JsonToken;
    begin
        if ResponseJson.Get('data', Token) then
            if Token.IsObject() then
                DataObject := Token.AsObject();
    end;

    local procedure ReadDataText(var TempArgument: Record "Message Argument ori" temporary; PropertyName: Text): Text
    var
        Token: JsonToken;
        DataObject: JsonObject;
    begin
        DataObject := ReadData(TempArgument.GetResponseJson());
        if DataObject.Get(PropertyName, Token) then
            if Token.IsValue() then
                exit(Token.AsValue().AsText());
        exit('');
    end;

    local procedure ReadDataInt(var TempArgument: Record "Message Argument ori" temporary; PropertyName: Text): Integer
    var
        Token: JsonToken;
        DataObject: JsonObject;
    begin
        DataObject := ReadData(TempArgument.GetResponseJson());
        if DataObject.Get(PropertyName, Token) then
            if Token.IsValue() then
                exit(Token.AsValue().AsInteger());
        exit(0);
    end;

    local procedure ReadDataBool(var TempArgument: Record "Message Argument ori" temporary; PropertyName: Text): Boolean
    var
        Token: JsonToken;
        DataObject: JsonObject;
    begin
        DataObject := ReadData(TempArgument.GetResponseJson());
        if DataObject.Get(PropertyName, Token) then
            if Token.IsValue() then
                exit(Token.AsValue().AsBoolean());
        exit(false);
    end;

    local procedure ReadText(JsonObj: JsonObject; PropertyName: Text): Text
    var
        Token: JsonToken;
    begin
        if not JsonObj.Get(PropertyName, Token) then
            exit('');
        if not Token.IsValue() then
            exit('');
        exit(Token.AsValue().AsText());
    end;
}
