namespace Origo.Bifrost.Attachments.Test;

using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.IO;
using System.TestLibraries.Utilities;

/// <summary>Issue 341: an independent entry delete completes before another import releases its writes.</summary>
codeunit 96255 "DataExch Delete341 Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;
    RequiredTestIsolation = Disabled;

    [Test]
    /// <summary>Proves B commits its independent delete before A releases the import transaction.</summary>
    procedure AC1_DeleteCompletesBeforeImportRelease()
    begin
        RunConcurrentDelete();
    end;

    local procedure RunConcurrentDelete()
    var
        Entry: Record "Data Exch.";
        Receipt: Record "DataExch Test Target ori";
        EntryLine: Record "DataExch Entry Line ori";
        EntryLink: Record "DataExch Entry Link ori";
        Fields: Record "Data Exch. Field";
        Fixture: Codeunit "DataExch Fixture ori";
        LibraryAssert: Codeunit "Library Assert";
        DefinitionCode: Code[20];
        DeleteNo: Integer;
        ImportNo: Integer;
        BackgroundId: Integer;
        Deadline: DateTime;
        CompletedBeforeRelease: Boolean;
        Succeeded: Boolean;
        Failure: Text;
        DeletedRowsGone: Boolean;
        ImportRowsHeld: Boolean;
    begin
        // Assumption: a disabled-isolation runner lets the worker see committed fixtures while this import stays open.
        DefinitionCode := Fixture.CreateImportDefinition(0);
        ConfigureXml(DefinitionCode);
        DeleteNo := Import(DefinitionCode);
        Commit();
        Entry.Get(DeleteNo);

        // Session A owns uncommitted entry, parsed-field, entry-marker and completed-line writes.
        ImportNo := Import(DefinitionCode);
        EntryLine.Get(ImportNo, 'LINES');
        LibraryAssert.IsTrue(Session.StartSession(BackgroundId, Codeunit::"DataExch Delete341 Sess ori", CompanyName(), Entry), 'Start the independent Entry.Delete session.');
        Receipt.ReadIsolation := IsolationLevel::ReadUncommitted;
        Deadline := CurrentDateTime() + 60000;
        repeat
            CompletedBeforeRelease := Receipt.Get(-DeleteNo, 1);
            if not CompletedBeforeRelease then
                Sleep(100);
        until CompletedBeforeRelease or (CurrentDateTime() >= Deadline);
        if CompletedBeforeRelease then begin
            Succeeded := Receipt.Amount = 1;
            Failure := Receipt.Code + ': ' + Receipt.Name;
            Receipt.SetRange("Data Exch. No.", -DeleteNo);
            Receipt.SetFilter("Line No.", '>1');
            if Receipt.FindSet() then
                repeat
                    Failure += Receipt.Name;
                until Receipt.Next() = 0;
        end else
            Session.StopSession(BackgroundId, 'Issue 341 test watchdog');
        Entry.ReadIsolation := IsolationLevel::ReadUncommitted;
        EntryLink.ReadIsolation := IsolationLevel::ReadUncommitted;
        EntryLine.ReadIsolation := IsolationLevel::ReadUncommitted;
        Fields.ReadIsolation := IsolationLevel::ReadUncommitted;
        Fields.SetRange("Data Exch. No.", DeleteNo);
        DeletedRowsGone := (not Entry.Get(DeleteNo)) and (not EntryLink.Get(DeleteNo)) and
            (not EntryLine.Get(DeleteNo, 'LINES')) and Fields.IsEmpty();
        Fields.SetRange("Data Exch. No.", ImportNo);
        ImportRowsHeld := Entry.Get(ImportNo) and EntryLink.Get(ImportNo) and
            EntryLine.Get(ImportNo, 'LINES') and (not Fields.IsEmpty());
        // Only now is session A released: completion above is the ordering proof, not elapsed time.
        Commit();
        Cleanup(DefinitionCode, DeleteNo, ImportNo);
        LibraryAssert.IsTrue(CompletedBeforeRelease, 'AC1: Entry.Delete must complete before the import transaction is released.');
        LibraryAssert.IsTrue(Succeeded, 'AC1: independent Entry.Delete must succeed. ' + Failure);
        LibraryAssert.IsTrue(DeletedRowsGone, 'AC1: deletion removes the entry, fields and both markers before A releases its writes.');
        LibraryAssert.IsTrue(ImportRowsHeld, 'AC1: the independent import still holds its entry, fields and both markers.');
    end;

    [Test]
    /// <summary>A failure after deletion rolls back the entry, parsed fields and both marker tables.</summary>
    procedure AC3_FailedDeleteRollsBackAllRows()
    var
        Entry: Record "Data Exch.";
        Field: Record "Data Exch. Field";
        Link: Record "DataExch Entry Link ori";
        Line: Record "DataExch Entry Line ori";
        Fault: Codeunit "DataExch Delete341 Call ori";
        Fixture: Codeunit "DataExch Fixture ori";
        LibraryAssert: Codeunit "Library Assert";
        Request: JsonObject;
        DefinitionCode: Code[20];
        EntryNo: Integer;
        BeforeFieldCount: Integer;
        AfterFieldCount: Integer;
        EntryRestored: Boolean;
        LinkRestored: Boolean;
        LineRestored: Boolean;
    begin
        DefinitionCode := Fixture.CreateImportDefinition(0);
        ConfigureXml(DefinitionCode);
        EntryNo := Import(DefinitionCode);
        Field.SetRange("Data Exch. No.", EntryNo);
        BeforeFieldCount := Field.Count();
        Commit();
        Fault.FailAfterDelete(EntryNo);
        BindSubscription(Fault);
        Request.Add('entryNo', EntryNo);

        asserterror Fixture.Dispatch("Message Type ori"::"DataExchange.Entry.Delete", Request);

        LibraryAssert.ExpectedError('Issue 341 synthetic failure after deleting the entry.');
        UnbindSubscription(Fault);
        EntryRestored := Entry.Get(EntryNo);
        LinkRestored := Link.Get(EntryNo);
        LineRestored := Line.Get(EntryNo, 'LINES');
        AfterFieldCount := Field.Count();
        Cleanup(DefinitionCode, EntryNo, EntryNo);
        LibraryAssert.IsTrue(EntryRestored, 'The failed delete restores the entry.');
        LibraryAssert.IsTrue(LinkRestored, 'The failed delete restores its Bifröst marker.');
        LibraryAssert.IsTrue(LineRestored, 'The failed delete restores its completed line marker.');
        LibraryAssert.AreEqual(4, BeforeFieldCount, 'The fixture has four parsed fields, including the XML row marker.');
        LibraryAssert.AreEqual(BeforeFieldCount, AfterFieldCount, 'The failed delete restores every parsed field.');
    end;

    local procedure Import(DefinitionCode: Code[20]): Integer
    var
        Fixture: Codeunit "DataExch Fixture ori";
        LibraryAssert: Codeunit "Library Assert";
        Request: JsonObject;
        Response: JsonObject;
        ResponseText: Text;
    begin
        Request.Add('dataExchDefCode', DefinitionCode);
        Request.Add('fileName', 'issue341.xml');
        Request.Add('contentBase64', Fixture.Encode('<rows><row><code>BIFT341</code><name>Synthetic</name><amount>1</amount></row></rows>'));
        Request.Add('process', false);
        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Import.Run", Request);
        Response.WriteTo(ResponseText);
        LibraryAssert.AreEqual('Success', Fixture.ReadText(Response, 'status'), 'Fixture import: ' + ResponseText);
        Request.Remove('dataExchDefCode');
        Request.Remove('fileName');
        Request.Remove('contentBase64');
        Request.Remove('process');
        Request.Add('entryNo', Fixture.ReadInt(Fixture.Data(Response), 'entryNo'));
        Request.Add('mappingLineDef', 'LINES');
        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Entry.Process", Request);
        Response.WriteTo(ResponseText);
        LibraryAssert.AreEqual('Success', Fixture.ReadText(Response, 'status'), 'Fixture processing: ' + ResponseText);
        exit(Fixture.ReadInt(Request, 'entryNo'));
    end;

    local procedure ConfigureXml(DefinitionCode: Code[20])
    var
        Definition: Record "Data Exch. Def";
        Line: Record "Data Exch. Line Def";
        Column: Record "Data Exch. Column Def";
    begin
        Definition.Get(DefinitionCode);
        Definition."File Type" := Definition."File Type"::Xml;
        Definition."Reading/Writing XMLport" := 0;
        Definition."Reading/Writing Codeunit" := Codeunit::"Import XML File to Data Exch.";
        Definition.Modify();
        Line.Get(DefinitionCode, 'LINES');
        Line."Data Line Tag" := '/rows/row';
        Line.Modify();
        Column.SetRange("Data Exch. Def Code", DefinitionCode);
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

    local procedure Cleanup(DefinitionCode: Code[20]; DeleteNo: Integer; ImportNo: Integer)
    var
        Definition: Record "Data Exch. Def";
        Entry: Record "Data Exch.";
        EntryLink: Record "DataExch Entry Link ori";
        Target: Record "DataExch Test Target ori";
    begin
        Entry.SetRange("Data Exch. Def Code", DefinitionCode);
        Entry.DeleteAll(true);
        EntryLink.SetFilter("Entry No.", '%1|%2', DeleteNo, ImportNo);
        EntryLink.DeleteAll(true);
        Target.SetFilter("Data Exch. No.", '%1|%2|%3', DeleteNo, ImportNo, -DeleteNo);
        Target.DeleteAll();
        Definition.Get(DefinitionCode);
        Definition.Delete(true);
        Commit();
    end;
}
