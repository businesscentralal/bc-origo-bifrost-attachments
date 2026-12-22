namespace Origo.Bifrost.Attachments.Test;

using Microsoft.Foundation.Attachment;
using Microsoft.Foundation.Company;
using Microsoft.Sales.Customer;
using Origo.Bifrost;
using System.IO;
using System.TestLibraries.Utilities;

/// <summary>
/// Story #303: lineFilters of DataExchange.Export.Run and the checks of the line definitions that
/// writing codeunit 1283 Export Generic XML writes besides the one that is run. Every scenario builds its
/// own XML definition and records and goes through the public dispatcher.
/// </summary>
codeunit 96299 "DataExch Line Filter 303 ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Fixture: Codeunit "DataExch Fixture ori";
        LibraryAssert: Codeunit "Library Assert";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        HeaderTok: Label 'AHEADER', Locked = true;
        Header2Tok: Label 'BHEADER', Locked = true;
        LineTok: Label 'LINE', Locked = true;
        ExtraTok: Label 'XEXTRA', Locked = true;
        CodeViewTok: Label 'WHERE(Code=FILTER(%1))', Locked = true;
        CustomerViewTok: Label 'WHERE(No.=FILTER(%1))', Locked = true;
        LineFiltersTok: Label 'lineFilters', Locked = true;
        HeaderPathTok: Label '/Invoice/%1', Locked = true;

    /// <summary>AC01: a header line on another table exports the record its item selects.</summary>
    [Test]
    procedure Scenario_AC01_HeaderFilter()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        Prepare(Request);
        AddTargets('H1|H2|H3');
        AddItem(Request, HeaderTok, StrSubstNo(CodeViewTok, 'H2'));

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);

        LibraryAssert.AreEqual('H2', HeaderNo(Response), 'The selected header record.');
        LibraryAssert.AreEqual(2, NodeCount(Response, '/Invoice/Line'), 'Both selected lines.');
    end;

    /// <summary>AC02: a header line on the main table takes the first record of the main selection.</summary>
    [Test]
    procedure Scenario_AC02_SameTable()
    var
        Earlier: Record Customer;
        Request: JsonObject;
        Response: JsonObject;
        DefCode: Code[20];
        CustomerNos: List of [Code[20]];
        First: Code[20];
    begin
        // An earlier customer outside the selection would be the header without the fix.
        if not Earlier.Get('0') then begin
            Earlier.Init();
            Earlier."No." := '0';
            Earlier.Insert();
        end;
        DefCode := CreateDefinition(Database::Customer, Earlier.FieldNo("No."));
        CustomerNos := NewRequest(Request, DefCode);
        First := CustomerNos.Get(1);
        if CustomerNos.Get(2) < First then
            First := CustomerNos.Get(2);

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);

        LibraryAssert.AreEqual(First, HeaderNo(Response), 'The first record of the selection.');
        LibraryAssert.AreEqual(2, NodeCount(Response, '/Invoice/Line'), 'Both selected lines.');
    end;

    /// <summary>AC03: a header line without an item on another table with two records is refused.</summary>
    [Test]
    procedure Scenario_AC03_Unfiltered()
    var
        Request: JsonObject;
    begin
        Prepare(Request);
        AddTargets('H1|H2');
        AssertRefused(Request, 'PreconditionFailed', 'lineFilters');
    end;

    /// <summary>AC04: a header line whose item matches two records is refused.</summary>
    [Test]
    procedure Scenario_AC04_TwoHeaders()
    var
        Request: JsonObject;
    begin
        Prepare(Request);
        AddTargets('H1|H2|H3');
        AddItem(Request, HeaderTok, StrSubstNo(CodeViewTok, 'H1|H2'));
        AssertRefused(Request, 'PreconditionFailed', 'lineFilters');
    end;

    /// <summary>AC05: an item that matches no record is refused, for a header and for a Detail line.</summary>
    [Test]
    procedure Scenario_AC05_NoMatch()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := Prepare(Request);
        AddTargets('H1');
        AddItem(Request, HeaderTok, StrSubstNo(CodeViewTok, 'NONE'));
        AssertRefused(Request, 'PreconditionFailed', 'lineFilters');

        AddLine(DefCode, ExtraTok, 0, '/Invoice', '/Extra/No', Database::Customer, CustomerNoField());
        Request.Remove(LineFiltersTok);
        AddItem(Request, ExtraTok, StrSubstNo(CustomerViewTok, 'ZZNONE303'));
        AssertRefused(Request, 'PreconditionFailed', 'lineFilters');
    end;

    /// <summary>AC06: a header line without an item exports the record of a table that holds one record.</summary>
    [Test]
    procedure Scenario_AC06_OneRecord()
    var
        CompanyInformation: Record "Company Information";
        Request: JsonObject;
        Response: JsonObject;
        DefCode: Code[20];
    begin
        CompanyInformation.Get();
        CompanyInformation.Name := 'Test 303';
        CompanyInformation.Modify();
        DefCode := CreateDefinition(Database::"Company Information", CompanyInformation.FieldNo(Name));
        NewRequest(Request, DefCode);

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);

        LibraryAssert.AreEqual('Test 303', HeaderNo(Response), 'The only record.');
    end;

    /// <summary>AC07: a grouped header line whose records form one group is exported.</summary>
    [Test]
    procedure Scenario_AC07_OneGroup()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        AddGrouping(Prepare(Request));
        AddTarget('H1', 'SAME');
        AddTarget('H2', 'SAME');
        AddTarget('H3', 'OTHER');
        AddItem(Request, HeaderTok, StrSubstNo(CodeViewTok, 'H1|H2'));

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);

        LibraryAssert.AreEqual('H1', HeaderNo(Response), 'The first record of the group.');
    end;

    /// <summary>AC08: a grouped header line whose records form two groups is refused.</summary>
    [Test]
    procedure Scenario_AC08_TwoGroups()
    var
        Request: JsonObject;
    begin
        AddGrouping(Prepare(Request));
        AddTarget('H1', 'SAME');
        AddTarget('H2', 'SAME');
        AddTarget('H3', 'OTHER');
        AddItem(Request, HeaderTok, StrSubstNo(CodeViewTok, 'H1|H2|H3'));
        AssertRefused(Request, 'PreconditionFailed', 'lineFilters');
    end;

    /// <summary>AC09: a further Detail line with an item exports only the matching rows.</summary>
    [Test]
    procedure Scenario_AC09_DetailFilter()
    var
        Request: JsonObject;
        Response: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := CreateDefinition(Database::"Company Information", CompanyNameField());
        AddLine(DefCode, ExtraTok, 0, '/Invoice', '/Extra/No', Database::"DataExch Test Target ori", TargetCodeField());
        NewRequest(Request, DefCode);
        AddTargets('D1|D2|D3');
        AddItem(Request, ExtraTok, StrSubstNo(CodeViewTok, 'D1|D3'));

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);

        LibraryAssert.AreEqual(2, NodeCount(Response, '/Invoice/Extra'), 'Only the matching rows.');
        LibraryAssert.AreEqual(1, NodeCount(Response, '/Invoice/Extra[No="D1"]'), 'D1.');
        LibraryAssert.AreEqual(1, NodeCount(Response, '/Invoice/Extra[No="D3"]'), 'D3.');
    end;

    /// <summary>AC10: lineFilters that is not an array is refused.</summary>
    [Test]
    procedure Scenario_AC10_NotArray()
    var
        Request: JsonObject;
        Filters: JsonObject;
    begin
        Prepare(Request);
        Request.Add(LineFiltersTok, 'HEADER');
        AssertRefused(Request, 'InvalidParameterFormat', 'lineFilters');
        Request.Replace(LineFiltersTok, Filters);
        AssertRefused(Request, 'InvalidParameterFormat', 'lineFilters');
    end;

    /// <summary>AC11: an empty lineFilters array is refused.</summary>
    [Test]
    procedure Scenario_AC11_EmptyArray()
    var
        Request: JsonObject;
        Filters: JsonArray;
    begin
        Prepare(Request);
        Request.Add(LineFiltersTok, Filters);
        AssertRefused(Request, 'InvalidParameterFormat', 'lineFilters');
    end;

    /// <summary>AC12: an item with a missing, null or empty lineDef is refused; a value of another form is not coerced.</summary>
    [Test]
    procedure Scenario_AC12_NoLineDef()
    var
        Request: JsonObject;
    begin
        Prepare(Request);
        CheckItemValues(Request, 'lineDef', 'tableView', StrSubstNo(CodeViewTok, 'H1'));
        SetRawItem(Request, '{"lineDef":"ABCDEFGHIJKLMNOPQRSTU","tableView":"WHERE(Code=FILTER(H1))"}');
        AssertRefused(Request, 'InvalidParameterFormat', 'lineFilters');
    end;

    /// <summary>AC13: an item with a missing, null or empty tableView is refused; a value of another form is not coerced.</summary>
    [Test]
    procedure Scenario_AC13_NoView()
    var
        Request: JsonObject;
    begin
        Prepare(Request);
        CheckItemValues(Request, 'tableView', 'lineDef', HeaderTok);
    end;

    /// <summary>AC14: an item naming a line without a mapping is refused, also when the mapping has table 0.</summary>
    [Test]
    procedure Scenario_AC14_UnknownLine()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := Prepare(Request);
        AddItem(Request, 'NOLINE', StrSubstNo(CodeViewTok, 'H1'));
        AssertRefused(Request, 'PreconditionFailed', 'lineFilters');

        AddLine(DefCode, ExtraTok, 0, '/Invoice', '/Extra/No', 0, 1);
        Request.Remove(LineFiltersTok);
        AddItem(Request, ExtraTok, StrSubstNo(CodeViewTok, 'H1'));
        AssertRefused(Request, 'PreconditionFailed', 'lineFilters');
    end;

    /// <summary>AC15: an item naming the line that is run is refused.</summary>
    [Test]
    procedure Scenario_AC15_MainLine()
    var
        Request: JsonObject;
    begin
        Prepare(Request);
        AddItem(Request, LineTok, StrSubstNo(CustomerViewTok, 'X'));
        AssertRefused(Request, 'InvalidParameter', 'lineFilters');
    end;

    /// <summary>AC16: two items for the same line are refused; the code is compared as Business Central compares it.</summary>
    [Test]
    procedure Scenario_AC16_Duplicate()
    var
        Request: JsonObject;
    begin
        Prepare(Request);
        AddItem(Request, HeaderTok, StrSubstNo(CodeViewTok, 'H1'));
        AddItem(Request, LowerCase(HeaderTok), StrSubstNo(CodeViewTok, 'H1'));
        AssertRefused(Request, 'InvalidParameter', 'lineFilters');
    end;

    /// <summary>AC17: two further lines on one table with different views are refused.</summary>
    [Test]
    procedure Scenario_AC17_SharedTable()
    var
        Request: JsonObject;
    begin
        PrepareShared(Request);
        AddItem(Request, HeaderTok, StrSubstNo(CodeViewTok, 'H1'));
        AddItem(Request, Header2Tok, StrSubstNo(CodeViewTok, 'H2'));
        AssertRefused(Request, 'InvalidParameter', 'lineFilters');
    end;

    /// <summary>Change 2.2: two further lines on one table with the same view are both filtered.</summary>
    [Test]
    procedure Scenario_SharedSame()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        PrepareShared(Request);
        AddItem(Request, HeaderTok, StrSubstNo(CodeViewTok, 'H2'));
        AddItem(Request, Header2Tok, StrSubstNo(CodeViewTok, 'H2'));

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);

        LibraryAssert.AreEqual('H2', HeaderNo(Response), 'The first header line.');
        LibraryAssert.AreEqual(1, NodeCount(Response, '/Invoice/Party[No="H2"]'), 'The second header line.');
    end;

    /// <summary>Change 2.2: an item for only one of two further lines on one table is refused.</summary>
    [Test]
    procedure Scenario_SharedOne()
    var
        Request: JsonObject;
    begin
        PrepareShared(Request);
        AddItem(Request, HeaderTok, StrSubstNo(CodeViewTok, 'H1'));
        AssertRefused(Request, 'InvalidParameter', 'lineFilters');
    end;

    /// <summary>AC18: an unknown field in the tableView of an item is refused and names lineFilters.</summary>
    [Test]
    procedure Scenario_AC18_UnknownField()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        Prepare(Request);
        AddTargets('H1');
        AddItem(Request, HeaderTok, 'WHERE(NoSuchField303=FILTER(X))');

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);

        LibraryAssert.AreEqual('InvalidFilterField', Fixture.ReadText(Response, 'code'), 'code.');
        LibraryAssert.AreEqual(LineFiltersTok, Fixture.ReadText(Response, 'parameter'), 'parameter.');
    end;

    /// <summary>AC19 and AC22: a writer that ignores the table filters is refused and leaves no entry.</summary>
    [Test]
    procedure Scenario_AC19_Writer()
    var
        Request: JsonObject;
    begin
        PrepareWriter(Request);
        AddItem(Request, HeaderTok, StrSubstNo(CodeViewTok, 'H1'));
        AssertRefused(Request, 'PreconditionFailed', 'lineFilters');
        ResetWriter();
    end;

    /// <summary>AC22: the refused call leaves no Data Exch. entry.</summary>
    [Test]
    procedure Scenario_AC22_NoEntry()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := PrepareWriter(Request);
        AddItem(Request, HeaderTok, StrSubstNo(CodeViewTok, 'H1'));
        AssertRefused(Request, 'PreconditionFailed', 'lineFilters');
        ResetWriter();
        LibraryAssert.AreEqual(0, EntryCount(DefCode), 'No entry.');
    end;

    /// <summary>AC20: read permission is needed on the table of a header line without an item.</summary>
    [Test]
    [TestPermissions(TestPermissions::Restrictive)]
    procedure Scenario_AC20_HeaderNoRead()
    var
        Request: JsonObject;
        Response: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := CreatePermissionDefinition(Request, 1);
        Commit();
        SetExportPermissions();

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);
        AssertDenied(Response, Database::Customer);

        LowerPermissions.AddPermissionSet('Storage79 Target ori');
        // CRONUS holds many customers, so the readable header line is now refused for its record count.
        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);
        LowerPermissions.SetOutsideO365Scope();
        Fixture.AssertRefusal(Response, 'PreconditionFailed', LineFiltersTok);
        LibraryAssert.AreEqual(0, EntryCount(DefCode), 'No entry.');
    end;

    /// <summary>AC21: write permission on table 1233 is needed for lineFilters.</summary>
    [Test]
    [TestPermissions(TestPermissions::Restrictive)]
    procedure Scenario_AC21_NoFilterWrite()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        CreatePermissionDefinition(Request, 0);
        AddItem(Request, ExtraTok, StrSubstNo(CustomerViewTok, Fixture.CreateCustomers(1, 'ATT 303').Get(1)));
        Commit();
        SetExportPermissions();
        LowerPermissions.AddPermissionSet('Storage79 Target ori');

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);
        AssertDenied(Response, Database::"Data Exch. Table Filter");

        LowerPermissions.AddPermissionSet('Att303 TblFilter ori');
        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);
        LowerPermissions.SetOutsideO365Scope();
        LibraryAssert.AreEqual(1, NodeCount(Response, '/Invoice/Extra'), 'The filtered row.');
    end;

    /// <summary>AC27: read permission is needed on the table of a further Detail line with an item.</summary>
    [Test]
    [TestPermissions(TestPermissions::Restrictive)]
    procedure Scenario_AC27_DetailNoRead()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        CreatePermissionDefinition(Request, 0);
        AddItem(Request, ExtraTok, StrSubstNo(CustomerViewTok, Fixture.CreateCustomers(1, 'ATT 303').Get(1)));
        Commit();
        SetExportPermissions();
        LowerPermissions.AddPermissionSet('Att303 TblFilter ori');

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);
        AssertDenied(Response, Database::Customer);

        LowerPermissions.AddPermissionSet('Storage79 Target ori');
        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);
        LowerPermissions.SetOutsideO365Scope();
        LibraryAssert.AreEqual(1, NodeCount(Response, '/Invoice/Extra'), 'The filtered row.');
    end;

    /// <summary>AC23: a successful call leaves no table filter row for its entry.</summary>
    [Test]
    procedure Scenario_AC23_RowsRemoved()
    var
        TableFilter: Record "Data Exch. Table Filter";
        DataExch: Record "Data Exch.";
        Request: JsonObject;
        Response: JsonObject;
        EntryNo: Integer;
    begin
        Prepare(Request);
        AddTargets('H1|H2');
        AddItem(Request, HeaderTok, StrSubstNo(CodeViewTok, 'H1'));

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);

        EntryNo := Fixture.ReadInt(Fixture.Data(Response), 'entryNo');
        LibraryAssert.IsTrue(DataExch.Get(EntryNo), 'The entry is kept.');
        TableFilter.SetRange("Data Exch. No.", EntryNo);
        LibraryAssert.IsTrue(TableFilter.IsEmpty(), 'No table filter row.');
    end;

    /// <summary>AC24: a definition with one line definition answers as before.</summary>
    [Test]
    procedure Scenario_AC24_Unchanged()
    var
        Request: JsonObject;
        Response: JsonObject;
        DataObject: JsonObject;
        DefCode: Code[20];
        CustomerNos: List of [Code[20]];
    begin
        // Export Generic XML cannot write a definition without a header line, so the CSV writer is used.
        DefCode := Fixture.CreateExportDefinition();
        CustomerNos := NewRequest(Request, DefCode);

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);

        DataObject := Fixture.Data(Response);
        LibraryAssert.AreEqual(6, DataObject.Keys().Count(), 'entryNo, fileName, dataExchDefCode, recordCount, contentLength and contentBase64.');
        LibraryAssert.AreEqual(2, Fixture.ReadInt(DataObject, 'recordCount'), 'recordCount.');
        LibraryAssert.AreEqual(1, EntryCount(DefCode), 'One entry.');
        LibraryAssert.IsTrue(Content(Response).Contains(CustomerNos.Get(1)), 'The first record.');
        LibraryAssert.IsTrue(Content(Response).Contains(CustomerNos.Get(2)), 'The second record.');
    end;

    /// <summary>AC26: the refusal of an unfiltered header line is Icelandic at 1039 and English at 1033.</summary>
    [Test]
    procedure Scenario_AC26_Icelandic()
    var
        Request: JsonObject;
    begin
        Prepare(Request);
        AddTargets('H1|H2');
        CheckLanguage(Request, 1033, 'writes one header record', 'Send lineFilters');
        CheckLanguage(Request, 1039, 'skrifar eina hausfærslu', 'Sendu lineFilters');
    end;

    /// <summary>AC28: lineFilters with an XMLport writer is refused on lineFilters.</summary>
    [Test]
    procedure Scenario_AC28_XmlportWriter()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        NewRequest(Request, Fixture.CreateExportDefinition());
        AddItem(Request, HeaderTok, StrSubstNo(CodeViewTok, 'H1'));

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);

        LibraryAssert.AreEqual('PreconditionFailed', Fixture.ReadText(Response, 'code'), 'code.');
        LibraryAssert.AreEqual(LineFiltersTok, Fixture.ReadText(Response, 'parameter'), 'parameter.');
    end;

    /// <summary>AC29: lineFilters null counts as omitted, also for a writer that does not support it.</summary>
    [Test]
    procedure Scenario_AC29_NullOmitted()
    var
        Writer: Codeunit "DataExch Test Big Writer ori";
        Request: JsonObject;
        Response: JsonObject;
        Omitted: JsonObject;
        NullValue: JsonValue;
    begin
        PrepareWriter(Request);
        Omitted := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);
        NullValue.SetValueToNull();
        Request.Add(LineFiltersTok, NullValue);
        Writer.SetMode(1);

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);
        ResetWriter();

        LibraryAssert.AreEqual(Writer.SmallContent(), Content(Response), 'The file of the test writer.');
        LibraryAssert.AreEqual(Content(Omitted), Content(Response), 'The same file as without lineFilters.');
    end;

    /// <summary>AC30: an unknown field in the main tableView still names tableView.</summary>
    [Test]
    procedure Scenario_AC30_MainView()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        Prepare(Request);
        AddTargets('H1');
        Request.Replace('tableView', 'WHERE(NoSuchField303=FILTER(X))');

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);

        LibraryAssert.AreEqual('InvalidFilterField', Fixture.ReadText(Response, 'code'), 'code.');
        LibraryAssert.AreEqual('tableView', Fixture.ReadText(Response, 'parameter'), 'parameter.');
    end;

    /// <summary>AC31: an item that is not an object is refused.</summary>
    [Test]
    procedure Scenario_AC31_NotObject()
    var
        Request: JsonObject;
        Filters: JsonArray;
    begin
        Prepare(Request);
        Filters.Add(HeaderTok);
        Request.Add(LineFiltersTok, Filters);
        AssertRefused(Request, 'InvalidParameterFormat', 'lineFilters');
    end;

    /// <summary>Clarification 1: an unfiltered header line on an empty table fails and leaves no entry.</summary>
    [Test]
    procedure Scenario_EmptyHeaderTable()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := Prepare(Request);
        AddTargets('');
        Commit();

        asserterror Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);

        LibraryAssert.AreNotEqual('', GetLastErrorText(), 'The writer reports the empty table.');
        LibraryAssert.AreEqual(0, EntryCount(DefCode), 'No entry.');
    end;

    local procedure Prepare(var Request: JsonObject) DefCode: Code[20]
    begin
        DefCode := CreateDefinition(Database::"DataExch Test Target ori", TargetCodeField());
        NewRequest(Request, DefCode);
    end;

    // A second header line on the same table as the first.
    local procedure PrepareShared(var Request: JsonObject)
    begin
        AddLine(Prepare(Request), Header2Tok, 1, '/Invoice', '/Party/No', Database::"DataExch Test Target ori", TargetCodeField());
        AddTargets('H1|H2');
    end;

    local procedure PrepareWriter(var Request: JsonObject) DefCode: Code[20]
    var
        DataExchDef: Record "Data Exch. Def";
        Writer: Codeunit "DataExch Test Big Writer ori";
    begin
        DefCode := Prepare(Request);
        AddTargets('H1|H2');
        DataExchDef.Get(DefCode);
        DataExchDef."Reading/Writing Codeunit" := Codeunit::"DataExch Test Big Writer ori";
        DataExchDef.Modify();
        Writer.SetMode(1);
    end;

    local procedure ResetWriter()
    var
        Writer: Codeunit "DataExch Test Big Writer ori";
    begin
        Writer.SetMode(0);
    end;

    // The run line is on Document Attachment, the further line on Customer.
    local procedure CreatePermissionDefinition(var Request: JsonObject; FurtherLineType: Integer) DefCode: Code[20]
    var
        DocumentAttachment: Record "Document Attachment";
    begin
        DefCode := CreateXmlDefinition();
        if FurtherLineType = 1 then
            AddLine(DefCode, HeaderTok, 1, '', StrSubstNo(HeaderPathTok, 'No'), Database::Customer, CustomerNoField())
        else begin
            // Export Generic XML needs a header line; it is on the readable main table.
            AddLine(DefCode, HeaderTok, 1, '', StrSubstNo(HeaderPathTok, 'No'), Database::"Document Attachment", DocumentAttachment.FieldNo("No."));
            AddLine(DefCode, ExtraTok, 0, '/Invoice', '/Extra/No', Database::Customer, CustomerNoField());
        end;
        AddLine(DefCode, LineTok, 0, '/Invoice', '/Line/No', Database::"Document Attachment", DocumentAttachment.FieldNo("No."));
        DocumentAttachment.Init();
        DocumentAttachment."Table ID" := Database::Customer;
        DocumentAttachment."No." := 'ATT303';
        DocumentAttachment."File Name" := 'att303';
        DocumentAttachment.Insert();
        Request.Add('dataExchDefCode', DefCode);
        Request.Add('lineDef', LineTok);
        Request.Add('tableId', Database::"Document Attachment");
        Request.Add('tableView', StrSubstNo(CustomerViewTok, 'ATT303'));
        Request.Add('inline', true);
    end;

    local procedure SetExportPermissions()
    var
        Customer: Record Customer;
    begin
        LowerPermissions.StopLoggingNAVPermissions();
        LowerPermissions.StartLoggingNAVPermissions();
        LowerPermissions.SetExactPermissionSet('Storage79 Test ori');
        LowerPermissions.AddPermissionSet('BIFROST API ori');
        LowerPermissions.AddPermissionSet('BIFROST DataExch ori');
        LowerPermissions.AddPermissionSet('Storage79 DxRows ori');
        LowerPermissions.AddPermissionSet('Storage79 Source ori');
        LibraryAssert.IsFalse(Customer.ReadPermission(), 'Restricted permissions are active.');
    end;

    local procedure AssertDenied(Response: JsonObject; TableId: Integer)
    begin
        LibraryAssert.AreEqual('PermissionDenied', Fixture.ReadText(Response, 'code'), 'code. ' + Fixture.ReadText(Response, 'error'));
        LibraryAssert.AreEqual('tableId', Fixture.ReadText(Response, 'parameter'), 'parameter.');
        LibraryAssert.AreEqual(Format(TableId, 0, 9), Fixture.ReadText(Response, 'received'), 'received.');
    end;

    // A header line AHEADER on the given table and the run line LINE on Customer.
    local procedure CreateDefinition(HeaderTableId: Integer; HeaderFieldId: Integer) DefCode: Code[20]
    begin
        DefCode := CreateXmlDefinition();
        AddLine(DefCode, HeaderTok, 1, '', StrSubstNo(HeaderPathTok, 'No'), HeaderTableId, HeaderFieldId);
        AddLine(DefCode, LineTok, 0, '/Invoice', '/Line/No', Database::Customer, CustomerNoField());
    end;

    local procedure CreateXmlDefinition() DefCode: Code[20]
    var
        DataExchDef: Record "Data Exch. Def";
    begin
        DefCode := Fixture.NewCode('DXX');
        DataExchDef.Init();
        DataExchDef.Code := DefCode;
        DataExchDef.Name := 'Test XML export';
        DataExchDef.Type := DataExchDef.Type::"Generic Export";
        DataExchDef."File Type" := DataExchDef."File Type"::Xml;
        DataExchDef."Reading/Writing Codeunit" := Codeunit::"Export Generic XML";
        DataExchDef.Insert();
    end;

    // The path is /Parent/Element. The first header line has no Data Line Tag, so its first column is the root element.
    local procedure AddLine(DefCode: Code[20]; LineCode: Code[20]; LineType: Integer; DataLineTag: Text[250]; Path: Text[250]; TableId: Integer; FieldId: Integer)
    var
        LineDef: Record "Data Exch. Line Def";
        Mapping: Record "Data Exch. Mapping";
        FieldMapping: Record "Data Exch. Field Mapping";
        ColumnNo: Integer;
    begin
        LineDef.Init();
        LineDef."Data Exch. Def Code" := DefCode;
        LineDef.Code := LineCode;
        LineDef.Name := LineCode;
        LineDef."Line Type" := LineType;
        LineDef."Data Line Tag" := DataLineTag;
        LineDef.Insert();
        ColumnNo := 1;
        if (LineType = 1) and (DataLineTag = '') then begin
            AddColumn(DefCode, LineCode, 1, CopyStr('/' + Path.Split('/').Get(2), 1, 250));
            ColumnNo := 2;
        end;
        AddColumn(DefCode, LineCode, ColumnNo, Path);
        Mapping.Init();
        Mapping."Data Exch. Def Code" := DefCode;
        Mapping."Data Exch. Line Def Code" := LineCode;
        Mapping."Table ID" := TableId;
        Mapping.Name := LineCode;
        Mapping."Mapping Codeunit" := Codeunit::"Export Mapping";
        Mapping.Insert();
        FieldMapping.Init();
        FieldMapping."Data Exch. Def Code" := DefCode;
        FieldMapping."Data Exch. Line Def Code" := LineCode;
        FieldMapping."Table ID" := TableId;
        FieldMapping."Column No." := ColumnNo;
        FieldMapping."Field ID" := FieldId;
        FieldMapping.Optional := true;
        FieldMapping.Multiplier := 1;
        FieldMapping.Insert();
    end;

    local procedure AddColumn(DefCode: Code[20]; LineCode: Code[20]; ColumnNo: Integer; Path: Text[250])
    var
        ColumnDef: Record "Data Exch. Column Def";
    begin
        ColumnDef.Init();
        ColumnDef."Data Exch. Def Code" := DefCode;
        ColumnDef."Data Exch. Line Def Code" := LineCode;
        ColumnDef."Column No." := ColumnNo;
        ColumnDef.Name := Path;
        ColumnDef.Path := Path;
        ColumnDef.Insert();
    end;

    // Groups the header line on Name.
    local procedure AddGrouping(DefCode: Code[20])
    var
        FieldGrouping: Record "Data Exch. Field Grouping";
        Target: Record "DataExch Test Target ori";
    begin
        ClearTargets();
        FieldGrouping.Init();
        FieldGrouping."Data Exch. Def Code" := DefCode;
        FieldGrouping."Data Exch. Line Def Code" := HeaderTok;
        FieldGrouping."Table ID" := Database::"DataExch Test Target ori";
        FieldGrouping."Field ID" := Target.FieldNo(Name);
        FieldGrouping.Insert();
    end;

    // The request exports two new customers with line definition LINE and answers inline.
    local procedure NewRequest(var Request: JsonObject; DefCode: Code[20]) CustomerNos: List of [Code[20]]
    var
        DataExchLineDef: Record "Data Exch. Line Def";
    begin
        Clear(Request);
        CustomerNos := Fixture.CreateCustomers(2, 'ATT 303');
        Request.Add('dataExchDefCode', DefCode);
        if DataExchLineDef.Get(DefCode, LineTok) then
            Request.Add('lineDef', LineTok);
        Request.Add('tableId', Database::Customer);
        Request.Add('tableView', StrSubstNo(CustomerViewTok, CustomerNos.Get(1) + '|' + CustomerNos.Get(2)));
        Request.Add('inline', true);
    end;

    // Replaces the rows of the header table with one row per code; an empty text leaves the table empty.
    local procedure AddTargets(Codes: Text)
    var
        TargetCode: Text;
    begin
        ClearTargets();
        if Codes <> '' then
            foreach TargetCode in Codes.Split('|') do
                AddTarget(CopyStr(TargetCode, 1, 20), TargetCode);
    end;

    local procedure ClearTargets()
    var
        Target: Record "DataExch Test Target ori";
    begin
        Target.DeleteAll();
    end;

    local procedure AddTarget(TargetCode: Code[20]; TargetName: Text)
    var
        Target: Record "DataExch Test Target ori";
        LineNo: Integer;
    begin
        if Target.FindLast() then
            LineNo := Target."Line No.";
        Target.Init();
        Target."Data Exch. No." := 303;
        Target."Line No." := LineNo + 1;
        Target.Code := TargetCode;
        Target.Name := CopyStr(TargetName, 1, MaxStrLen(Target.Name));
        Target.Insert();
    end;

    local procedure AddItem(var Request: JsonObject; LineCode: Text; TableView: Text)
    var
        Filters: JsonArray;
        Item: JsonObject;
    begin
        Filters := Fixture.ReadArray(Request, LineFiltersTok);
        Item.Add('lineDef', LineCode);
        Item.Add('tableView', TableView);
        Filters.Add(Item);
        if Request.Contains(LineFiltersTok) then
            Request.Replace(LineFiltersTok, Filters)
        else
            Request.Add(LineFiltersTok, Filters);
    end;

    local procedure SetRawItem(var Request: JsonObject; ItemText: Text)
    var
        Filters: JsonArray;
        Item: JsonObject;
    begin
        Item.ReadFrom(ItemText);
        Filters.Add(Item);
        if Request.Contains(LineFiltersTok) then
            Request.Replace(LineFiltersTok, Filters)
        else
            Request.Add(LineFiltersTok, Filters);
    end;

    // One property of the item is missing, null, empty, a number, a Boolean and an object in turn.
    local procedure CheckItemValues(var Request: JsonObject; PropertyName: Text; OtherName: Text; OtherValue: Text)
    var
        RawValue: Text;
        MissingItemTok: Label '{"%1":"%2"}', Locked = true;
        FullItemTok: Label '{"%1":"%2","%3":%4}', Locked = true;
    begin
        SetRawItem(Request, StrSubstNo(MissingItemTok, OtherName, OtherValue));
        AssertRefused(Request, 'MissingParameter', LineFiltersTok);
        foreach RawValue in 'null,"",7,true,{}'.Split(',') do begin
            SetRawItem(Request, StrSubstNo(FullItemTok, OtherName, OtherValue, PropertyName, RawValue));
            if RawValue in ['null', '""'] then
                AssertRefused(Request, 'MissingParameter', LineFiltersTok)
            else
                AssertRefused(Request, 'InvalidParameterFormat', LineFiltersTok);
        end;
    end;

    local procedure AssertRefused(Request: JsonObject; ExpectedCode: Text; ParameterName: Text)
    begin
        Fixture.AssertRefusal(Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request), ExpectedCode, ParameterName);
    end;

    local procedure CheckLanguage(Request: JsonObject; LanguageId: Integer; ErrorPart: Text; NextStepPart: Text)
    var
        Dispatcher: Codeunit "Dispatcher ori";
        Confirmation: Codeunit "Storage Test Confirmation ori";
        Response: JsonObject;
    begin
        Response := Confirmation.Dispatch(Dispatcher, "Message Type ori"::"DataExchange.Export.Run", Request, LanguageId, false);
        LibraryAssert.AreEqual('PreconditionFailed', Fixture.ReadText(Response, 'code'), 'code.');
        LibraryAssert.IsTrue(Fixture.ReadText(Response, 'error').Contains(ErrorPart), Fixture.ReadText(Response, 'error'));
        LibraryAssert.IsTrue(Fixture.ReadText(Response, 'nextStep').Contains(NextStepPart), Fixture.ReadText(Response, 'nextStep'));
    end;

    local procedure Content(Response: JsonObject): Text
    begin
        exit(Fixture.Decode(Fixture.ReadText(Fixture.Data(Response), 'contentBase64')));
    end;

    // The writer may put a byte order mark before the declaration; ReadFrom does not accept it in a text.
    local procedure ReadXml(Response: JsonObject) Document: XmlDocument
    var
        XmlText: Text;
    begin
        XmlText := Content(Response);
        LibraryAssert.IsTrue(XmlDocument.ReadFrom(CopyStr(XmlText, StrPos(XmlText, '<')), Document), 'The file is XML: ' + XmlText);
    end;

    local procedure HeaderNo(Response: JsonObject): Text
    var
        Document: XmlDocument;
        Node: XmlNode;
    begin
        Document := ReadXml(Response);
        LibraryAssert.IsTrue(Document.SelectSingleNode('/Invoice/No', Node), 'The header element. ' + Content(Response));
        exit(Node.AsXmlElement().InnerText());
    end;

    local procedure NodeCount(Response: JsonObject; XPath: Text): Integer
    var
        Document: XmlDocument;
        Nodes: XmlNodeList;
    begin
        Document := ReadXml(Response);
        Document.SelectNodes(XPath, Nodes);
        exit(Nodes.Count());
    end;

    local procedure EntryCount(DefCode: Code[20]): Integer
    var
        DataExch: Record "Data Exch.";
    begin
        DataExch.SetRange("Data Exch. Def Code", DefCode);
        exit(DataExch.Count());
    end;

    local procedure CustomerNoField(): Integer
    var
        Customer: Record Customer;
    begin
        exit(Customer.FieldNo("No."));
    end;

    local procedure CompanyNameField(): Integer
    var
        CompanyInformation: Record "Company Information";
    begin
        exit(CompanyInformation.FieldNo(Name));
    end;

    local procedure TargetCodeField(): Integer
    var
        Target: Record "DataExch Test Target ori";
    begin
        exit(Target.FieldNo(Code));
    end;
}
