namespace Origo.Bifrost.Attachments.Test;

using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.IO;
using System.TestLibraries.Utilities;

/// <summary>Issue 342: durable failure reports, transaction ownership, complete caller answers and partial results.</summary>
codeunit 96260 "DataExch Process342 Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Fixture: Codeunit "DataExch Fixture ori";
        LibraryAssert: Codeunit "Library Assert";
        Listener: Codeunit "Storage Event Listener301 ori";

    /// <summary>AC1: failure listener work survives mapping rollback and the same entry can be retried.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC01_FailedMappingSurvivesAndRetries()
    var
        Entry: Record "Data Exch.";
        Receipt: Record "Storage Event Receipt301 ori";
        Response: JsonObject;
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        EntryNo := ImportEntry(DefCode, 'ordinary.csv');
        StartListener(true);
        asserterror Process(EntryNo, '', true);
        LibraryAssert.ExpectedError('X342 mapping failed');
        Listener.AssertImport(1, 'Failed');
        LibraryAssert.AreEqual(1, Receipt.Count(), 'The failure listener row survives.');
        AssertUnprocessed(EntryNo);
        LibraryAssert.IsFalse(Fixture.ReadText(Listener.LastEventValues(), 'error').Contains('private'), 'No mapping text in event.');
        UnbindSubscription(Listener);
        Entry.Get(EntryNo);
        Entry."File Name" := 'retry.csv';
        Entry.Modify();
        Commit();
        StartListener(false);
        Response := Process(EntryNo, '', true);
        AssertSuccess(Response);
        Listener.AssertImport(1, 'Processed');
        Cleanup(DefCode, EntryNo);
    end;

    /// <summary>AC1/clarification 5: Data Handling Codeunit failure counts as started mapping.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC01_DataHandlingFailure()
    var
        Definition: Record "Data Exch. Def";
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        EntryNo := ImportEntry(DefCode, 'handling.csv');
        Definition.Get(DefCode);
        Definition."Data Handling Codeunit" := Codeunit::"DataExch Failure342 Map ori";
        Definition.Modify();
        Commit();
        StartListener(true);
        asserterror Process(EntryNo, '', true);
        LibraryAssert.ExpectedError('X342 mapping failed');
        Listener.AssertImport(1, 'Failed');
        AssertUnprocessed(EntryNo);
        Cleanup(DefCode, EntryNo);
    end;

    /// <summary>AC1/clarification 2: Omit Commit keeps the caller rollback and produces no durable Failed work.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC01_OmitCommitHasNoFailedWork()
    var
        Receipt: Record "Storage Event Receipt301 ori";
        Dispatcher: Codeunit "Dispatcher ori";
        Confirmation: Codeunit "Storage Test Confirmation ori";
        Request: JsonObject;
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        EntryNo := ImportEntry(DefCode, 'ordinary.csv');
        StartListener(true);
        Request.Add('entryNo', EntryNo);
        asserterror Confirmation.Dispatch(Dispatcher, "Message Type ori"::"DataExchange.Entry.Process", Request, 0, false);
        LibraryAssert.ExpectedError('X342 mapping failed');
        Listener.AssertNoImport();
        LibraryAssert.IsTrue(Receipt.IsEmpty(), 'No durable failure work with Omit Commit.');
        AssertUnprocessed(EntryNo);
        Cleanup(DefCode, EntryNo);
    end;

    /// <summary>AC1/clarification 2: an existing write transaction keeps its original rollback boundary.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC01_OpenTransactionHasNoFailedWork()
    var
        Receipt: Record "Storage Event Receipt301 ori";
        Worker: Codeunit "DataExch Tx342 Runner ori";
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        EntryNo := ImportEntry(DefCode, 'ordinary.csv');
        StartListener(true);
        BindSubscription(Worker);
        asserterror Process(EntryNo, '', true);
        LibraryAssert.ExpectedError('X342 mapping failed');
        UnbindSubscription(Worker);
        Worker.AssertStarted();
        Listener.AssertNoImport();
        LibraryAssert.IsTrue(Receipt.IsEmpty(), 'The enclosing write rolled back too.');
        AssertUnprocessed(EntryNo);
        Cleanup(DefCode, EntryNo);
    end;

    /// <summary>AC1: refusals before mapping runs have no event or listener work.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC01_RefusalsGiveNoEvent()
    var
        Mapping: Record "Data Exch. Mapping";
        Receipt: Record "Storage Event Receipt301 ori";
        Response: JsonObject;
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        EntryNo := ImportEntry(DefCode, 'retry.csv');
        StartListener(true);
        Response := Process(0, '', true);
        LibraryAssert.AreEqual('InvalidParameter', Fixture.ReadText(Response, 'code'), 'Invalid entry is refused.');
        Mapping.SetRange("Data Exch. Def Code", DefCode);
        Mapping.DeleteAll(true);
        Commit();
        Response := Process(EntryNo, '', true);
        LibraryAssert.AreEqual('Error', Fixture.ReadText(Response, 'status'), 'Missing mapping is refused.');
        Listener.AssertNoImport();
        LibraryAssert.IsTrue(Receipt.IsEmpty(), 'Refusals queue no listener work.');
        Cleanup(DefCode, EntryNo);
    end;

    /// <summary>AC1/clarification 1: failure of a Processed listener rolls back its work and leaves only Failed work.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC01_ProcessedListenerFailure()
    var
        Receipt: Record "Storage Event Receipt301 ori";
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        EntryNo := ImportEntry(DefCode, 'retry.csv');
        StartListener(true);
        Listener.SetProcessedFailure();
        asserterror Process(EntryNo, '', true);
        LibraryAssert.ExpectedError('X301 listener failure');
        Listener.AssertFailures(1);
        Listener.AssertImport(2, 'Failed');
        LibraryAssert.AreEqual(1, Receipt.Count(), 'Only the Failed listener work survives.');
        AssertUnprocessed(EntryNo);
        Cleanup(DefCode, EntryNo);
    end;

    /// <summary>AC2: both events and samples distinguish fresh, partial and completed entries.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC02_PartialAndCompletedEventsAndSamples()
    var
        EntryLink: Record "DataExch Entry Link ori";
        Response: JsonObject;
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        EntryNo := ImportEntry(DefCode, 'retry.csv');
        AddSecondLine(DefCode, EntryNo);
        Commit();
        AssertSample(EntryNo, 'Imported');
        StartListener(false);
        Response := Process(EntryNo, 'LINES', true);
        AssertSuccess(Response);
        LibraryAssert.AreEqual('LINES', Fixture.ReadText(Fixture.Data(Response), 'mappingLineDef'), 'Success echoes selected line.');
        Listener.AssertImport(1, 'PartlyProcessed');
        EntryLink.Get(EntryNo);
        LibraryAssert.IsFalse(EntryLink.Processed, 'Other mapped lines remain.');
        AssertSample(EntryNo, 'PartlyProcessed');
        Response := Process(EntryNo, 'XOTHER', true);
        AssertSuccess(Response);
        Listener.AssertImport(2, 'Processed');
        AssertSample(EntryNo, 'Processed');
        // Old entries can have completion rows without the entry marker being marked processed.
        EntryLink.Get(EntryNo);
        EntryLink.Processed := false;
        EntryLink.Modify();
        AssertSample(EntryNo, 'Processed');
        Cleanup(DefCode, EntryNo);
    end;

    /// <summary>AC2: processing all lines at once reports only Processed.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC02_AllLinesGiveProcessed()
    var
        Response: JsonObject;
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        EntryNo := ImportEntry(DefCode, 'retry.csv');
        AddSecondLine(DefCode, EntryNo);
        Commit();
        StartListener(false);
        Response := Process(EntryNo, '', true);
        AssertSuccess(Response);
        Listener.AssertImport(1, 'Processed');
        AssertSample(EntryNo, 'Processed');
        Cleanup(DefCode, EntryNo);
    end;

    /// <summary>AC3: the ordinary mapping error text matches the pre-change text; whole Queue JSON is compared through MCP.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC03_OrdinaryWholeAnswer()
    begin
        AssertWholeErrorAnswer('ordinary.csv');
    end;

    /// <summary>AC3: a real DB:RecordChanged conflict preserves its error text; whole Queue JSON is compared through MCP.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC03_RecordChangedWholeAnswer()
    begin
        AssertWholeErrorAnswer('conflict.csv');
    end;

    /// <summary>AC3: the known localized lock timeout retains its complete paragraph; MCP compares Retryable and recovery fields.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC03_LockWholeAnswer()
    begin
        AssertWholeErrorAnswer('lock.csv');
    end;

    /// <summary>AC5: removes this story's reserved mapping fixtures after the MCP comparisons, including interrupted attempts.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC05_CleanupMcpFixtures()
    var
        Definition: Record "Data Exch. Def";
        Entry: Record "Data Exch.";
        Mapping: Record "Data Exch. Mapping";
        Target: Record "DataExch Test Target ori";
        Request: JsonObject;
        DefCode: Code[20];
    begin
        Mapping.SetRange("Mapping Codeunit", Codeunit::"DataExch Failure342 Map ori");
        while Mapping.FindFirst() do begin
            DefCode := Mapping."Data Exch. Def Code";
            Entry.SetRange("Data Exch. Def Code", DefCode);
            Entry.SetRange(SystemCreatedBy, UserSecurityId());
            while Entry.FindFirst() do begin
                Target.SetRange("Data Exch. No.", Entry."Entry No.");
                Target.DeleteAll();
                Clear(Request);
                Request.Add('entryNo', Entry."Entry No.");
                AssertSuccess(Fixture.Dispatch("Message Type ori"::"DataExchange.Entry.Delete", Request));
            end;
            Definition.Get(DefCode);
            Definition.Delete(true);
        end;
        Commit();
    end;

    local procedure AssertWholeErrorAnswer(FileName: Text)
    var
        Entry: Record "Data Exch.";
        Mapping: Codeunit "DataExch Failure342 Map ori";
        ErrorCode: Text;
        ErrorText: Text;
        ActualErrorText: Text;
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        EntryNo := ImportEntry(DefCode, FileName);
        Entry.Get(EntryNo);
        if Mapping.Run(Entry) then
            LibraryAssert.Fail('The real mapping must fail.');
        ErrorCode := GetLastErrorCode();
        ErrorText := GetLastErrorText();
        if FileName = 'conflict.csv' then
            LibraryAssert.AreEqual('DB:RecordChanged', ErrorCode, 'A real conflict, not simulated text.');
        Commit();
        asserterror Process(EntryNo, '', true);
        ActualErrorText := GetLastErrorText();
        LibraryAssert.AreEqual(ErrorText, ActualErrorText, 'The complete platform error text, including paragraphs, survives.');
        AssertUnprocessed(EntryNo);
        Cleanup(DefCode, EntryNo);
    end;

    local procedure ImportEntry(var DefCode: Code[20]; FileName: Text) EntryNo: Integer
    var
        Mapping: Record "Data Exch. Mapping";
        Request: JsonObject;
        Response: JsonObject;
    begin
        DefCode := Fixture.CreateImportDefinition(0);
        Mapping.Get(DefCode, 'LINES', Database::"DataExch Test Target ori");
        Mapping."Mapping Codeunit" := Codeunit::"DataExch Failure342 Map ori";
        Mapping.Modify();
        Request.Add('dataExchDefCode', DefCode);
        Request.Add('contentBase64', Fixture.Encode('X342,private,10'));
        Request.Add('fileName', FileName);
        Request.Add('process', false);
        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Import.Run", Request);
        AssertSuccess(Response);
        EntryNo := Fixture.ReadInt(Fixture.Data(Response), 'entryNo');
        Commit();
    end;

    local procedure Process(EntryNo: Integer; LineDef: Text; Committed: Boolean): JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        Confirmation: Codeunit "Storage Test Confirmation ori";
        Request: JsonObject;
    begin
        Request.Add('entryNo', EntryNo);
        if LineDef <> '' then
            Request.Add('mappingLineDef', LineDef);
        exit(Confirmation.Dispatch(Dispatcher, "Message Type ori"::"DataExchange.Entry.Process", Request, GlobalLanguage(), Committed));
    end;

    local procedure StartListener(Durable: Boolean)
    var
        Receipt: Record "Storage Event Receipt301 ori";
    begin
        UnbindSubscription(Listener);
        Receipt.DeleteAll();
        Commit();
        Listener.Reset();
        if Durable then
            Listener.SetDurable();
        BindSubscription(Listener);
    end;

    local procedure AssertUnprocessed(EntryNo: Integer)
    var
        Entry: Record "Data Exch.";
        EntryLink: Record "DataExch Entry Link ori";
        Completion: Record "DataExch Entry Line ori";
        Target: Record "DataExch Test Target ori";
    begin
        LibraryAssert.IsTrue(Entry.Get(EntryNo), 'The parsed entry survives.');
        EntryLink.Get(EntryNo);
        LibraryAssert.IsFalse(EntryLink.Processed, 'The entry remains retryable.');
        Completion.SetRange("Entry No.", EntryNo);
        LibraryAssert.IsTrue(Completion.IsEmpty(), 'No completion marker survives.');
        Target.SetRange("Data Exch. No.", EntryNo);
        LibraryAssert.IsTrue(Target.IsEmpty(), 'Mapping writes rolled back.');
    end;

    local procedure AssertSample(EntryNo: Integer; Result: Text)
    var
        Entry: Record "Data Exch.";
        Snapshot: RecordRef;
        ImportEvent: Interface "Bifrost Event ori";
        Values: JsonObject;
    begin
        ImportEvent := "Bifrost Event Type ori"::"DataExch Import Finished ori";
        LibraryAssert.IsTrue(ImportEvent.GetSample('', Snapshot, Values), 'An own sample exists.');
        Snapshot.SetTable(Entry);
        LibraryAssert.AreEqual(EntryNo, Entry."Entry No.", 'The same entry is sampled.');
        LibraryAssert.AreEqual(Result, Fixture.ReadText(Values, 'result'), 'Sample agrees with processing progress.');
    end;

    local procedure AssertSuccess(Response: JsonObject)
    begin
        LibraryAssert.AreEqual('Success', Fixture.ReadText(Response, 'status'), 'Successful public dispatch.');
    end;

    local procedure Cleanup(DefCode: Code[20]; EntryNo: Integer)
    var
        Definition: Record "Data Exch. Def";
        Receipt: Record "Storage Event Receipt301 ori";
        Target: Record "DataExch Test Target ori";
        Request: JsonObject;
    begin
        UnbindSubscription(Listener);
        Receipt.DeleteAll();
        Target.SetRange("Data Exch. No.", EntryNo);
        Target.DeleteAll();
        Request.Add('entryNo', EntryNo);
        AssertSuccess(Fixture.Dispatch("Message Type ori"::"DataExchange.Entry.Delete", Request));
        Definition.Get(DefCode);
        Definition.Delete(true);
        Commit();
    end;

    local procedure AddSecondLine(DefCode: Code[20]; EntryNo: Integer)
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

}
