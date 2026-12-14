namespace Origo.Bifrost.Attachments.Test;

using Microsoft.EServices.EDocument;
using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.IO;
using System.TestLibraries.Utilities;

/// <summary>
/// #276: DataExchange.Entry.Get, .Process and .Delete act only on a Bifröst entry the caller created, and
/// DataExchange.Entry.List lists only those. Another caller is simulated with the internal caller seam
/// (Architect ruling 14.12.2026); system paths (the marker cascade of the retention policy) stay owner-free.
/// </summary>
codeunit 96291 "DataExch Entry Owner276 ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Fixture: Codeunit "DataExch Fixture ori";
        LibraryAssert: Codeunit "Library Assert";
        UnknownEntryNo: Integer;

    [Test]
    procedure AC1_OtherCaller_GetProcessDelete_AnsweredAsUnknown()
    var
        CallerSeam: Codeunit "DataExch Caller Seam276 ori";
        MessageType: Enum "Message Type ori";
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        // [SCENARIO] AC1: user B's Get, Process and Delete with user A's entryNo answer RecordNotFound like an unknown entry and change nothing.
        // [GIVEN] User A (the test session) imports a file.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(0);
        EntryNo := ImportEntry(DefCode);
        // [WHEN] Another caller sends the three message types with A's entry number.
        CallerSeam.SetCaller(CreateGuid());
        BindSubscription(CallerSeam);
        foreach MessageType in TypesUnderRule() do
            AssertAnsweredAsUnknown(MessageType, EntryNo);
        UnbindSubscription(CallerSeam);
        // [THEN] The entry, its marker, its fields and its processed state are unchanged.
        AssertEntryUnchanged(EntryNo, 6, false);
        LibraryAssert.AreEqual(0, Fixture.TargetCount(EntryNo), 'No target rows were written for the other caller.');
    end;

    [Test]
    procedure AC1_Owner_GetProcessDelete_Succeed()
    var
        DataExch: Record "Data Exch.";
        EntryLink: Record "DataExch Entry Link ori";
        Request: JsonObject;
        Response: JsonObject;
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        // [SCENARIO] AC1: with the seam off, user A's own calls succeed.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(0);
        EntryNo := ImportEntry(DefCode);
        Request.Add('entryNo', EntryNo);

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Entry.Get", Request);
        LibraryAssert.AreEqual('Success', Fixture.ReadText(Response, 'status'), 'Owner Get. ' + Fixture.ReadText(Response, 'error'));
        LibraryAssert.AreEqual(EntryNo, Fixture.ReadInt(Fixture.Data(Response), 'entryNo'), 'Owner Get returns the entry.');
        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Entry.Process", Request);
        LibraryAssert.AreEqual('Success', Fixture.ReadText(Response, 'status'), 'Owner Process. ' + Fixture.ReadText(Response, 'error'));
        LibraryAssert.AreEqual(2, Fixture.TargetCount(EntryNo), 'Owner Process writes both lines.');
        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Entry.Delete", Request);
        LibraryAssert.AreEqual('Success', Fixture.ReadText(Response, 'status'), 'Owner Delete. ' + Fixture.ReadText(Response, 'error'));
        LibraryAssert.IsFalse(DataExch.Get(EntryNo), 'Owner Delete removes the entry.');
        LibraryAssert.IsFalse(EntryLink.Get(EntryNo), 'Owner Delete removes the marker.');
    end;

    [Test]
    procedure AC1_OtherCaller_IncomingEntry_RecordNotFoundBeforeGuard()
    var
        DataExch: Record "Data Exch.";
        IncomingDocument: Record "Incoming Document";
        CallerSeam: Codeunit "DataExch Caller Seam276 ori";
        Request: JsonObject;
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        // [SCENARIO] The owner rule runs before the incoming-document guard, so another caller learns nothing about the entry.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(0);
        EntryNo := ImportEntry(DefCode);
        DataExch.Get(EntryNo);
        DataExch."Incoming Entry No." := IncomingDocument.CreateIncomingDocument('DXO276 incoming', '');
        DataExch.Modify();
        Request.Add('entryNo', EntryNo);
        CallerSeam.SetCaller(CreateGuid());
        BindSubscription(CallerSeam);

        Fixture.AssertRefusal(Fixture.Dispatch("Message Type ori"::"DataExchange.Entry.Delete", Request), 'RecordNotFound', 'entryNo');
        UnbindSubscription(CallerSeam);

        // [THEN] The owner still gets the incoming-document guard (AC4).
        Fixture.AssertRefusal(Fixture.Dispatch("Message Type ori"::"DataExchange.Entry.Delete", Request), 'PreconditionFailed', 'entryNo');
        AssertEntryUnchanged(EntryNo, 6, false);
    end;

    [Test]
    procedure AC2_UnmarkedEntry_RefusedForEveryUser()
    var
        DataExch: Record "Data Exch.";
        CallerSeam: Codeunit "DataExch Caller Seam276 ori";
        MessageType: Enum "Message Type ori";
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        // [SCENARIO] AC2: an entry without the Bifröst marker (as Business Central's own import creates it) is refused by Get, Process and Delete for its creator and for anyone else.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(0);
        DataExch.Init();
        DataExch."Data Exch. Def Code" := DefCode;
        DataExch."File Name" := 'dxo276-native.csv';
        DataExch.Insert(true);
        EntryNo := DataExch."Entry No.";

        foreach MessageType in TypesUnderRule() do
            AssertAnsweredAsUnknown(MessageType, EntryNo);
        CallerSeam.SetCaller(CreateGuid());
        BindSubscription(CallerSeam);
        foreach MessageType in TypesUnderRule() do
            AssertAnsweredAsUnknown(MessageType, EntryNo);
        UnbindSubscription(CallerSeam);

        LibraryAssert.IsTrue(DataExch.Get(EntryNo), 'The unmarked entry stays.');
    end;

    [Test]
    procedure AC2_MarkerRemoved_EntryRefused()
    var
        EntryLink: Record "DataExch Entry Link ori";
        MessageType: Enum "Message Type ori";
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        // [SCENARIO] AC2 edge: the caller's own imported entry is refused once its marker is gone.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(0);
        EntryNo := ImportEntry(DefCode);
        EntryLink.Get(EntryNo);
        EntryLink.Delete(false);

        foreach MessageType in TypesUnderRule() do
            AssertAnsweredAsUnknown(MessageType, EntryNo);
        AssertEntryFields(EntryNo, 6);
    end;

    [Test]
    procedure AC3_List_ShowsOnlyCallersMarkedEntries()
    var
        DataExch: Record "Data Exch.";
        CallerSeam: Codeunit "DataExch Caller Seam276 ori";
        Request: JsonObject;
        DataObject: JsonObject;
        EntryNos: List of [Integer];
        DefCode: Code[20];
        FirstEntryNo: Integer;
        SecondEntryNo: Integer;
    begin
        // [SCENARIO] AC3: Entry.List counts and returns only the caller's marked entries.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(0);
        FirstEntryNo := ImportEntry(DefCode);
        SecondEntryNo := ImportEntry(DefCode);
        DataExch.Init();
        DataExch."Data Exch. Def Code" := DefCode;
        DataExch.Insert(true);
        Request.Add('dataExchDefCode', DefCode);

        DataObject := Fixture.Data(Fixture.Dispatch("Message Type ori"::"DataExchange.Entry.List", Request));
        EntryNos := ListedEntryNos(DataObject);
        LibraryAssert.AreEqual(2, Fixture.ReadInt(DataObject, 'count'), 'count is taken after the owner filter.');
        LibraryAssert.AreEqual(2, EntryNos.Count(), 'Only the two marked entries are listed.');
        LibraryAssert.IsTrue(EntryNos.Contains(FirstEntryNo) and EntryNos.Contains(SecondEntryNo), 'Both of the caller''s entries are listed.');
        LibraryAssert.IsFalse(EntryNos.Contains(DataExch."Entry No."), 'The unmarked entry is left out.');

        // [WHEN] Another caller lists the same definition.
        CallerSeam.SetCaller(CreateGuid());
        BindSubscription(CallerSeam);
        DataObject := Fixture.Data(Fixture.Dispatch("Message Type ori"::"DataExchange.Entry.List", Request));
        UnbindSubscription(CallerSeam);
        LibraryAssert.AreEqual(0, Fixture.ReadInt(DataObject, 'count'), 'Another caller sees none of them.');
        LibraryAssert.AreEqual(0, ListedEntryNos(DataObject).Count(), 'Another caller gets an empty page.');

        // [THEN] Paging applies to the filtered set.
        Request.Add('skip', 1);
        DataObject := Fixture.Data(Fixture.Dispatch("Message Type ori"::"DataExchange.Entry.List", Request));
        LibraryAssert.AreEqual(2, Fixture.ReadInt(DataObject, 'count'), 'count stays the unpaged filtered total.');
        LibraryAssert.AreEqual(1, ListedEntryNos(DataObject).Count(), 'skip 1 leaves one of the two entries.');
    end;

    [Test]
    procedure AC4_MarkerCascade_RemovesAnotherUsersEntry()
    var
        DataExch: Record "Data Exch.";
        EntryLink: Record "DataExch Entry Link ori";
        CallerSeam: Codeunit "DataExch Caller Seam276 ori";
        DefCode: Code[20];
        EntryNo: Integer;
    begin
        // [SCENARIO] AC4: the retention policy deletes marker rows with triggers; that system path stays owner-free
        // and removes the entry and its fields even when the running user did not create it.
        Fixture.InitializeStorage();
        DefCode := Fixture.CreateImportDefinition(0);
        EntryNo := ImportEntry(DefCode);
        CallerSeam.SetCaller(CreateGuid());
        BindSubscription(CallerSeam);

        EntryLink.Get(EntryNo);
        EntryLink.Delete(true);
        UnbindSubscription(CallerSeam);

        LibraryAssert.IsFalse(DataExch.Get(EntryNo), 'The cascade removes the entry.');
        AssertEntryFields(EntryNo, 0);
    end;

    local procedure TypesUnderRule() Types: List of [Enum "Message Type ori"]
    begin
        Types.Add("Message Type ori"::"DataExchange.Entry.Get");
        Types.Add("Message Type ori"::"DataExchange.Entry.Process");
        Types.Add("Message Type ori"::"DataExchange.Entry.Delete");
    end;

    local procedure TypeName(MessageType: Enum "Message Type ori"): Text
    begin
        exit(MessageType.Names().Get(MessageType.Ordinals().IndexOf(MessageType.AsInteger())));
    end;

    local procedure ImportEntry(DefCode: Code[20]): Integer
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        Request.Add('dataExchDefCode', DefCode);
        Request.Add('contentBase64', Fixture.Encode(Fixture.TwoLineCsv(false)));
        Request.Add('fileName', 'dxo276.csv');
        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Import.Run", Request);
        LibraryAssert.AreEqual('Success', Fixture.ReadText(Response, 'status'), 'The import succeeds. ' + Fixture.ReadText(Response, 'error'));
        exit(Fixture.ReadInt(Fixture.Data(Response), 'entryNo'));
    end;

    /// <summary>The refusal must equal the answer for a number that does not exist: same code, parameter, expected and next step, and the same text apart from the number.</summary>
    local procedure AssertAnsweredAsUnknown(MessageType: Enum "Message Type ori"; EntryNo: Integer)
    var
        Request: JsonObject;
        Refusal: JsonObject;
        Unknown: JsonObject;
        PropertyName: Text;
    begin
        if UnknownEntryNo = 0 then
            UnknownEntryNo := 2147483001;
        Request.Add('entryNo', EntryNo);
        Refusal := Fixture.Dispatch(MessageType, Request);
        Clear(Request);
        Request.Add('entryNo', UnknownEntryNo);
        Unknown := Fixture.Dispatch(MessageType, Request);

        Fixture.AssertRefusal(Refusal, 'RecordNotFound', 'entryNo');
        foreach PropertyName in 'status,code,parameter,expected,nextStep'.Split(',') do
            LibraryAssert.AreEqual(Fixture.ReadText(Unknown, PropertyName), Fixture.ReadText(Refusal, PropertyName), TypeName(MessageType) + ' ' + PropertyName + ' matches an unknown entry.');
        LibraryAssert.AreEqual(
            Fixture.ReadText(Unknown, 'error').Replace(Format(UnknownEntryNo, 0, 9), '#'),
            Fixture.ReadText(Refusal, 'error').Replace(Format(EntryNo, 0, 9), '#'),
            TypeName(MessageType) + ' error text matches an unknown entry.');
        LibraryAssert.AreEqual(Format(EntryNo, 0, 9), Fixture.ReadText(Refusal, 'received'), TypeName(MessageType) + ' received echoes the request only.');
    end;

    local procedure AssertEntryUnchanged(EntryNo: Integer; ExpectedFields: Integer; ExpectedProcessed: Boolean)
    var
        DataExch: Record "Data Exch.";
        EntryLink: Record "DataExch Entry Link ori";
    begin
        LibraryAssert.IsTrue(DataExch.Get(EntryNo), 'The entry stays.');
        LibraryAssert.IsTrue(EntryLink.Get(EntryNo), 'The marker stays.');
        LibraryAssert.AreEqual(ExpectedProcessed, EntryLink.Processed, 'The processed state is unchanged.');
        AssertEntryFields(EntryNo, ExpectedFields);
    end;

    local procedure AssertEntryFields(EntryNo: Integer; Expected: Integer)
    var
        DataExchField: Record "Data Exch. Field";
    begin
        DataExchField.SetRange("Data Exch. No.", EntryNo);
        LibraryAssert.AreEqual(Expected, DataExchField.Count(), 'Parsed field count of the entry.');
    end;

    local procedure ListedEntryNos(DataObject: JsonObject) EntryNos: List of [Integer]
    var
        Entry: JsonToken;
    begin
        foreach Entry in Fixture.ReadArray(DataObject, 'entries') do
            EntryNos.Add(Fixture.ReadInt(Entry.AsObject(), 'entryNo'));
    end;
}
