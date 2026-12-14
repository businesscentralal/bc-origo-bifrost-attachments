namespace Origo.Bifrost.Attachments.Test;

using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.ExternalFileStorage;
using System.IO;
using System.TestLibraries.Utilities;
using System.Text;

/// <summary>Story #282: public-dispatcher list, external delete and Omit Commit contracts.</summary>
codeunit 96290 "Storage List 282 Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Fixture: Codeunit "DataExch Fixture ori";
        State: Codeunit "Storage Mock State";
        External: Codeunit "Storage External 282 ori";

    /// <summary>AC1: root and folder listing, optional name filter, ordering, cap and relative paths.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC01_ListVariants()
    var
        Request: JsonObject;
        DataObject: JsonObject;
        Entries: JsonArray;
        Token: JsonToken;
        LanguageId: Integer;
        PreviousLanguage: Integer;
    begin
        // [GIVEN] One level of files and one child; no time-sensitive fixture.
        PreviousLanguage := GlobalLanguage();
        for LanguageId := 1033 to 1039 do
            if LanguageId in [1033, 1039] then begin
                GlobalLanguage(LanguageId);
                Initialize();
                State.PutFile('z.txt', 'eg==');
                State.PutFile('a.csv', 'YQ==');
                State.PutFile('folder/b.csv', 'Yg==');
                State.PutFile('folder/a.TXT', 'YQ==');
                State.PutFile('folder/child/hidden.csv', 'aA==');
                // [WHEN] Each combination of path and filter is sent.
                Request := ListRequest('', '');
                DataObject := Fixture.Data(Dispatch("Message Type ori"::"Storage.File.List", Request, true));
                Entries := Fixture.ReadArray(DataObject, 'entries');
                Assert.AreEqual(2, Entries.Count(), 'Root lists one level.');
                Entries.Get(0, Token);
                Assert.AreEqual('a.csv', Fixture.ReadText(Token.AsObject(), 'path'), 'Root path is reusable.');
                Request := ListRequest('', '*.CSV');
                Assert.AreEqual(1, ListCount(Request), 'Filter is case insensitive.');
                Request := ListRequest('folder', '');
                Assert.AreEqual(2, ListCount(Request), 'Path lists one level.');
                Request := ListRequest('folder', '*.csv|*.txt');
                Request.Add('maxEntries', 1);
                DataObject := Fixture.Data(Dispatch("Message Type ori"::"Storage.File.List", Request, true));
                Entries := Fixture.ReadArray(DataObject, 'entries');
                Assert.AreEqual(1, Entries.Count(), 'Cap applies after matching.');
                Entries.Get(0, Token);
                Assert.AreEqual('folder/a.TXT', Fixture.ReadText(Token.AsObject(), 'path'), 'Sort before cap.');
                Assert.IsTrue(Fixture.ReadBool(DataObject, 'truncated'), 'Matching entries omitted.');
                Request := ListRequest('folder', '*.none');
                Assert.AreEqual(0, ListCount(Request), 'No matches succeeds.');
                Request := ListRequest('folder', '   ');
                Assert.AreEqual(2, ListCount(Request), 'Blank filter means all.');
                Cleanup('');
            end;
        GlobalLanguage(PreviousLanguage);
    end;

    /// <summary>AC2: the runtime rejects malformed filter syntax before connector access.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC02_InvalidFilter()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        // [GIVEN] A connector whose list calls are counted.
        Initialize();
        Request := ListRequest('', 'a&');
        // [WHEN] BC parses the incomplete conjunction.
        Response := Dispatch("Message Type ori"::"Storage.File.List", Request, true);
        // [THEN] Collected refusal, guidance, no provider call and no entries.
        AssertRefused(Response, 'InvalidParameter');
        Assert.AreEqual(0, State.GetListCalls(), 'Invalid filter never calls connector.');
        Assert.IsFalse(Response.Contains('data'), 'Nothing listed.');
        Cleanup('');
    end;

    /// <summary>AC1/AC7: explicit bounds and invalid JSON values do not silently default.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC01_MaxEntriesValidation()
    var
        Request: JsonObject;
        Response: JsonObject;
        RawValue: Text;
        InvalidValues: List of [Text];
    begin
        // [GIVEN] Values outside the contract and values of the wrong JSON type.
        Initialize();
        InvalidValues.AddRange('0', '-1', '10001', '1.5', '"1"', 'null', 'true', '{}', '[]', '999999999999999999');
        foreach RawValue in InvalidValues do begin
            Request.ReadFrom('{"storageCode":"BIFT-282","maxEntries":' + RawValue + '}');
            // [WHEN] The request is dispatched.
            Response := Dispatch("Message Type ori"::"Storage.File.List", Request, true);
            // [THEN] Every invalid cap is InvalidParameter and no listing occurs.
            AssertRefused(Response, 'InvalidParameter');
        end;
        Assert.AreEqual(0, State.GetListCalls(), 'Invalid caps never call connector.');
        Request := ListRequest('', '');
        Request.Add('maxEntries', 10000);
        Assert.AreEqual(0, ListCount(Request), 'Upper bound is valid.');
        Cleanup('');
    end;

    /// <summary>AC7: omission returns more than 1000 matches, and provider truncation is observable.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC07_UncappedAndProviderTruncation()
    var
        Request: JsonObject;
        DataObject: JsonObject;
        Index: Integer;
    begin
        // [GIVEN] More than the withdrawn default of 1000 files.
        Initialize();
        for Index := 1 to 1001 do
            State.PutFile(Format(Index, 0, 9) + '.csv', 'eA==');
        Request.Add('storageCode', 'BIFT-282');
        // [WHEN] Neither new parameter is supplied.
        DataObject := Fixture.Data(Dispatch("Message Type ori"::"Storage.File.List", Request, true));
        // [THEN] All entries remain available and complete.
        Assert.AreEqual(1001, Fixture.ReadArray(DataObject, 'entries').Count(), 'No cap when omitted.');
        Assert.IsFalse(Fixture.ReadBool(DataObject, 'truncated'), 'Complete legacy listing.');
        External.Configure(false, true);
        DataObject := Fixture.Data(Dispatch("Message Type ori"::"Storage.File.List", Request, true));
        Assert.IsTrue(Fixture.ReadBool(DataObject, 'truncated'), 'Provider guard is not hidden.');
        Cleanup('');
    end;

    /// <summary>AC3: the listed relative path can be imported and deleted unchanged.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC03_ImportListedPathThenDelete()
    var
        Request: JsonObject;
        Entries: JsonArray;
        Token: JsonToken;
        DefCode: Code[20];
        ListedPath: Text;
    begin
        // [GIVEN] An import definition and a stored CSV.
        Initialize();
        DefCode := Fixture.CreateImportDefinition(0);
        SeedCsv('folder/input.csv');
        Request := ListRequest('folder', '*.CSV');
        Entries := Fixture.ReadArray(Fixture.Data(Dispatch("Message Type ori"::"Storage.File.List", Request, true)), 'entries');
        Entries.Get(0, Token);
        ListedPath := Fixture.ReadText(Token.AsObject(), 'path');
        // [WHEN] Import and delete use the returned path unchanged.
        Request := ImportRequest(DefCode, ListedPath);
        Fixture.Data(Dispatch("Message Type ori"::"DataExchange.Import.Run", Request, true));
        Request := ListRequest(ListedPath, '');
        Fixture.Data(Dispatch("Message Type ori"::"Storage.File.Delete", Request, true));
        // [THEN] One entry exists and the provider file is gone.
        Assert.AreEqual(1, EntryCount(DefCode), 'Import entry retained.');
        Assert.IsFalse(State.HasFile(ListedPath), 'Listed path deleted.');
        Cleanup(DefCode);
    end;

    /// <summary>AC4: an external provider refusal answers Error without raising or deleting.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC04_DeleteRefusal()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        // [GIVEN] A non-transactional connector configured to refuse deletion.
        Initialize();
        State.PutFile('input.csv', 'eA==');
        External.Configure(true, false);
        Request := ListRequest('input.csv', '');
        // [WHEN] Delete runs through the dispatcher.
        Response := Dispatch("Message Type ori"::"Storage.File.Delete", Request, true);
        // [THEN] It answers rather than raising and leaves provider state intact.
        Assert.AreEqual('Error', Fixture.ReadText(Response, 'status'), 'Delete answers an error.');
        Assert.IsTrue(State.HasFile('input.csv'), 'Refusal preserves file.');
        Cleanup('');
    end;

    /// <summary>AC5: a raised failure before delete rolls back the import and preserves the file.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC05_FailureBeforeDelete()
    begin
        CheckChain(true, false);
    end;

    /// <summary>AC5: successful chain reaches delete last.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC05_DeleteLast()
    begin
        CheckChain(false, false);
    end;

    /// <summary>AC5/scope 4: external deletion survives a later BC rollback.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC05_DeleteSurvivesRollback()
    begin
        CheckChain(false, true);
    end;

    /// <summary>AC6: both endpoints refuse process under Omit Commit and still process outside it.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC06_ProcessTransactionBoundary()
    var
        Session: Record "Storage Upload Session ori";
        Chunk: Record "Storage Upload Chunk ori";
        Base64: Codeunit "Base64 Convert";
        Request: JsonObject;
        Response: JsonObject;
        DataObject: JsonObject;
        DefCode: Code[20];
        UploadId: Guid;
        PreviousLanguage: Integer;
        LanguageId: Integer;
    begin
        // [GIVEN] A real CSV reader; tests do not depend on the clock.
        PreviousLanguage := GlobalLanguage();
        for LanguageId := 1033 to 1039 do
            if LanguageId in [1033, 1039] then begin
                GlobalLanguage(LanguageId);
                Initialize();
                DefCode := Fixture.CreateImportDefinition(0);
                Fixture.UseIntermediateTable(DefCode);
                SeedCsv('input.csv');
                Request := ImportRequest(DefCode, 'input.csv');
                Request.Add('process', true);
                // [WHEN] Storage import attempts isolated processing in a caller-owned transaction.
                Response := Dispatch("Message Type ori"::"DataExchange.Import.Run", Request, true);
                // [THEN] Nothing was written. Outside Omit Commit the import is still processed.
                AssertRefused(Response, 'PreconditionFailed');
                Assert.AreEqual(0, EntryCount(DefCode), 'No import before refusal.');
                DataObject := Fixture.Data(Dispatch("Message Type ori"::"DataExchange.Import.Run", Request, false));
                Assert.IsTrue(DataObject.Contains('processResult'), 'Existing isolated processing ran.');
                Clear(Request);
                Request.Add('fileName', 'BIFT-282.csv');
                DataObject := Fixture.Data(Dispatch("Message Type ori"::"Storage.Upload.Begin", Request, true));
                Evaluate(UploadId, Fixture.ReadText(DataObject, 'uploadId'));
                Clear(Request);
                Request.Add('uploadId', Format(UploadId, 0, 4));
                Request.Add('sequence', 1);
                Request.Add('contentBase64', Base64.ToBase64(Fixture.TwoLineCsv(false), TextEncoding::UTF8));
                Fixture.Data(Dispatch("Message Type ori"::"Storage.Upload.Append", Request, true));
                Clear(Request);
                Request.Add('uploadId', Format(UploadId, 0, 4));
                Request.Add('dataExchDefCode', DefCode);
                Request.Add('process', true);
                Response := Dispatch("Message Type ori"::"Storage.Upload.CommitToDataExchange", Request, true);
                AssertRefused(Response, 'PreconditionFailed');
                Session.Get(UploadId);
                Assert.AreEqual(Session.Status::Open, Session.Status, 'Refused upload remains Open.');
                Chunk.SetRange("Upload Id", UploadId);
                Assert.AreEqual(1, Chunk.Count(), 'Chunks retained for retry.');
                Assert.AreEqual(1, EntryCount(DefCode), 'Refusal creates no second entry.');
                DataObject := Fixture.Data(Dispatch("Message Type ori"::"Storage.Upload.CommitToDataExchange", Request, false));
                Assert.IsTrue(DataObject.Contains('processResult'), 'Retry processes outside Omit Commit.');
                Session.Get(UploadId);
                Assert.AreEqual(Session.Status::Committed, Session.Status, 'Retry commits upload.');
                Assert.IsTrue(Chunk.IsEmpty(), 'Retry consumes chunks.');
                Session.Delete(true);
                Cleanup(DefCode);
            end;
        GlobalLanguage(PreviousLanguage);
    end;

    /// <summary>AC1: the real production adapter exposes the 1000-page guard.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC01_ProductionPageGuard()
    var
        Setup: Record "Storage Setup ori";
        Platform: Codeunit "Storage Platform Fake ori";
        Request: JsonObject;
        DataObject: JsonObject;
    begin
        // [GIVEN] A registered platform connector whose pagination never finishes.
        Initialize();
        Setup.Get('BIFT-282');
        Setup."Storage Type" := Setup."Storage Type"::"External File Storage";
        Setup.Connector := Enum::"Ext. File Storage Connector"::"Interface Test ori";
        Setup."File Account Id" := CreateGuid();
        Setup.Modify();
        Platform.SetIncompleteListing(true);
        Request := ListRequest('', '');
        // [WHEN] Listing runs through the production External File Storage adapter.
        DataObject := Fixture.Data(Dispatch("Message Type ori"::"Storage.File.List", Request, true));
        // [THEN] It stops at the existing guard and reports incomplete results.
        Assert.AreEqual(1000, Platform.GetListingCalls(), 'Page guard stops provider calls.');
        Assert.IsTrue(Fixture.ReadBool(DataObject, 'truncated'), 'Incomplete provider listing.');
        Platform.SetIncompleteListing(false);
        DataObject := Fixture.Data(Dispatch("Message Type ori"::"Storage.File.List", Request, true));
        Assert.IsFalse(Fixture.ReadBool(DataObject, 'truncated'), 'Subsequent complete listing resets state.');
        Cleanup('');
    end;

    local procedure CheckChain(FailBefore: Boolean; FailAfter: Boolean)
    var
        Definition: Record "Data Exch. Def";
        Chain: Codeunit "Storage Chain 282 ori";
        DefCode: Code[20];
    begin
        // [GIVEN] Committed fixtures, so the tested transaction contains only per-file work.
        Initialize();
        DefCode := Fixture.CreateImportDefinition(0);
        SeedCsv('input.csv');
        Definition.Get(DefCode);
        Chain.Configure(FailBefore, FailAfter);
        Commit();
        // [WHEN] Public dispatcher imports, optionally fails, then deletes last.
        if FailBefore or FailAfter then begin
            asserterror Chain.Run(Definition);
            Assert.ExpectedError('BIFT-282 raised chain failure');
            Assert.AreEqual(0, EntryCount(DefCode), 'Raised failure rolls back the import.');
        end else begin
            Chain.Run(Definition);
            Assert.AreEqual(1, EntryCount(DefCode), 'Successful import persists.');
        end;
        // [THEN] External state reflects whether the delete was reached, independently of rollback.
        Assert.AreEqual(FailBefore, State.HasFile('input.csv'), 'Delete reached only after earlier work.');
        Cleanup(DefCode);
    end;

    local procedure Initialize()
    var
        Setup: Record "Storage Setup ori";
    begin
        State.Reset();
        External.Configure(false, false);
        Fixture.CleanupStorage('BIFT-282');
        Setup.Init();
        Setup.Code := 'BIFT-282';
        Setup.Description := 'BIFT-282 external test';
        Setup."Storage Type" := Setup."Storage Type"::"External 282";
        Setup.Enabled := true;
        Setup.Insert();
    end;

    local procedure Cleanup(DefCode: Code[20])
    begin
        if DefCode <> '' then
            CleanupDefinition(DefCode);
        Fixture.CleanupStorage('BIFT-282');
        External.Configure(false, false);
        State.Reset();
        Commit();
    end;

    local procedure SeedCsv(Path: Text)
    var
        Base64: Codeunit "Base64 Convert";
    begin
        State.PutFile(Path, Base64.ToBase64(Fixture.TwoLineCsv(false), TextEncoding::UTF8));
    end;

    local procedure EntryCount(DefCode: Code[20]): Integer
    var
        Entry: Record "Data Exch.";
    begin
        Entry.SetRange("Data Exch. Def Code", DefCode);
        exit(Entry.Count());
    end;

    local procedure ListRequest(Path: Text; NameFilter: Text) Request: JsonObject
    begin
        Request.Add('storageCode', 'BIFT-282');
        if Path <> '' then
            Request.Add('path', Path);
        if NameFilter <> '' then
            Request.Add('nameFilter', NameFilter);
    end;

    local procedure ImportRequest(DefCode: Code[20]; Path: Text) Request: JsonObject
    begin
        Request := ListRequest(Path, '');
        Request.Add('dataExchDefCode', DefCode);
    end;

    local procedure ListCount(Request: JsonObject): Integer
    begin
        exit(Fixture.ReadArray(Fixture.Data(Dispatch("Message Type ori"::"Storage.File.List", Request, true)), 'entries').Count());
    end;

    local procedure Dispatch(MessageType: Enum "Message Type ori"; Request: JsonObject; OmitCommit: Boolean): JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        Confirmation: Codeunit "Storage Test Confirmation ori";
    begin
        exit(Confirmation.Dispatch(Dispatcher, MessageType, Request, 0, not OmitCommit));
    end;

    local procedure AssertRefused(Response: JsonObject; Code: Text)
    begin
        Assert.AreEqual('Error', Fixture.ReadText(Response, 'status'), 'Expected refusal.');
        Assert.AreEqual(Code, Fixture.ReadText(Response, 'code'), 'Stable refusal code.');
        Assert.IsTrue(Fixture.ReadText(Response, 'nextStep') <> '', 'Actionable next step.');
    end;
    local procedure CleanupDefinition(DefCode: Code[20])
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
