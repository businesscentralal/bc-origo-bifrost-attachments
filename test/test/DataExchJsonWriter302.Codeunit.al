namespace Origo.Bifrost.Attachments.Test;

using Microsoft.Foundation.Attachment;
using Microsoft.Foundation.Company;
using Microsoft.Sales.Customer;
using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.IO;
using System.TestLibraries.Utilities;
using System.Text;

/// <summary>
/// Story #302: writing codeunit 10035207 DataExch Json Writer and its checks in DataExchange.Export.Run.
/// Every scenario builds its own JSON definition and records and goes through the public dispatcher.
/// </summary>
codeunit 96273 "DataExch Json Writer 302 ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Fixture: Codeunit "DataExch Fixture ori";
        LibraryAssert: Codeunit "Library Assert";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        HeaderTok: Label 'AHEADER', Locked = true;
        LineTok: Label 'LINE', Locked = true;
        ExtraTok: Label 'XEXTRA', Locked = true;
        CodeViewTok: Label 'WHERE(Code=FILTER(%1))', Locked = true;
        NoViewTok: Label 'WHERE(No.=FILTER(%1))', Locked = true;
        HeaderNoPathTok: Label '/Export/HeaderNo', Locked = true;
        RowNoPathTok: Label '/Export/Row/No', Locked = true;
        RowValuePathTok: Label '/Export/Row/Value', Locked = true;
        FirstValueTok: Label '$.Export.Row[0].Value', Locked = true;
        DefinitionParameterTok: Label 'dataExchDefCode', Locked = true;
        LineFiltersTok: Label 'lineFilters', Locked = true;

    /// <summary>AC01: one object per record in the list named by the Path.</summary>
    [Test]
    procedure Scenario_AC01_Rows()
    var
        Request: JsonObject;
        Root: JsonObject;
    begin
        NewRequest(Request, CreateRowDefinition());
        AddTargets('R1|R2|R3');

        Root := Export(Request);

        LibraryAssert.AreEqual(3, ArrayCount(Root, '$.Export.Row'), 'One object per record.');
        LibraryAssert.AreEqual('R1', ValueAt(Root, '$.Export.Row[0].No'), 'The first record.');
        LibraryAssert.AreEqual('R3', ValueAt(Root, '$.Export.Row[2].No'), 'The last record.');
    end;

    /// <summary>AC02: a Header line writes properties of the parent object, beside the list.</summary>
    [Test]
    procedure Scenario_AC02_Header()
    var
        Request: JsonObject;
        Root: JsonObject;
    begin
        SetCompanyName();
        AddCompanyLine(NewDefinition(Request), 1);

        Root := Export(Request);

        LibraryAssert.AreEqual('Test 302', ValueAt(Root, '$.Export.HeaderNo'), 'The header value.');
        LibraryAssert.AreEqual(2, ArrayCount(Root, '$.Export.Row'), 'The list in the same object.');
    end;

    /// <summary>AC38: a Footer line writes properties of the parent object.</summary>
    [Test]
    procedure Scenario_AC38_Footer()
    var
        Request: JsonObject;
        Root: JsonObject;
    begin
        SetCompanyName();
        AddCompanyLine(NewDefinition(Request), 2);

        Root := Export(Request);

        LibraryAssert.AreEqual('Test 302', ValueAt(Root, '$.Export.HeaderNo'), 'The footer value.');
        LibraryAssert.AreEqual(2, ArrayCount(Root, '$.Export.Row'), 'The list in the same object.');
    end;

    /// <summary>AC03: a further Detail line writes its own list.</summary>
    [Test]
    procedure Scenario_AC03_SecondList()
    var
        Request: JsonObject;
        Root: JsonObject;
        DefCode: Code[20];
        CustomerNos: List of [Code[20]];
    begin
        DefCode := NewDefinition(Request);
        CustomerNos := Fixture.CreateCustomers(1, 'ATT 302');
        AddLine(DefCode, ExtraTok, 0, Database::Customer);
        AddColumn(DefCode, ExtraTok, 1, '', '/Export/Party/No', 0, CustomerNoField());
        AddItem(Request, ExtraTok, StrSubstNo(NoViewTok, CustomerNos.Get(1)));

        Root := Export(Request);

        LibraryAssert.AreEqual(1, ArrayCount(Root, '$.Export.Party'), 'The second list.');
        LibraryAssert.AreEqual(CustomerNos.Get(1), ValueAt(Root, '$.Export.Party[0].No'), 'Its record.');
        LibraryAssert.AreEqual(2, ArrayCount(Root, '$.Export.Row'), 'The list of the line that is run.');
    end;

    /// <summary>Clarification 4: a further line that selects no records fails the call; no empty list is written.</summary>
    [Test]
    procedure Scenario_EmptySecondList()
    var
        Request: JsonObject;
        DefCode: Code[20];
        CustomerNos: List of [Code[20]];
    begin
        CustomerNos := Fixture.CreateCustomers(1, 'ATT 302');
        DefCode := CreateDefinition();
        AddLine(DefCode, LineTok, 0, Database::Customer);
        AddColumn(DefCode, LineTok, 1, '', RowNoPathTok, 0, CustomerNoField());
        AddLine(DefCode, ExtraTok, 0, Database::"DataExch Test Target ori");
        AddColumn(DefCode, ExtraTok, 1, '', '/Export/Extra/No', 0, TargetCodeField());
        NewCustomerRequest(Request, DefCode, CustomerNos.Get(1));
        ClearTargets();
        AssertFails(Request, DefCode, Format(Database::"DataExch Test Target ori", 0, 9));
    end;

    /// <summary>AC04: with lineFilters the header is the selected record.</summary>
    [Test]
    procedure Scenario_AC04_HeaderFilter()
    var
        Request: JsonObject;
        CustomerNos: List of [Code[20]];
    begin
        CustomerNos := AddCustomerHeader(Request);
        AddItem(Request, HeaderTok, StrSubstNo(NoViewTok, CustomerNos.Get(2)));

        LibraryAssert.AreEqual(CustomerNos.Get(2), ValueAt(Export(Request), '$.Export.HeaderNo'), 'The selected header record.');
    end;

    /// <summary>AC05: a header line on the main table takes the first record of the main selection.</summary>
    [Test]
    procedure Scenario_AC05_SameTable()
    var
        Request: JsonObject;
        Root: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := NewDefinition(Request);
        AddLine(DefCode, HeaderTok, 1, Database::"DataExch Test Target ori");
        AddColumn(DefCode, HeaderTok, 1, '', HeaderNoPathTok, 0, TargetCodeField());
        AddTargets('R1|R2|R3');
        Request.Replace('tableView', StrSubstNo(CodeViewTok, 'R2|R3'));

        Root := Export(Request);

        LibraryAssert.AreEqual('R2', ValueAt(Root, '$.Export.HeaderNo'), 'The first record of the selection.');
        LibraryAssert.AreEqual(2, ArrayCount(Root, '$.Export.Row'), 'The selected records.');
    end;

    /// <summary>AC06: with Data Exch. Field Grouping the list has one object per group with the summed amount.</summary>
    [Test]
    procedure Scenario_AC06_Grouped()
    var
        Target: Record "DataExch Test Target ori";
        Request: JsonObject;
        Root: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := CreateDefinition();
        AddLine(DefCode, LineTok, 0, Database::"DataExch Test Target ori");
        AddColumn(DefCode, LineTok, 1, '', '/Export/Row/Name', 0, Target.FieldNo(Name));
        AddColumn(DefCode, LineTok, 2, '', '/Export/Row/Amount', 2, Target.FieldNo(Amount));
        AddGrouping(DefCode, LineTok, Database::"DataExch Test Target ori", Target.FieldNo(Name));
        NewRequest(Request, DefCode);
        ClearTargets();
        AddTarget('R1', 'A', 10.25);
        AddTarget('R2', 'A', 5.5);
        AddTarget('R3', 'B', 7);

        Root := Export(Request);

        LibraryAssert.AreEqual(2, ArrayCount(Root, '$.Export.Row'), 'One object per group.');
        LibraryAssert.AreEqual('A', ValueAt(Root, '$.Export.Row[0].Name'), 'The first group.');
        LibraryAssert.AreEqual(15.75, DecimalAt(Root, '$.Export.Row[0].Amount'), 'The summed amount.');
        LibraryAssert.AreEqual(7, DecimalAt(Root, '$.Export.Row[1].Amount'), 'The second group.');
    end;

    /// <summary>AC07: a Decimal value is the same JSON number in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_AC07_Decimal()
    var
        Target: Record "DataExch Test Target ori";
        Request: JsonObject;
        English: Text;
    begin
        NewRequest(Request, CreateValueDefinition(2, Target.FieldNo(Amount)));
        ClearTargets();
        AddTarget('R1', 'R1', -1234567.89);

        English := ExportText(Request, 1033);

        LibraryAssert.IsTrue(English.Contains('"Value":-1234567.89'), 'A JSON number: ' + English);
        LibraryAssert.AreEqual(English, ExportText(Request, 1039), 'The same file at 1039.');
    end;

    /// <summary>AC08: a Date value without a Data Format is yyyy-mm-dd in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_AC08_Date()
    var
        Customer: Record Customer;
        Request: JsonObject;
    begin
        CreateCustomerValue(Request, Customer, 1, Customer.FieldNo("Last Date Modified"));
        Customer."Last Date Modified" := DMY2Date(7, 3, 2026);
        Customer.Modify();

        CheckBothLanguages(Request, '"Value":"2026-03-07"');
    end;

    /// <summary>AC09: a DateTime value without a Data Format is the format 9 text.</summary>
    [Test]
    procedure Scenario_AC09_DateTime()
    var
        Customer: Record Customer;
        Request: JsonObject;
        ValueTok: Label '"Value":"%1"', Locked = true;
    begin
        CreateCustomerValue(Request, Customer, 3, Customer.FieldNo("Last Modified Date Time"));
        Customer."Last Modified Date Time" := CreateDateTime(DMY2Date(7, 3, 2026), 134500T);
        Customer.Modify();

        CheckBothLanguages(Request, StrSubstNo(ValueTok, Format(Customer."Last Modified Date Time", 0, 9)));
    end;

    /// <summary>AC10: a Boolean value is a JSON boolean in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_AC10_Boolean()
    var
        Customer: Record Customer;
        Request: JsonObject;
    begin
        CreateCustomerValue(Request, Customer, 4, Customer.FieldNo("Prices Including VAT"));
        CheckBothLanguages(Request, '"Value":false');
        Customer."Prices Including VAT" := true;
        Customer.Modify();
        CheckBothLanguages(Request, '"Value":true');
    end;

    /// <summary>AC11: an empty Text value is an empty string.</summary>
    [Test]
    procedure Scenario_AC11_EmptyText()
    var
        Target: Record "DataExch Test Target ori";
        Request: JsonObject;
    begin
        NewRequest(Request, CreateValueDefinition(0, Target.FieldNo(Name)));
        ClearTargets();
        AddTarget('R1', '', 0);

        LibraryAssert.IsTrue(ExportText(Request, 0).Contains('"Value":""'), 'An empty string: ' + ExportText(Request, 0));
    end;

    /// <summary>AC12: an empty Decimal value (Blank Zero, Optional mapping) is null, as is an empty Date.</summary>
    [Test]
    procedure Scenario_AC12_EmptyDecimal()
    var
        Customer: Record Customer;
        Request: JsonObject;
    begin
        PrepareEmptyDecimal(Request, false);
        CheckBothLanguages(Request, '"Value":null');

        Clear(Request);
        CreateCustomerValue(Request, Customer, 1, Customer.FieldNo("Last Date Modified"));
        LibraryAssert.IsTrue(ExportText(Request, 0).Contains('"Value":null'), 'An empty Date is null.');
    end;

    /// <summary>Clarification 3: a value of only spaces is null for Decimal and written as mapped for Text.</summary>
    [Test]
    procedure Scenario_PaddedConstant()
    var
        Request: JsonObject;
        FileText: Text;
        DefCode: Code[20];
    begin
        DefCode := NewDefinition(Request);
        AddConstant(DefCode, 2, '/Export/Row/Number', 2, '');
        AddConstant(DefCode, 3, '/Export/Row/Flag', 4, '');
        AddConstant(DefCode, 4, '/Export/Row/Label', 0, '');
        AddConstant(DefCode, 5, '/Export/Row/Five', 2, '5');

        FileText := ExportText(Request, 0);

        LibraryAssert.IsTrue(FileText.Contains('"Number":null'), 'Decimal: ' + FileText);
        LibraryAssert.IsTrue(FileText.Contains('"Flag":null'), 'Boolean: ' + FileText);
        LibraryAssert.IsTrue(FileText.Contains('"Label":"   "'), 'Text: ' + FileText);
        LibraryAssert.IsTrue(FileText.Contains('"Five":5'), 'A padded number: ' + FileText);
    end;

    /// <summary>AC13: an empty value with Export If Not Blank leaves the property out.</summary>
    [Test]
    procedure Scenario_AC13_LeftOut()
    var
        Request: JsonObject;
        Root: JsonObject;
        Token: JsonToken;
    begin
        PrepareEmptyDecimal(Request, true);

        Root := Export(Request);

        LibraryAssert.AreEqual('R1', ValueAt(Root, '$.Export.Row[0].No'), 'The other property is written.');
        LibraryAssert.IsFalse(Root.SelectToken(FirstValueTok, Token), 'The empty property is left out.');
    end;

    /// <summary>AC14: a text with a quote and a backslash is unchanged in the parsed JSON.</summary>
    [Test]
    procedure Scenario_AC14_Escaping()
    begin
        CheckText('A "quoted" \ back\\slash /');
    end;

    /// <summary>AC15: Icelandic text is stored as its UTF-8 bytes.</summary>
    [Test]
    procedure Scenario_AC15_Utf8()
    var
        Base64Convert: Codeunit "Base64 Convert";
        Request: JsonObject;
        FileText: Text;
    begin
        FileText := CheckText('Þórður Æði');

        PrepareText(Request, 'Þórður Æði');
        LibraryAssert.AreEqual(Base64Convert.ToBase64(FileText, TextEncoding::UTF8), ExportBase64(Request), 'The UTF-8 bytes.');
    end;

    /// <summary>AC16: the first byte of the file is an opening brace, whatever File Encoding says.</summary>
    [Test]
    procedure Scenario_AC16_NoBom()
    var
        DataExchDef: Record "Data Exch. Def";
        Request: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := NewDefinition(Request);
        // The base64 of a file that starts with {" and E starts with eyJF.
        LibraryAssert.IsTrue(ExportBase64(Request).StartsWith('eyJF'), 'No byte order mark.');
        DataExchDef.Get(DefCode);
        DataExchDef."File Encoding" := DataExchDef."File Encoding"::"UTF-16";
        DataExchDef.Modify();
        LibraryAssert.IsTrue(ExportBase64(Request).StartsWith('eyJF'), 'UTF-8 with another File Encoding.');
    end;

    /// <summary>AC17 and clarification 1: columns with a blank Path use the Name, in a list named by the line definition code.</summary>
    [Test]
    procedure Scenario_AC17_BlankPath()
    var
        Target: Record "DataExch Test Target ori";
        Request: JsonObject;
        Root: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := CreateDefinition();
        AddLine(DefCode, LineTok, 0, Database::"DataExch Test Target ori");
        AddColumn(DefCode, LineTok, 1, 'ItemNo', '', 0, TargetCodeField());
        AddColumn(DefCode, LineTok, 2, 'No./Name', '/', 0, Target.FieldNo(Name));
        AddColumn(DefCode, LineTok, 3, 'Amount', '//', 2, Target.FieldNo(Amount));
        NewRequest(Request, DefCode);
        ClearTargets();
        AddTarget('R1', 'First', 12.5);

        Root := Export(Request);

        LibraryAssert.AreEqual(1, ArrayCount(Root, '$.LINE'), 'The list has the line definition code.');
        LibraryAssert.AreEqual('R1', ValueAt(Root, '$.LINE[0].ItemNo'), 'A blank Path.');
        LibraryAssert.AreEqual('First', ValueAt(Root, '$.LINE[0][''No./Name'']'), 'One slash.');
        LibraryAssert.AreEqual(12.5, DecimalAt(Root, '$.LINE[0].Amount'), 'Two slashes.');
    end;

    /// <summary>Names: earlier parts of a Path are nested objects that line definitions share; a Path of one part has the line code as list.</summary>
    [Test]
    procedure Scenario_NestedPath()
    var
        Request: JsonObject;
        Root: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := CreateDefinition();
        AddLine(DefCode, LineTok, 0, Database::"DataExch Test Target ori");
        AddColumn(DefCode, LineTok, 1, '', '/Doc//Body/Rows/No', 0, TargetCodeField());
        AddLine(DefCode, HeaderTok, 1, Database::"DataExch Test Target ori");
        AddColumn(DefCode, HeaderTok, 1, '', '/Doc/Body/Head/No', 0, TargetCodeField());
        AddColumn(DefCode, HeaderTok, 2, '', 'Id', 0, TargetCodeField());
        AddLine(DefCode, ExtraTok, 0, Database::"DataExch Test Target ori");
        AddColumn(DefCode, ExtraTok, 1, '', '/No', 0, TargetCodeField());
        NewRequest(Request, DefCode);
        AddTargets('R1|R2');

        Root := Export(Request);

        LibraryAssert.AreEqual('R1', ValueAt(Root, '$.Doc.Body.Head.No'), 'The header object.');
        LibraryAssert.AreEqual('R1', ValueAt(Root, '$.Id'), 'A header property at the top.');
        LibraryAssert.AreEqual('R2', ValueAt(Root, '$.Doc.Body.Rows[1].No'), 'The list in the shared object.');
        LibraryAssert.AreEqual(2, ArrayCount(Root, '$.XEXTRA'), 'The list with the line definition code.');
    end;

    /// <summary>AC18: a definition with File Type Xml and this writer is refused.</summary>
    [Test]
    procedure Scenario_AC18_FileType()
    var
        Request: JsonObject;
    begin
        SetFileTypeXml(NewDefinition(Request));
        AssertRefused(Request, DefinitionParameterTok, 'File Type');
    end;

    /// <summary>AC35: the refusal of AC18 is Icelandic at 1039 and English at 1033.</summary>
    [Test]
    procedure Scenario_AC35_Icelandic()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        SetFileTypeXml(NewDefinition(Request));

        Response := DispatchIn(Request, 1033);
        LibraryAssert.IsTrue(Fixture.ReadText(Response, 'error').Contains('writes only File Type Json'), Fixture.ReadText(Response, 'error'));
        LibraryAssert.IsTrue(Fixture.ReadText(Response, 'nextStep').Contains('Correct what'), Fixture.ReadText(Response, 'nextStep'));
        Response := DispatchIn(Request, 1039);
        LibraryAssert.AreEqual('PreconditionFailed', Fixture.ReadText(Response, 'code'), 'code.');
        LibraryAssert.IsTrue(Fixture.ReadText(Response, 'error').Contains('skrifar aðeins skráargerðina Json'), Fixture.ReadText(Response, 'error'));
        LibraryAssert.IsTrue(Fixture.ReadText(Response, 'nextStep').Contains('Leiðréttu'), Fixture.ReadText(Response, 'nextStep'));
    end;

    /// <summary>AC19 and clarification 1: a column with neither Path nor Name is refused, also when the Path holds only slashes.</summary>
    [Test]
    procedure Scenario_AC19_NoName()
    var
        Request: JsonObject;
        Path: Text;
    begin
        foreach Path in ',/,//'.Split(',') do begin
            Clear(Request);
            AddColumn(NewDefinition(Request), LineTok, 2, '', CopyStr(Path, 1, 250), 0, TargetCodeField());
            AssertRefused(Request, DefinitionParameterTok, LineTok);
        end;
    end;

    /// <summary>AC20: a Path containing [ is refused.</summary>
    [Test]
    procedure Scenario_AC20_Bracket()
    begin
        CheckSecondColumn('/Export/Row/Value[1]', '[');
    end;

    /// <summary>AC37: a Path containing @ is refused.</summary>
    [Test]
    procedure Scenario_AC37_AtSign()
    begin
        CheckSecondColumn('/Export/Row/@Value', '@');
    end;

    /// <summary>AC21: columns of one list with different parents are refused; so is a column without a parent.</summary>
    [Test]
    procedure Scenario_AC21_MixedParents()
    begin
        CheckSecondColumn('/Export/Other/Value', LineTok);
        CheckSecondColumn('/Value', LineTok);
    end;

    /// <summary>AC22: two columns that write the same property are refused, in a list and in a header.</summary>
    [Test]
    procedure Scenario_AC22_SameProperty()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        CheckSecondColumn('Export//Row/No', 'No');

        DefCode := NewDefinition(Request);
        AddTargetHeader(DefCode, HeaderNoPathTok);
        AddColumn(DefCode, HeaderTok, 2, '', HeaderNoPathTok, 0, TargetCodeField());
        AssertRefused(Request, DefinitionParameterTok, 'HeaderNo');
    end;

    /// <summary>Names that differ only in case are two JSON properties.</summary>
    [Test]
    procedure Scenario_CaseDiffers()
    var
        Request: JsonObject;
        Root: JsonObject;
    begin
        AddColumn(NewDefinition(Request), LineTok, 2, '', '/Export/Row/no', 0, TargetCodeField());

        Root := Export(Request);

        LibraryAssert.AreEqual('R1', ValueAt(Root, '$.Export.Row[0].No'), 'No.');
        LibraryAssert.AreEqual('R1', ValueAt(Root, '$.Export.Row[0].no'), 'no.');
    end;

    /// <summary>AC23: two line definitions that write the same list are refused.</summary>
    [Test]
    procedure Scenario_AC23_SameList()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := NewDefinition(Request);
        AddLine(DefCode, ExtraTok, 0, Database::"DataExch Test Target ori");
        AddColumn(DefCode, ExtraTok, 1, '', RowValuePathTok, 0, TargetCodeField());
        AssertRefused(Request, DefinitionParameterTok, 'Row');
    end;

    /// <summary>AC24: a header property with the name of the list beside it is refused, whichever line comes first.</summary>
    [Test]
    procedure Scenario_AC24_PropertyIsList()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        AddTargetHeader(NewDefinition(Request), '/Export/Row');
        AssertRefused(Request, DefinitionParameterTok, 'Row');

        Clear(Request);
        DefCode := NewDefinition(Request);
        AddLine(DefCode, 'ZFOOTER', 2, Database::"DataExch Test Target ori");
        AddColumn(DefCode, 'ZFOOTER', 1, '', '/Export/Row', 0, TargetCodeField());
        AssertRefused(Request, DefinitionParameterTok, 'Row');
    end;

    /// <summary>AC39: a property with the name of a nested object beside it is refused, and an object with the name of a list.</summary>
    [Test]
    procedure Scenario_AC39_PropertyIsObject()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := NewDefinition(Request);
        AddTargetHeader(DefCode, '/Export/Party/No');
        AddColumn(DefCode, HeaderTok, 2, '', '/Export/Party', 0, TargetCodeField());
        AssertRefused(Request, DefinitionParameterTok, 'Party');

        Clear(Request);
        AddTargetHeader(NewDefinition(Request), '/Export/Row/Party/No');
        AssertRefused(Request, DefinitionParameterTok, 'Row');
    end;

    /// <summary>AC25: a further line without a mapping is refused, also when the mapping has table 0.</summary>
    [Test]
    procedure Scenario_AC25_NoMapping()
    var
        Mapping: Record "Data Exch. Mapping";
        Request: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := NewDefinition(Request);
        AddTargetHeader(DefCode, HeaderNoPathTok);
        Mapping.SetRange("Data Exch. Def Code", DefCode);
        Mapping.SetRange("Data Exch. Line Def Code", HeaderTok);
        Mapping.DeleteAll();
        AssertRefused(Request, DefinitionParameterTok, HeaderTok);

        InsertMapping(DefCode, HeaderTok, 0);
        AssertRefused(Request, DefinitionParameterTok, HeaderTok);
    end;

    /// <summary>All problems of a definition are answered together.</summary>
    [Test]
    procedure Scenario_AllProblems()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := NewDefinition(Request);
        SetFileTypeXml(DefCode);
        AddColumn(DefCode, LineTok, 2, '', '', 0, TargetCodeField());
        AddColumn(DefCode, LineTok, 3, '', RowNoPathTok, 0, TargetCodeField());

        LibraryAssert.AreEqual(3, Fixture.ReadArray(Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request), 'errors').Count(), 'File type, name and property.');
        LibraryAssert.AreEqual(0, EntryCount(DefCode), 'No entry.');
    end;

    /// <summary>AC26: a header line on another table with two records and no item is refused on lineFilters.</summary>
    [Test]
    procedure Scenario_AC26_TwoHeaders()
    var
        Request: JsonObject;
    begin
        PrepareTargetHeader(Request);
        AddTargets('H1|H2');
        AssertRefused(Request, LineFiltersTok, HeaderTok);
    end;

    /// <summary>AC41: the header line of AC26 with records in two groups is refused; one group is written.</summary>
    [Test]
    procedure Scenario_AC41_TwoGroups()
    var
        Target: Record "DataExch Test Target ori";
        Request: JsonObject;
    begin
        AddGrouping(PrepareTargetHeader(Request), HeaderTok, Database::"DataExch Test Target ori", Target.FieldNo(Name));
        ClearTargets();
        AddTarget('H1', 'SAME', 0);
        AddTarget('H2', 'SAME', 0);
        LibraryAssert.AreEqual('H1', ValueAt(Export(Request), '$.Export.HeaderNo'), 'One group.');

        AddTarget('H3', 'OTHER', 0);
        AssertRefused(Request, LineFiltersTok, HeaderTok);
    end;

    /// <summary>AC27: read permission is needed on the header table.</summary>
    [Test]
    [TestPermissions(TestPermissions::Restrictive)]
    procedure Scenario_AC27_NoHeaderRead()
    var
        Request: JsonObject;
    begin
        PreparePermission(Request);
        LowerPermissions.AddPermissionSet('Att303 TblFilter ori');

        AssertDenied(Request, Database::"Company Information");

        LowerPermissions.AddPermissionSet('Att302 CompInfo ori');
        AssertRoleExports(Request);
    end;

    /// <summary>AC28: read permission is needed on table 1233 when a further line is written.</summary>
    [Test]
    [TestPermissions(TestPermissions::Restrictive)]
    procedure Scenario_AC28_NoFilterRead()
    var
        Request: JsonObject;
    begin
        PreparePermission(Request);
        LowerPermissions.AddPermissionSet('Att302 CompInfo ori');

        AssertDenied(Request, Database::"Data Exch. Table Filter");

        LowerPermissions.AddPermissionSet('Att303 TblFilter ori');
        AssertRoleExports(Request);
    end;

    /// <summary>AC29: a caller with BIFROST DataExch ori and standard table rights gets the file.</summary>
    [Test]
    [TestPermissions(TestPermissions::Restrictive)]
    procedure Scenario_AC29_Role()
    var
        Request: JsonObject;
    begin
        PreparePermission(Request);
        LowerPermissions.AddPermissionSet('Att302 CompInfo ori');
        LowerPermissions.AddPermissionSet('Att303 TblFilter ori');
        AssertRoleExports(Request);
    end;

    /// <summary>AC30: a Decimal column with the constant abc fails and names the column.</summary>
    [Test]
    procedure Scenario_AC30_BadNumber()
    var
        Request: JsonObject;
    begin
        CheckUnreadable(PrepareConstant(Request, 2), Request);
    end;

    /// <summary>AC40: a Boolean column with the constant abc fails and names the column.</summary>
    [Test]
    procedure Scenario_AC40_BadBoolean()
    var
        Request: JsonObject;
    begin
        CheckUnreadable(PrepareConstant(Request, 4), Request);
    end;

    /// <summary>AC31: the failed call of AC30 leaves no Data Exch. entry, also when a header line was written first.</summary>
    [Test]
    procedure Scenario_AC31_RolledBack()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := PrepareConstant(Request, 2);
        AssertFails(Request, DefCode, 'Quantity');
        AddTargetHeader(DefCode, HeaderNoPathTok);
        AssertFails(Request, DefCode, 'Quantity');
    end;

    /// <summary>AC32: a successful call with a header line leaves exactly one new Data Exch. entry.</summary>
    [Test]
    procedure Scenario_AC32_OneEntry()
    var
        DataExch: Record "Data Exch.";
        Request: JsonObject;
        DefCode: Code[20];
        Before: Integer;
    begin
        DefCode := NewDefinition(Request);
        AddTargetHeader(DefCode, HeaderNoPathTok);
        Before := DataExch.Count();

        Export(Request);

        LibraryAssert.AreEqual(Before + 1, DataExch.Count(), 'One new entry.');
        LibraryAssert.AreEqual(1, EntryCount(DefCode), 'It belongs to the definition.');
    end;

    /// <summary>AC33: File Content of the entry equals the delivered file.</summary>
    [Test]
    procedure Scenario_AC33_EntryFile()
    var
        DataExch: Record "Data Exch.";
        Base64Convert: Codeunit "Base64 Convert";
        Request: JsonObject;
        Response: JsonObject;
        FileInStream: InStream;
    begin
        PrepareText(Request, 'Þórður Æði');

        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);

        DataExch.SetAutoCalcFields("File Content");
        DataExch.Get(Fixture.ReadInt(Fixture.Data(Response), 'entryNo'));
        DataExch."File Content".CreateInStream(FileInStream);
        LibraryAssert.AreEqual(Fixture.ReadText(Fixture.Data(Response), 'contentBase64'), Base64Convert.ToBase64(FileInStream), 'The same bytes.');
    end;

    /// <summary>AC34: the refusal of a JSON definition without a writer names codeunit 10035207 in nextStep; another file type keeps its text.</summary>
    [Test]
    procedure Scenario_AC34_NextStep()
    var
        DataExchDef: Record "Data Exch. Def";
        Request: JsonObject;
        Response: JsonObject;
        LanguageId: Integer;
        DefCode: Code[20];
    begin
        DefCode := NewDefinition(Request);
        DataExchDef.Get(DefCode);
        DataExchDef."Reading/Writing Codeunit" := 0;
        DataExchDef.Modify();
        foreach LanguageId in Languages() do begin
            Response := DispatchIn(Request, LanguageId);
            LibraryAssert.AreEqual('PreconditionFailed', Fixture.ReadText(Response, 'code'), 'code.');
            LibraryAssert.AreEqual(DefinitionParameterTok, Fixture.ReadText(Response, 'parameter'), 'parameter.');
            LibraryAssert.IsTrue(Fixture.ReadText(Response, 'nextStep').Contains('10035207'), Fixture.ReadText(Response, 'nextStep'));
        end;
        SetFileTypeXml(DefCode);
        Response := DispatchIn(Request, 1033);
        LibraryAssert.IsFalse(Fixture.ReadText(Response, 'nextStep').Contains('10035207'), Fixture.ReadText(Response, 'nextStep'));
    end;

    /// <summary>Clarification 5: the refusal of lineFilters for another writer names both supported writers.</summary>
    [Test]
    procedure Scenario_WriterText()
    var
        Request: JsonObject;
        Response: JsonObject;
        LanguageId: Integer;
    begin
        NewRequest(Request, Fixture.CreateExportDefinition());
        Request.Remove('lineDef');
        Request.Replace('tableId', Database::Customer);
        Request.Remove('tableView');
        AddItem(Request, HeaderTok, StrSubstNo(CodeViewTok, 'H1'));
        foreach LanguageId in Languages() do begin
            Response := DispatchIn(Request, LanguageId);
            LibraryAssert.AreEqual('PreconditionFailed', Fixture.ReadText(Response, 'code'), 'code.');
            LibraryAssert.AreEqual(LineFiltersTok, Fixture.ReadText(Response, 'parameter'), 'parameter.');
            LibraryAssert.IsTrue(Fixture.ReadText(Response, 'error').Contains('1283') and Fixture.ReadText(Response, 'error').Contains('10035207'), Fixture.ReadText(Response, 'error'));
            LibraryAssert.IsTrue(Fixture.ReadText(Response, 'nextStep').Contains('10035207'), Fixture.ReadText(Response, 'nextStep'));
        end;
    end;

    // The run line LINE writes column No of the test target in list /Export/Row.
    local procedure CreateRowDefinition() DefCode: Code[20]
    begin
        DefCode := CreateDefinition();
        AddLine(DefCode, LineTok, 0, Database::"DataExch Test Target ori");
        AddColumn(DefCode, LineTok, 1, '', RowNoPathTok, 0, TargetCodeField());
    end;

    local procedure NewDefinition(var Request: JsonObject) DefCode: Code[20]
    begin
        DefCode := CreateRowDefinition();
        NewRequest(Request, DefCode);
        AddTargets('R1|R2');
    end;

    local procedure CreateValueDefinition(DataType: Integer; FieldId: Integer) DefCode: Code[20]
    begin
        DefCode := CreateRowDefinition();
        AddColumn(DefCode, LineTok, 2, 'Quantity', RowValuePathTok, DataType, FieldId);
    end;

    local procedure CreateDefinition() DefCode: Code[20]
    var
        DataExchDef: Record "Data Exch. Def";
    begin
        DefCode := Fixture.NewCode('DXJ');
        DataExchDef.Init();
        DataExchDef.Code := DefCode;
        DataExchDef.Name := 'Test JSON export';
        DataExchDef.Type := DataExchDef.Type::"Generic Export";
        DataExchDef."File Type" := DataExchDef."File Type"::Json;
        DataExchDef."Reading/Writing Codeunit" := Codeunit::"DataExch Json Writer ori";
        DataExchDef.Insert();
    end;

    // The Mapping Codeunit stays blank: the writer then runs the standard codeunit 1269.
    local procedure AddLine(DefCode: Code[20]; LineCode: Code[20]; LineType: Integer; TableId: Integer)
    var
        LineDef: Record "Data Exch. Line Def";
    begin
        LineDef.Init();
        LineDef."Data Exch. Def Code" := DefCode;
        LineDef.Code := LineCode;
        LineDef.Name := LineCode;
        LineDef."Line Type" := LineType;
        LineDef.Insert();
        InsertMapping(DefCode, LineCode, TableId);
    end;

    local procedure InsertMapping(DefCode: Code[20]; LineCode: Code[20]; TableId: Integer)
    var
        Mapping: Record "Data Exch. Mapping";
    begin
        Mapping.Init();
        Mapping."Data Exch. Def Code" := DefCode;
        Mapping."Data Exch. Line Def Code" := LineCode;
        Mapping."Table ID" := TableId;
        Mapping.Name := LineCode;
        Mapping.Insert();
    end;

    // DataType is the option of the column: 0 Text, 1 Date, 2 Decimal, 3 DateTime, 4 Boolean.
    local procedure AddColumn(DefCode: Code[20]; LineCode: Code[20]; ColumnNo: Integer; ColumnName: Text[250]; Path: Text[250]; DataType: Integer; FieldId: Integer)
    var
        ColumnDef: Record "Data Exch. Column Def";
        Mapping: Record "Data Exch. Mapping";
        FieldMapping: Record "Data Exch. Field Mapping";
    begin
        ColumnDef.Init();
        ColumnDef."Data Exch. Def Code" := DefCode;
        ColumnDef."Data Exch. Line Def Code" := LineCode;
        ColumnDef."Column No." := ColumnNo;
        ColumnDef.Name := ColumnName;
        ColumnDef.Path := Path;
        ColumnDef."Data Type" := DataType;
        ColumnDef.Insert();
        Mapping.SetRange("Data Exch. Def Code", DefCode);
        Mapping.SetRange("Data Exch. Line Def Code", LineCode);
        Mapping.FindFirst();
        FieldMapping.Init();
        FieldMapping."Data Exch. Def Code" := DefCode;
        FieldMapping."Data Exch. Line Def Code" := LineCode;
        FieldMapping."Table ID" := Mapping."Table ID";
        FieldMapping."Column No." := ColumnNo;
        FieldMapping."Field ID" := FieldId;
        FieldMapping.Optional := true;
        FieldMapping.Multiplier := 1;
        FieldMapping.Insert();
    end;

    // A column of the run line without a field mapping; Business Central pads its Constant to Length 3.
    local procedure AddConstant(DefCode: Code[20]; ColumnNo: Integer; Path: Text[250]; DataType: Integer; ConstantValue: Text[30])
    var
        ColumnDef: Record "Data Exch. Column Def";
    begin
        ColumnDef.Init();
        ColumnDef."Data Exch. Def Code" := DefCode;
        ColumnDef."Data Exch. Line Def Code" := LineTok;
        ColumnDef."Column No." := ColumnNo;
        ColumnDef.Name := 'Quantity';
        ColumnDef.Path := Path;
        ColumnDef."Data Type" := DataType;
        ColumnDef.Constant := ConstantValue;
        ColumnDef.Length := 3;
        ColumnDef.Insert();
    end;

    local procedure PrepareConstant(var Request: JsonObject; DataType: Integer) DefCode: Code[20]
    begin
        DefCode := NewDefinition(Request);
        AddConstant(DefCode, 2, RowValuePathTok, DataType, 'abc');
    end;

    local procedure PrepareEmptyDecimal(var Request: JsonObject; ExportIfNotBlank: Boolean)
    var
        ColumnDef: Record "Data Exch. Column Def";
        Target: Record "DataExch Test Target ori";
        DefCode: Code[20];
    begin
        DefCode := CreateValueDefinition(2, Target.FieldNo(Amount));
        ColumnDef.Get(DefCode, LineTok, 2);
        ColumnDef."Blank Zero" := true;
        ColumnDef."Export If Not Blank" := ExportIfNotBlank;
        ColumnDef.Modify();
        NewRequest(Request, DefCode);
        AddTargets('R1');
    end;

    local procedure PrepareText(var Request: JsonObject; Content: Text)
    var
        Target: Record "DataExch Test Target ori";
    begin
        NewRequest(Request, CreateValueDefinition(0, Target.FieldNo(Name)));
        ClearTargets();
        AddTarget('R1', Content, 0);
    end;

    local procedure CheckText(Content: Text) FileText: Text
    var
        Request: JsonObject;
        Root: JsonObject;
    begin
        PrepareText(Request, Content);
        Root := Export(Request);
        LibraryAssert.AreEqual(Content, ValueAt(Root, FirstValueTok), 'The text is unchanged.');
        Root.WriteTo(FileText);
    end;

    // The run line is on Customer with the value field in column Value.
    local procedure CreateCustomerValue(var Request: JsonObject; var Customer: Record Customer; DataType: Integer; FieldId: Integer)
    var
        DefCode: Code[20];
    begin
        Customer.Get(Fixture.CreateCustomers(1, 'ATT 302').Get(1));
        DefCode := CreateDefinition();
        AddLine(DefCode, LineTok, 0, Database::Customer);
        AddColumn(DefCode, LineTok, 1, '', RowNoPathTok, 0, CustomerNoField());
        AddColumn(DefCode, LineTok, 2, 'Quantity', RowValuePathTok, DataType, FieldId);
        NewCustomerRequest(Request, DefCode, Customer."No.");
    end;

    local procedure AddCustomerHeader(var Request: JsonObject) CustomerNos: List of [Code[20]]
    var
        DefCode: Code[20];
    begin
        DefCode := NewDefinition(Request);
        CustomerNos := Fixture.CreateCustomers(2, 'ATT 302');
        AddLine(DefCode, HeaderTok, 1, Database::Customer);
        AddColumn(DefCode, HeaderTok, 1, '', HeaderNoPathTok, 0, CustomerNoField());
    end;

    local procedure SetCompanyName()
    var
        CompanyInformation: Record "Company Information";
    begin
        CompanyInformation.Get();
        CompanyInformation.Name := 'Test 302';
        CompanyInformation.Modify();
    end;

    local procedure AddCompanyLine(DefCode: Code[20]; LineType: Integer)
    var
        CompanyInformation: Record "Company Information";
    begin
        AddLine(DefCode, HeaderTok, LineType, Database::"Company Information");
        AddColumn(DefCode, HeaderTok, 1, '', HeaderNoPathTok, 0, CompanyInformation.FieldNo(Name));
    end;

    // A header line on the table that is run.
    local procedure AddTargetHeader(DefCode: Code[20]; Path: Text[250])
    begin
        AddLine(DefCode, HeaderTok, 1, Database::"DataExch Test Target ori");
        AddColumn(DefCode, HeaderTok, 1, '', Path, 0, TargetCodeField());
    end;

    // The run line is on Customer, the header line on the test target.
    local procedure PrepareTargetHeader(var Request: JsonObject) DefCode: Code[20]
    var
        Customer: Record Customer;
    begin
        CreateCustomerValue(Request, Customer, 0, Customer.FieldNo(Name));
        DefCode := CopyStr(Fixture.ReadText(Request, DefinitionParameterTok), 1, MaxStrLen(DefCode));
        AddTargetHeader(DefCode, HeaderNoPathTok);
    end;

    local procedure AddGrouping(DefCode: Code[20]; LineCode: Code[20]; TableId: Integer; FieldId: Integer)
    var
        FieldGrouping: Record "Data Exch. Field Grouping";
    begin
        FieldGrouping.Init();
        FieldGrouping."Data Exch. Def Code" := DefCode;
        FieldGrouping."Data Exch. Line Def Code" := LineCode;
        FieldGrouping."Table ID" := TableId;
        FieldGrouping."Field ID" := FieldId;
        FieldGrouping.Insert();
    end;

    local procedure SetFileTypeXml(DefCode: Code[20])
    var
        DataExchDef: Record "Data Exch. Def";
    begin
        DataExchDef.Get(DefCode);
        DataExchDef."File Type" := DataExchDef."File Type"::Xml;
        DataExchDef.Modify();
    end;

    local procedure NewRequest(var Request: JsonObject; DefCode: Code[20])
    begin
        Clear(Request);
        Request.Add(DefinitionParameterTok, DefCode);
        Request.Add('lineDef', LineTok);
        Request.Add('tableId', Database::"DataExch Test Target ori");
        Request.Add('tableView', StrSubstNo(CodeViewTok, 'R*'));
        Request.Add('inline', true);
    end;

    local procedure NewCustomerRequest(var Request: JsonObject; DefCode: Code[20]; CustomerNo: Code[20])
    begin
        NewRequest(Request, DefCode);
        Request.Replace('tableId', Database::Customer);
        Request.Replace('tableView', StrSubstNo(NoViewTok, CustomerNo));
    end;

    local procedure AddItem(var Request: JsonObject; LineCode: Text; TableView: Text)
    var
        Filters: JsonArray;
        Item: JsonObject;
    begin
        Item.Add('lineDef', LineCode);
        Item.Add('tableView', TableView);
        Filters.Add(Item);
        Request.Add(LineFiltersTok, Filters);
    end;

    // Replaces the rows of the test target with one row per code.
    local procedure AddTargets(Codes: Text)
    var
        TargetCode: Text;
    begin
        ClearTargets();
        foreach TargetCode in Codes.Split('|') do
            AddTarget(CopyStr(TargetCode, 1, 20), TargetCode, 0);
    end;

    local procedure ClearTargets()
    var
        Target: Record "DataExch Test Target ori";
    begin
        Target.DeleteAll();
    end;

    local procedure AddTarget(TargetCode: Code[20]; TargetName: Text; TargetAmount: Decimal)
    var
        Target: Record "DataExch Test Target ori";
        LineNo: Integer;
    begin
        if Target.FindLast() then
            LineNo := Target."Line No.";
        Target.Init();
        Target."Data Exch. No." := 302;
        Target."Line No." := LineNo + 1;
        Target.Code := TargetCode;
        Target.Name := CopyStr(TargetName, 1, MaxStrLen(Target.Name));
        Target.Amount := TargetAmount;
        Target.Insert();
    end;

    // The run line is on Document Attachment, the header line on Company Information.
    local procedure PreparePermission(var Request: JsonObject)
    var
        DocumentAttachment: Record "Document Attachment";
        CompanyInformation: Record "Company Information";
        DefCode: Code[20];
    begin
        SetCompanyName();
        DefCode := CreateDefinition();
        AddCompanyLine(DefCode, 1);
        AddLine(DefCode, LineTok, 0, Database::"Document Attachment");
        AddColumn(DefCode, LineTok, 1, '', RowNoPathTok, 0, DocumentAttachment.FieldNo("No."));
        DocumentAttachment.SetRange("No.", 'ATT302');
        DocumentAttachment.DeleteAll();
        DocumentAttachment.Init();
        DocumentAttachment."Table ID" := Database::Customer;
        DocumentAttachment."No." := 'ATT302';
        DocumentAttachment."File Name" := 'att302';
        DocumentAttachment.Insert();
        NewRequest(Request, DefCode);
        Request.Replace('tableId', Database::"Document Attachment");
        Request.Replace('tableView', StrSubstNo(NoViewTok, 'ATT302'));
        Commit();
        LowerPermissions.StopLoggingNAVPermissions();
        LowerPermissions.StartLoggingNAVPermissions();
        LowerPermissions.SetExactPermissionSet('Storage79 Test ori');
        LowerPermissions.AddPermissionSet('BIFROST API ori');
        LowerPermissions.AddPermissionSet('BIFROST DataExch ori');
        LowerPermissions.AddPermissionSet('Storage79 DxRows ori');
        LowerPermissions.AddPermissionSet('Storage79 Source ori');
        LibraryAssert.IsFalse(CompanyInformation.ReadPermission(), 'Restricted permissions are active.');
    end;

    local procedure AssertDenied(Request: JsonObject; TableId: Integer)
    var
        Response: JsonObject;
    begin
        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);
        LibraryAssert.AreEqual('PermissionDenied', Fixture.ReadText(Response, 'code'), 'code. ' + Fixture.ReadText(Response, 'error'));
        LibraryAssert.AreEqual('tableId', Fixture.ReadText(Response, 'parameter'), 'parameter.');
        LibraryAssert.AreEqual(Format(TableId, 0, 9), Fixture.ReadText(Response, 'received'), 'received.');
    end;

    local procedure AssertRoleExports(Request: JsonObject)
    var
        Response: JsonObject;
        FileText: Text;
    begin
        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);
        LowerPermissions.SetOutsideO365Scope();
        FileText := Fixture.Decode(Fixture.ReadText(Fixture.Data(Response), 'contentBase64'));
        LibraryAssert.AreEqual('{"Export":{"HeaderNo":"Test 302","Row":[{"No":"ATT302"}]}}', FileText, 'The file.');
    end;

    local procedure CheckSecondColumn(Path: Text[250]; ErrorPart: Text)
    var
        Request: JsonObject;
    begin
        AddColumn(NewDefinition(Request), LineTok, 2, 'Second', Path, 0, TargetCodeField());
        AssertRefused(Request, DefinitionParameterTok, ErrorPart);
    end;

    local procedure AssertRefused(Request: JsonObject; ParameterName: Text; ErrorPart: Text)
    var
        DataExch: Record "Data Exch.";
        Response: JsonObject;
        Before: Integer;
    begin
        Before := DataExch.Count();
        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);
        Fixture.AssertRefusal(Response, 'PreconditionFailed', ParameterName);
        LibraryAssert.IsTrue(Fixture.ReadText(Response, 'error').Contains(ErrorPart), Fixture.ReadText(Response, 'error'));
        LibraryAssert.AreEqual(Before, DataExch.Count(), 'No new entry.');
    end;

    // The AL boundary raises the error; the external API answers it as BusinessCentralError on dataExchDefCode.
    local procedure CheckUnreadable(DefCode: Code[20]; Request: JsonObject)
    begin
        AssertFails(Request, DefCode, 'Quantity');
        LibraryAssert.IsTrue(GetLastErrorText().Contains(LineTok), GetLastErrorText());
        LibraryAssert.IsFalse(GetLastErrorText().Contains('abc'), 'The value is not shown: ' + GetLastErrorText());

        asserterror DispatchIn(Request, 1033);
        LibraryAssert.IsTrue(GetLastErrorText().Contains('cannot be read as'), GetLastErrorText());
        asserterror DispatchIn(Request, 1039);
        LibraryAssert.IsTrue(GetLastErrorText().Contains('Ekki er hægt að lesa gildi'), GetLastErrorText());
        LibraryAssert.AreEqual(0, EntryCount(DefCode), 'No entry.');
    end;

    local procedure AssertFails(Request: JsonObject; DefCode: Code[20]; ErrorPart: Text)
    begin
        // asserterror rolls back the open transaction; commit the fixture so only the export is undone.
        Commit();
        asserterror Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);
        LibraryAssert.IsTrue(GetLastErrorText().Contains(ErrorPart), GetLastErrorText());
        LibraryAssert.AreEqual(0, EntryCount(DefCode), 'No entry.');
    end;

    local procedure DispatchIn(Request: JsonObject; LanguageId: Integer): JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        Confirmation: Codeunit "Storage Test Confirmation ori";
    begin
        exit(Confirmation.Dispatch(Dispatcher, "Message Type ori"::"DataExchange.Export.Run", Request, LanguageId, false));
    end;

    local procedure ExportText(Request: JsonObject; LanguageId: Integer): Text
    begin
        exit(Fixture.Decode(Fixture.ReadText(Fixture.Data(DispatchIn(Request, LanguageId)), 'contentBase64')));
    end;

    local procedure ExportBase64(Request: JsonObject): Text
    begin
        exit(Fixture.ReadText(Fixture.Data(DispatchIn(Request, 0)), 'contentBase64'));
    end;

    local procedure Export(Request: JsonObject) Root: JsonObject
    begin
        LibraryAssert.IsTrue(Root.ReadFrom(ExportText(Request, 0)), 'The file is a JSON object.');
    end;

    local procedure CheckBothLanguages(Request: JsonObject; Expected: Text)
    var
        LanguageId: Integer;
    begin
        foreach LanguageId in Languages() do
            LibraryAssert.IsTrue(ExportText(Request, LanguageId).Contains(Expected), Expected + ' expected in ' + ExportText(Request, LanguageId));
    end;

    local procedure Languages() Result: List of [Integer]
    begin
        Result.Add(1033);
        Result.Add(1039);
    end;

    local procedure ArrayCount(Root: JsonObject; Path: Text): Integer
    var
        Token: JsonToken;
    begin
        LibraryAssert.IsTrue(Root.SelectToken(Path, Token), Path);
        LibraryAssert.IsTrue(Token.IsArray(), Path + ' is a list.');
        exit(Token.AsArray().Count());
    end;

    local procedure ValueAt(Root: JsonObject; Path: Text): Text
    var
        Token: JsonToken;
    begin
        LibraryAssert.IsTrue(Root.SelectToken(Path, Token), Path);
        exit(Token.AsValue().AsText());
    end;

    local procedure DecimalAt(Root: JsonObject; Path: Text): Decimal
    var
        Token: JsonToken;
    begin
        LibraryAssert.IsTrue(Root.SelectToken(Path, Token), Path);
        exit(Token.AsValue().AsDecimal());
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

    local procedure TargetCodeField(): Integer
    var
        Target: Record "DataExch Test Target ori";
    begin
        exit(Target.FieldNo(Code));
    end;
}
