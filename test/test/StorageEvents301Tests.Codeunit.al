namespace Origo.Bifrost.Attachments.Test;

using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.IO;
using System.TestLibraries.Utilities;

/// <summary>Issue 301: event contracts, public writers, filters, final import outcomes and safe samples.</summary>
codeunit 96220 "Storage Events 301 Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Fixture: Codeunit "DataExch Fixture ori";
        LibraryAssert: Codeunit "Library Assert";
        Listener: Codeunit "Storage Event Listener301 ori";

    /// <summary>AC1: both contracts expose the right records and asynchronous-only handling.</summary>
    [Test]
    procedure AC01_Contracts()
    var
        FileEvent: Interface "Bifrost Event ori";
        ImportEvent: Interface "Bifrost Event ori";
        Definitions: JsonArray;
    begin
        FileEvent := "Bifrost Event Type ori"::"Storage File Arrived ori";
        ImportEvent := "Bifrost Event Type ori"::"DataExch Import Finished ori";
        LibraryAssert.AreEqual(Database::"Storage Setup ori", FileEvent.GetMainTableId(''), 'File table.');
        LibraryAssert.AreEqual(Database::"Data Exch.", ImportEvent.GetMainTableId(''), 'Import table.');
        LibraryAssert.IsFalse(FileEvent.IsSyncAllowed(''), 'Files cannot run synchronously.');
        LibraryAssert.IsFalse(ImportEvent.IsSyncAllowed(''), 'Imports cannot run synchronously.');
        FileEvent.GetValueDefinitions('', Definitions);
        LibraryAssert.AreEqual(4, Definitions.Count(), 'File value definitions.');
        Clear(Definitions);
        ImportEvent.GetValueDefinitions('', Definitions);
        LibraryAssert.AreEqual(4, Definitions.Count(), 'Import value definitions.');
    end;

    /// <summary>AC2: create, copy and move report once each, while reads report nothing.</summary>
    [Test]
    procedure AC02_CreateCopyMoveAndRead()
    var
        Setup: Record "Storage Setup ori";
        Request: JsonObject;
        Response: JsonObject;
        Values: JsonObject;
    begin
        InitializeStorage(Setup);
        UnbindSubscription(Listener);
        BindSubscription(Listener);
        Request.Add('storageCode', Setup.Code);
        Request.Add('path', 'X301/a.txt');
        Request.Add('contentBase64', Fixture.Encode('X301 content'));
        Response := Fixture.Dispatch("Message Type ori"::"Storage.File.Create", Request);
        AssertSuccess(Response);
        Listener.AssertFileCount(1);
        Values := Listener.LastEventValues();
        LibraryAssert.AreEqual('X301/a.txt', Fixture.ReadText(Values, 'path'), 'Path of the written file.');
        LibraryAssert.AreEqual('a.txt', Fixture.ReadText(Values, 'fileName'), 'Name of the written file.');
        LibraryAssert.AreEqual('text/plain', Fixture.ReadText(Values, 'contentType'), 'Content type of the written file.');
        LibraryAssert.AreEqual(12, Fixture.ReadInt(Values, 'size'), 'Size of the written file.');
        Response := Fixture.Dispatch("Message Type ori"::"Storage.File.Get", Request);
        AssertSuccess(Response);
        Listener.AssertFileCount(1);
        Clear(Request);
        Request.Add('storageCode', Setup.Code);
        Request.Add('sourcePath', 'X301/a.txt');
        Request.Add('targetPath', 'X301/b.txt');
        AssertSuccess(Fixture.Dispatch("Message Type ori"::"Storage.File.Copy", Request));
        Listener.AssertFileCount(2);
        Values := Listener.LastEventValues();
        LibraryAssert.IsFalse(Values.Contains('size'), 'Unknown copy size is omitted.');
        Request.Replace('sourcePath', 'X301/b.txt');
        Request.Replace('targetPath', 'X301/c.txt');
        AssertSuccess(Fixture.Dispatch("Message Type ori"::"Storage.File.Move", Request));
        Listener.AssertFileCount(3);
        Values := Listener.LastEventValues();
        LibraryAssert.IsFalse(Values.Contains('size'), 'Unknown move size is omitted.');
        LibraryAssert.AreEqual('X301/c.txt', Fixture.ReadText(Values, 'path'), 'A move reports only the target.');
        UnbindSubscription(Listener);
        Fixture.CleanupStorage(Setup.Code);
    end;

    /// <summary>AC2: refused and failed writes emit nothing; overwrite emits one new event.</summary>
    [Test]
    procedure AC02_RefusedFailedAndOverwrite()
    var
        Setup: Record "Storage Setup ori";
        MockState: Codeunit "Storage Mock State";
        Request: JsonObject;
        Response: JsonObject;
    begin
        InitializeStorage(Setup);
        UnbindSubscription(Listener);
        BindSubscription(Listener);
        MockState.PutFile('X301/a.txt', Fixture.Encode('old'));
        Request.Add('storageCode', Setup.Code);
        Request.Add('path', 'X301/a.txt');
        Request.Add('contentBase64', Fixture.Encode('new'));
        Response := Fixture.Dispatch("Message Type ori"::"Storage.File.Create", Request);
        Fixture.AssertRefusal(Response, 'PreconditionFailed', 'path');
        Listener.AssertFileCount(0);
        Request.Add('overwrite', true);
        MockState.FailNextWrite();
        Response := Fixture.Dispatch("Message Type ori"::"Storage.File.Create", Request);
        LibraryAssert.AreEqual('Error', Fixture.ReadText(Response, 'status'), 'Write failed.');
        Listener.AssertFileCount(0);
        AssertSuccess(Fixture.Dispatch("Message Type ori"::"Storage.File.Create", Request));
        Listener.AssertFileCount(1);
        UnbindSubscription(Listener);
        Fixture.CleanupStorage(Setup.Code);
    end;

    /// <summary>AC3/7: canonical folders, subfolders, Icelandic case, long names and monotonic matching.</summary>
    [Test]
    procedure AC03_FilterMatrix()
    var
        EventSetup: Interface "Bifrost Event Setup ori";
        Settings: JsonObject;
        Returned: JsonObject;
        LongName: Text;
    begin
        EventSetup := "Bifrost Event Type ori"::"Storage File Arrived ori";
        EventSetup.DeleteSettings('X301');
        CheckMatch(EventSetup, 'ÓÞEKKT/Á.csv', true, true);
        Settings.Add('folder', '/Mappa/');
        Settings.Add('includeSubfolders', false);
        Settings.Add('fileNameFilter', '*.CSV');
        EventSetup.SetSettings('X301', Settings);
        EventSetup.GetSettings('X301', Returned);
        LibraryAssert.AreEqual('/Mappa/', Fixture.ReadText(Returned, 'folder'), 'Settings roundtrip.');
        CheckMatch(EventSetup, 'mappa/Þór.csv', true, true);
        CheckMatch(EventSetup, 'mappa/Þór.txt', true, false);
        CheckMatch(EventSetup, 'mappa/sub/Á.csv', true, false);
        CheckMatch(EventSetup, 'mappan/Á.csv', true, false);
        CheckMatch(EventSetup, 'mappa/Á.csv', false, false);
        Settings.Replace('includeSubfolders', true);
        EventSetup.SetSettings('X301', Settings);
        CheckMatch(EventSetup, 'MAPPA/sub/á.Csv', true, true);
        LongName := PadStr('', 300, 'á') + '.csv';
        CheckMatch(EventSetup, 'mappa/' + LongName, true, true);
        Settings.Replace('fileNameFilter', 'Þ??.csv');
        EventSetup.SetSettings('X301', Settings);
        CheckMatch(EventSetup, 'mappa/Þór.csv', true, true);
        CheckMatch(EventSetup, 'mappa/Þ.csv', true, false);
        Settings.Replace('folder', '');
        Settings.Replace('fileNameFilter', '');
        EventSetup.SetSettings('X301', Settings);
        CheckMatch(EventSetup, 'other/anything.txt', true, true);
        CheckMatch(EventSetup, 'root.txt', true, true);
        // An empty folder without subfolders is the root of the connection only.
        Settings.Replace('includeSubfolders', false);
        EventSetup.SetSettings('X301', Settings);
        CheckMatch(EventSetup, 'root.txt', true, true);
        CheckMatch(EventSetup, '/root.txt', true, true);
        CheckMatch(EventSetup, 'other/anything.txt', true, false);
        // The file name filter is a Business Central filter.
        Settings.Replace('includeSubfolders', true);
        Settings.Replace('fileNameFilter', '*.CSV|ÞÆÖÐ*.txt');
        EventSetup.SetSettings('X301', Settings);
        CheckMatch(EventSetup, 'other/a.csv', true, true);
        CheckMatch(EventSetup, 'other/þæöð-1.TXT', true, true);
        CheckMatch(EventSetup, 'other/a.txt', true, false);
        CheckMatch(EventSetup, 'other.csv/a.txt', true, false);
        CheckMatch(EventSetup, 'other/' + PadStr('', 300, 'á') + '.txt', true, false);
        EventSetup.DeleteSettings('X301');
    end;

    /// <summary>AC2/clarification 6: the content type comes from the file extension.</summary>
    [Test]
    procedure AC02_ContentTypes()
    var
        FileEvent: Codeunit "Storage File Event ori";
    begin
        CheckContentType(FileEvent, 'in/a.CSV', 'text/csv');
        CheckContentType(FileEvent, 'in/a.b.xml', 'application/xml');
        CheckContentType(FileEvent, 'in/a.pdf', 'application/pdf');
        CheckContentType(FileEvent, 'in/a.PNG', 'image/png');
        CheckContentType(FileEvent, 'in/a.x301', 'application/octet-stream');
        CheckContentType(FileEvent, 'in.csv/noextension', 'application/octet-stream');
        CheckContentType(FileEvent, 'in/a.', 'application/octet-stream');
    end;

    /// <summary>AC7: invalid settings are refused before any settings change.</summary>
    [Test]
    procedure AC07_InvalidSettings()
    var
        EventSetup: Interface "Bifrost Event Setup ori";
        Settings: JsonObject;
    begin
        EventSetup := "Bifrost Event Type ori"::"Storage File Arrived ori";
        Settings.Add('unknown', true);
        AssertRefusedSettings(EventSetup, Settings, 'unknown');
        Settings.Add('includeSubfolders', 'true');
        AssertRefusedSettings(EventSetup, Settings, 'includeSubfolders');
        Settings.Add('folder', 1);
        AssertRefusedSettings(EventSetup, Settings, 'folder');
        Settings.Add('fileNameFilter', PadStr('', 251, 'a'));
        AssertRefusedSettings(EventSetup, Settings, 'fileNameFilter');
        Settings.Add('folder', PadStr('', 2049, 'a'));
        AssertRefusedSettings(EventSetup, Settings, 'folder');
        // Refused by the field, so the page refuses it too.
        Settings.Add('fileNameFilter', '(*.csv');
        AssertRefusedSettings(EventSetup, Settings, '(*.csv');
        Settings.Add('folder', PadStr('', 2048, 'a'));
        Settings.Add('fileNameFilter', PadStr('', 250, '?'));
        EventSetup.SetSettings('X301', Settings);
        Clear(Settings);
        asserterror EventSetup.SetSettings('', Settings);
        LibraryAssert.ExpectedErrorCode('Dialog');
        EventSetup.DeleteSettings('X301');
    end;

    /// <summary>AC4: import alone reports Imported; later public processing reports Processed once more.</summary>
    [Test]
    procedure AC04_ImportedThenProcessed()
    var
        Request: JsonObject;
        Response: JsonObject;
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        DefCode := Fixture.CreateImportDefinition(0);
        Listener.Reset();
        UnbindSubscription(Listener);
        BindSubscription(Listener);
        Response := Import(DefCode, false, 'X301.csv');
        Listener.AssertImport(1, 'Imported');
        EntryNo := Fixture.ReadInt(Fixture.Data(Response), 'entryNo');
        Request.Add('entryNo', EntryNo);
        AssertSuccess(Fixture.Dispatch("Message Type ori"::"DataExchange.Entry.Process", Request));
        Listener.AssertImport(2, 'Processed');
        UnbindSubscription(Listener);
        AssertSuccess(Fixture.Dispatch("Message Type ori"::"DataExchange.Entry.Delete", Request));
    end;

    /// <summary>AC4: process in the import call reports only its final Processed outcome.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC04_ImportAndProcess()
    var
        Response: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := Fixture.CreateImportDefinition(0);
        Listener.Reset();
        UnbindSubscription(Listener);
        BindSubscription(Listener);
        Response := Import(DefCode, true, 'X301.csv');
        AssertSuccess(Response);
        Listener.AssertImport(1, 'Processed');
        UnbindSubscription(Listener);
        DeleteEntry(Response);
    end;

    /// <summary>AC4/clarification 5: a failed mapping reports only the platform code, never its file's marker.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC04_MappingFailureHasNoContent()
    var
        Response: JsonObject;
        Values: JsonObject;
        DefCode: Code[20];
        Serialized: Text;
    begin
        DefCode := Fixture.CreateImportDefinition(0);
        Listener.Reset();
        UnbindSubscription(Listener);
        BindSubscription(Listener);
        Response := Import(DefCode, true, 'X312-fail.csv');
        AssertSuccess(Response);
        Listener.AssertImport(1, 'Failed');
        Values := Listener.LastEventValues();
        Values.WriteTo(Serialized);
        LibraryAssert.IsFalse(Serialized.Contains('X301-PRIVATE-CELL'), 'Event never includes a file cell.');
        LibraryAssert.IsFalse(Serialized.Contains('selected test mapping'), 'Event never includes mapping error text.');
        LibraryAssert.IsTrue(Fixture.ReadText(Values, 'error').Contains(DefCode), 'The error names the definition.');
        LibraryAssert.IsTrue(Fixture.ReadText(Values, 'error').Contains(Fixture.ReadText(Fixture.Data(Response), 'entryNo')), 'The error names the entry.');
        LibraryAssert.IsTrue(Fixture.ReadText(Values, 'error').Contains('Dialog'), 'The error has the error code.');
        LibraryAssert.AreEqual(1, Fixture.ReadInt(Values, 'lines'), 'The imported lines are counted.');
        UnbindSubscription(Listener);
        DeleteEntry(Response);
    end;

    /// <summary>AC4, updated by issue 342: a started mapping failure goes to the caller and reports Failed.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC04_FailedEntryProcessReportsFailed()
    var
        DataExch: Record "Data Exch.";
        Dispatcher: Codeunit "Dispatcher ori";
        Confirmation: Codeunit "Storage Test Confirmation ori";
        Request: JsonObject;
        ImportResponse: JsonObject;
    begin
        ImportResponse := Import(Fixture.CreateImportDefinition(0), false, 'X312-fail.csv');
        DataExch.Get(Fixture.ReadInt(Fixture.Data(ImportResponse), 'entryNo'));
        Commit();
        Listener.Reset();
        UnbindSubscription(Listener);
        BindSubscription(Listener);
        Request.Add('entryNo', DataExch."Entry No.");
        asserterror Confirmation.Dispatch(Dispatcher, "Message Type ori"::"DataExchange.Entry.Process", Request, 0, true);
        LibraryAssert.IsTrue(GetLastErrorText().Contains('selected test mapping failed'), 'The caller gets the mapping error.');
        LibraryAssert.IsTrue(DataExch.Get(DataExch."Entry No."), 'The entry stays.');
        Listener.AssertImport(1, 'Failed');
        UnbindSubscription(Listener);
        DeleteEntry(ImportResponse);
    end;

    /// <summary>AC4: missing mapping gives Failed, with the uncommitted entry retained.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC04_MissingMapping()
    var
        Mapping: Record "Data Exch. Mapping";
        Response: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := Fixture.CreateImportDefinition(0);
        Mapping.SetRange("Data Exch. Def Code", DefCode);
        Mapping.DeleteAll();
        Listener.Reset();
        UnbindSubscription(Listener);
        BindSubscription(Listener);
        Response := Import(DefCode, true, 'X301.csv');
        AssertSuccess(Response);
        Listener.AssertImport(1, 'Failed');
        UnbindSubscription(Listener);
        DeleteEntry(Response);
    end;

    /// <summary>AC5: rollback discards listener work while a file in external mock storage remains.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC05_RollbackDiscardsListenerWork()
    var
        Setup: Record "Storage Setup ori";
        Receipt: Record "Storage Event Receipt301 ori";
        Worker: Codeunit "Storage Event Rollback301 ori";
        MockState: Codeunit "Storage Mock State";
    begin
        InitializeStorage(Setup);
        Receipt.DeleteAll();
        Commit();
        Listener.SetDurable();
        UnbindSubscription(Listener);
        BindSubscription(Listener);
        LibraryAssert.IsFalse(Worker.Run(Setup), 'The caller rolls back.');
        LibraryAssert.IsTrue(Receipt.IsEmpty(), 'No listener work survives the rollback.');
        LibraryAssert.IsTrue(MockState.HasFile('X301/rollback.txt'), 'External bytes cannot be rolled back.');
        UnbindSubscription(Listener);
        Fixture.CleanupStorage(Setup.Code);
    end;

    /// <summary>AC5: outside a write transaction, a listener error cannot undo the external file.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC05_IsolatedListenerFailure()
    var
        Setup: Record "Storage Setup ori";
        MockState: Codeunit "Storage Mock State";
        Dispatcher: Codeunit "Dispatcher ori";
        Confirmation: Codeunit "Storage Test Confirmation ori";
        Request: JsonObject;
    begin
        InitializeStorage(Setup);
        Setup."Storage Type" := Setup."Storage Type"::"External 282";
        Setup.Modify();
        Commit();
        Request.Add('storageCode', Setup.Code);
        Request.Add('path', 'X301/listener.txt');
        Request.Add('contentBase64', Fixture.Encode('kept'));
        Listener.SetFailure();
        UnbindSubscription(Listener);
        BindSubscription(Listener);
        AssertSuccess(Confirmation.Dispatch(Dispatcher, "Message Type ori"::"Storage.File.Create", Request, 0, true));
        Listener.AssertFailures(1);
        LibraryAssert.IsTrue(MockState.HasFile('X301/listener.txt'), 'External file remains.');
        UnbindSubscription(Listener);
        Fixture.CleanupStorage(Setup.Code);
    end;

    /// <summary>AC5: an uncontained listener error inside a write transaction rolls back Business Central only.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC05_TransactionalListenerFailure()
    var
        Setup: Record "Storage Setup ori";
        Receipt: Record "Storage Event Receipt301 ori";
        Worker: Codeunit "Storage Event Rollback301 ori";
        MockState: Codeunit "Storage Mock State";
    begin
        InitializeStorage(Setup);
        Receipt.DeleteAll();
        Commit();
        Listener.SetFailure();
        UnbindSubscription(Listener);
        BindSubscription(Listener);
        LibraryAssert.IsFalse(Worker.Run(Setup), 'Listener failure propagates in a write transaction.');
        LibraryAssert.IsTrue(GetLastErrorText().Contains('X301 listener failure'), 'Failure came from the listener.');
        LibraryAssert.IsTrue(Receipt.IsEmpty(), 'Business Central changes roll back.');
        LibraryAssert.IsTrue(MockState.HasFile('X301/rollback.txt'), 'The external file remains.');
        UnbindSubscription(Listener);
        Fixture.CleanupStorage(Setup.Code);
    end;

    /// <summary>AC5: a failed processing worker and failed isolated listener keep the committed imported entry.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC05_FailedListenerKeepsImport()
    var
        DataExch: Record "Data Exch.";
        Response: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := Fixture.CreateImportDefinition(0);
        Listener.Reset();
        Listener.SetFailure();
        UnbindSubscription(Listener);
        BindSubscription(Listener);
        Response := Import(DefCode, true, 'X312-fail.csv');
        LibraryAssert.IsTrue(DataExch.Get(Fixture.ReadInt(Fixture.Data(Response), 'entryNo')), 'Committed import survives both failures.');
        UnbindSubscription(Listener);
        DeleteEntry(Response);
    end;

    /// <summary>AC6: real own samples exclude newer foreign files and perform no provider operation.</summary>
    [Test]
    procedure AC06_OwnFileSampleIsReadOnly()
    var
        Setup: Record "Storage Setup ori";
        Link: Record "Storage Attachment Link ori";
        MockState: Codeunit "Storage Mock State";
        MainRecord: RecordRef;
        FileEvent: Interface "Bifrost Event ori";
        Values: JsonObject;
        OwnId: Guid;
        ForeignId: Guid;
    begin
        InitializeStorage(Setup);
        OwnId := CreateGuid();
        ForeignId := CreateGuid();
        Link."Table ID" := 1173;
        Link."Record System Id" := OwnId;
        Link."Storage Code" := Setup.Code;
        Link."Storage Path" := 'X301/own.csv';
        Link."Created Storage File" := true;
        Link."Offloaded By" := UserSecurityId();
        Link."Offloaded At" := CreateDateTime(CalcDate('<10Y>', Today()), Time());
        Link."Content Size" := 17;
        Link.Insert();
        Link."Record System Id" := ForeignId;
        Link."Storage Path" := 'X301/foreign.csv';
        Link."Offloaded By" := CreateGuid();
        Link."Offloaded At" += 1000;
        Link.Insert();
        FileEvent := "Bifrost Event Type ori"::"Storage File Arrived ori";
        LibraryAssert.IsTrue(FileEvent.GetSample('', MainRecord, Values), 'Own local sample exists.');
        LibraryAssert.AreEqual('X301/own.csv', Fixture.ReadText(Values, 'path'), 'Sample belongs to this user.');
        LibraryAssert.AreEqual(17, Fixture.ReadInt(Values, 'size'), 'Known sample size.');
        LibraryAssert.AreEqual(0, MockState.GetWriteCalls(), 'Sampling writes no file.');
        LibraryAssert.AreEqual(0, MockState.GetListCalls(), 'Sampling lists no folder.');
        Link.SetRange("Storage Code", Setup.Code);
        LibraryAssert.AreEqual(2, Link.Count(), 'Sampling leaves all local records unchanged.');
        Link.DeleteAll();
        Fixture.CleanupStorage(Setup.Code);
    end;

    /// <summary>AC6: the import sample is the newest own import, never an export's entry or another user's.</summary>
    [Test]
    procedure AC06_OwnImportSample()
    var
        DataExch: Record "Data Exch.";
        ImportMgt: Codeunit "DataExch Import Mgt ori";
        MainRecord: RecordRef;
        ImportEvent: Interface "Bifrost Event ori";
        Values: JsonObject;
        Response: JsonObject;
        EmptyGuid: Guid;
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        DefCode := Fixture.CreateImportDefinition(0);
        Response := Import(DefCode, false, 'X301.csv');
        EntryNo := Fixture.ReadInt(Fixture.Data(Response), 'entryNo');
        DataExch."Data Exch. Def Code" := DefCode;
        DataExch.Insert();
        ImportMgt.InsertLink(DataExch."Entry No.", EmptyGuid, 'DataExchange.Export.Run', '', '');
        ImportEvent := "Bifrost Event Type ori"::"DataExch Import Finished ori";
        LibraryAssert.IsTrue(ImportEvent.GetSample('', MainRecord, Values), 'An own import exists.');
        MainRecord.SetTable(DataExch);
        LibraryAssert.AreEqual(EntryNo, DataExch."Entry No.", 'The newest import, not the newer export.');
        LibraryAssert.AreEqual(DefCode, Fixture.ReadText(Values, 'definition'), 'Sample definition.');
        LibraryAssert.AreEqual('Imported', Fixture.ReadText(Values, 'result'), 'Sample result.');
        LibraryAssert.AreEqual(1, Fixture.ReadInt(Values, 'lines'), 'Sample lines.');
    end;

    /// <summary>AC7: opening the setup creates the line's settings and shows them on the page.</summary>
    [Test]
    [HandlerFunctions('SetupPageHandler')]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC07_OpenSetupAndPageValidation()
    var
        EventSetup: Interface "Bifrost Event Setup ori";
        Settings: JsonObject;
    begin
        EventSetup := "Bifrost Event Type ori"::"Storage File Arrived ori";
        EventSetup.DeleteSettings('X301');
        LibraryAssert.IsTrue(EventSetup.HasSetupPage('X301'), 'The event has a setup page.');
        EventSetup.OpenSetup('X301');
        EventSetup.GetSettings('X301', Settings);
        LibraryAssert.AreEqual('X301-page', Fixture.ReadText(Settings, 'folder'), 'Folder from the page.');
        LibraryAssert.AreEqual('*.csv', Fixture.ReadText(Settings, 'fileNameFilter'), 'File name filter from the page.');
        EventSetup.DeleteSettings('X301');
        Commit();
    end;

    /// <summary>Fills in the settings page; an invalid filter is refused there as in SetSettings.</summary>
    [ModalPageHandler]
    procedure SetupPageHandler(var SetupPage: TestPage "Storage File Event Setup ori")
    begin
        LibraryAssert.IsTrue(SetupPage.IncludeSubfolders.AsBoolean(), 'New settings include subfolders.');
        asserterror SetupPage.FileNameFilter.SetValue('(*.csv');
        SetupPage.FileNameFilter.SetValue('*.csv');
        SetupPage.Folder.SetValue('X301-page');
        SetupPage.OK().Invoke();
    end;

    local procedure CheckContentType(FileEvent: Codeunit "Storage File Event ori"; Path: Text; Expected: Text)
    var
        Values: JsonObject;
    begin
        FileEvent.BuildValues(Path, 1, Values);
        LibraryAssert.AreEqual(Expected, Fixture.ReadText(Values, 'contentType'), 'Content type of ' + Path);
    end;

    local procedure AssertRefusedSettings(EventSetup: Interface "Bifrost Event Setup ori"; var Settings: JsonObject; ExpectedText: Text)
    begin
        asserterror EventSetup.SetSettings('X301', Settings);
        LibraryAssert.ExpectedErrorCode('Dialog');
        LibraryAssert.IsTrue(GetLastErrorText().Contains(ExpectedText), 'The refusal names ' + ExpectedText);
        Clear(Settings);
    end;

    local procedure InitializeStorage(var Setup: Record "Storage Setup ori")
    var
        MockState: Codeunit "Storage Mock State";
    begin
        Fixture.CleanupStorage('X301');
        MockState.Reset();
        Setup.Init();
        Setup.Code := 'X301';
        Setup."Storage Type" := Setup."Storage Type"::"Test Mock";
        Setup.Enabled := true;
        Setup.Insert();
        Listener.Reset();
    end;

    local procedure AssertSuccess(Response: JsonObject)
    begin
        LibraryAssert.AreEqual('Success', Fixture.ReadText(Response, 'status'), 'Public request succeeds. ' + Fixture.ReadText(Response, 'error'));
    end;

    local procedure CheckMatch(EventSetup: Interface "Bifrost Event Setup ori"; Path: Text; Initial: Boolean; Expected: Boolean)
    var
        MainRecord: RecordRef;
        Values: JsonObject;
        IsMatch: Boolean;
    begin
        Values.Add('path', Path);
        IsMatch := Initial;
        EventSetup.CheckMatch('X301', MainRecord, Values, IsMatch);
        LibraryAssert.AreEqual(Expected, IsMatch, 'File filter: ' + Path);
    end;

    local procedure Import(DefCode: Code[20]; Process: Boolean; FileName: Text) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        Confirmation: Codeunit "Storage Test Confirmation ori";
        Request: JsonObject;
    begin
        Request.Add('dataExchDefCode', DefCode);
        Request.Add('contentBase64', Fixture.Encode('X301,X301-PRIVATE-CELL,10'));
        Request.Add('fileName', FileName);
        Request.Add('process', Process);
        Response := Confirmation.Dispatch(Dispatcher, "Message Type ori"::"DataExchange.Import.Run", Request, 0, Process);
        AssertSuccess(Response);
    end;

    local procedure DeleteEntry(Response: JsonObject)
    var
        Request: JsonObject;
    begin
        Request.Add('entryNo', Fixture.ReadInt(Fixture.Data(Response), 'entryNo'));
        AssertSuccess(Fixture.Dispatch("Message Type ori"::"DataExchange.Entry.Delete", Request));
    end;
}
