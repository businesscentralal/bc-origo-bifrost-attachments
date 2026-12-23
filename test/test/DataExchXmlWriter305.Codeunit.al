namespace Origo.Bifrost.Attachments.Test;

using Microsoft.Foundation.Attachment;
using Microsoft.Foundation.Company;
using Microsoft.Sales.Customer;
using Microsoft.Sales.History;
using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.IO;
using System.TestLibraries.Utilities;
using System.Utilities;

/// <summary>
/// Story #305: writing codeunit 10035209 DataExch Xml Writer, which writes several headers in one XML file, each
/// with only its own lines. Every scenario builds its own definition and records and goes through the public
/// dispatcher. The standard definition has a root on Company Information, headers on Customer and linked lines
/// on the test target, whose Name holds the customer number.
/// </summary>
codeunit 96271 "DataExch Xml Writer 305 ori"
{
    Subtype = Test;
    TestPermissions = Disabled;
    Permissions = tabledata "Sales Invoice Header" = rimd,
                  tabledata "Sales Invoice Line" = rimd;

    var
        Fixture: Codeunit "DataExch Fixture ori";
        LibraryAssert: Codeunit "Library Assert";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        RootCode: Code[20];
        HeaderCode: Code[20];
        LinesCode: Code[20];
        FirstTok: Label 'A305-1', Locked = true;
        SecondTok: Label 'A305-2', Locked = true;
        MoreTok: Label 'MORE', Locked = true;
        BothTok: Label 'A305-1|A305-2', Locked = true;
        CodeViewTok: Label 'WHERE(Code=FILTER(%1))', Locked = true;
        NoViewTok: Label 'WHERE(No.=FILTER(%1))', Locked = true;
        DefinitionParameterTok: Label 'dataExchDefCode', Locked = true;
        LineFiltersTok: Label 'lineFilters', Locked = true;
        WriterTok: Label '10035209', Locked = true;
        TwoInvoicesTok: Label '<Invoices><Company>CRONUS</Company><Invoice><No>A305-1</No><Line><ItemNo>R1</ItemNo></Line><Line><ItemNo>R3</ItemNo></Line></Invoice><Invoice><No>A305-2</No><Line><ItemNo>R2</ItemNo></Line></Invoice></Invoices>', Locked = true;

    /// <summary>AC1: two posted invoices in one call, each with its own lines and every line once.</summary>
    [Test]
    procedure Scenario_AC01_TwoInvoices()
    var
        SalesInvoiceHeader: Record "Sales Invoice Header";
        SalesInvoiceLine: Record "Sales Invoice Line";
        Request: JsonObject;
        DefCode: Code[20];
    begin
        Initialize();
        AddInvoice(FirstTok, 'I1|I2');
        AddInvoice(SecondTok, 'I3');
        DefCode := CreateDefinition();
        AddLine(DefCode, HeaderCode, 1, Database::"Sales Invoice Header", '', '/Invoices');
        AddColumn(DefCode, HeaderCode, 1, '/Invoice/No', SalesInvoiceHeader.FieldNo("No."));
        AddLine(DefCode, LinesCode, 0, Database::"Sales Invoice Line", HeaderCode, '/Invoices/Invoice');
        AddColumn(DefCode, LinesCode, 1, '', SalesInvoiceLine.FieldNo("Document No."));
        AddColumn(DefCode, LinesCode, 2, '/Line/ItemNo', SalesInvoiceLine.FieldNo("No."));
        SetLink(DefCode, LinesCode, 1, Database::"Sales Invoice Header", SalesInvoiceHeader.FieldNo("No."));
        NewRequest(Request, DefCode, Database::"Sales Invoice Line", 'WHERE(Document No.=FILTER(A305-1|A305-2))');
        AddItem(Request, HeaderCode, StrSubstNo(NoViewTok, BothTok));

        LibraryAssert.AreEqual(3, Fixture.ReadInt(Fixture.Data(Export(Request)), 'recordCount'), 'recordCount counts the main selection.');
        AssertFile(Request, '<Invoices><Company>CRONUS</Company><Invoice><No>A305-1</No><Line><ItemNo>I1</ItemNo></Line><Line><ItemNo>I2</ItemNo></Line></Invoice><Invoice><No>A305-2</No><Line><ItemNo>I3</ItemNo></Line></Invoice></Invoices>');
    end;

    /// <summary>AC1: the order of the line definition codes does not matter.</summary>
    [Test]
    procedure Scenario_AC01_CodeOrder()
    var
        Request: JsonObject;
    begin
        Initialize();
        RootCode := 'ZROOT';
        HeaderCode := 'YHEADER';
        LinesCode := 'ALINES';
        NewDefinition(Request);
        AssertFile(Request, TwoInvoicesTok);
    end;

    /// <summary>AC1: the same file when the header is the line definition that is run.</summary>
    [Test]
    procedure Scenario_AC01_RunHeader()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        Initialize();
        DefCode := NewDefinition(Request);
        Clear(Request);
        NewRequest(Request, DefCode, Database::Customer, StrSubstNo(NoViewTok, BothTok));
        Request.Replace('lineDef', HeaderCode);
        AddItem(Request, LinesCode, StrSubstNo(CodeViewTok, 'R*'));
        AssertFile(Request, TwoInvoicesTok);
    end;

    /// <summary>Clarification 7: a header on the table that is run takes the main selection without an item.</summary>
    [Test]
    procedure Scenario_HeaderOnRunTable()
    var
        Target: Record "DataExch Test Target ori";
        Request: JsonObject;
        DefCode: Code[20];
    begin
        Initialize();
        DefCode := CreateDefinition();
        AddLine(DefCode, HeaderCode, 1, Database::"DataExch Test Target ori", '', '/Invoices');
        AddColumn(DefCode, HeaderCode, 1, '/Invoice/No', Target.FieldNo(Code));
        AddLinkedTargets(DefCode, LinesCode, '/Invoices/Invoice', '/Line/ItemNo', Target.FieldNo(Code), Database::"DataExch Test Target ori", Target.FieldNo(Code));
        AddTarget('R1', '', 0);
        AddTarget('R2', '', 0);
        NewRequest(Request, DefCode, Database::"DataExch Test Target ori", StrSubstNo(CodeViewTok, 'R*'));
        AssertFile(Request, '<Invoices><Company>CRONUS</Company><Invoice><No>R1</No><Line><ItemNo>R1</ItemNo></Line></Invoice><Invoice><No>R2</No><Line><ItemNo>R2</ItemNo></Line></Invoice></Invoices>');
    end;

    /// <summary>Clarification 2: two line definitions of one header; the one that is run comes last.</summary>
    [Test]
    procedure Scenario_TwoLinkedLines()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        Initialize();
        DefCode := NewDefinition(Request);
        AddLinkedTargets(DefCode, MoreTok, '/Invoices/Invoice', '/Text/Code', TargetNameField(), Database::Customer, CustomerNoField());
        AssertFile(Request, '<Invoices><Company>CRONUS</Company><Invoice><No>A305-1</No><Text><Code>R1</Code></Text><Text><Code>R3</Code></Text><Line><ItemNo>R1</ItemNo></Line><Line><ItemNo>R3</ItemNo></Line></Invoice>' +
            '<Invoice><No>A305-2</No><Text><Code>R2</Code></Text><Line><ItemNo>R2</ItemNo></Line></Invoice></Invoices>');
    end;

    /// <summary>Clarification 2: linked lines in an element below the header element that a column of the header writes.</summary>
    [Test]
    procedure Scenario_ElementBelow()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        Initialize();
        DefCode := NewDefinition(Request);
        AddColumn(DefCode, HeaderCode, 2, '/Invoice/Lines', 0);
        SetTag(DefCode, LinesCode, '/Invoices/Invoice/Lines');
        AssertFile(Request, '<Invoices><Company>CRONUS</Company><Invoice><No>A305-1</No><Lines><Line><ItemNo>R1</ItemNo></Line><Line><ItemNo>R3</ItemNo></Line></Lines></Invoice>' +
            '<Invoice><No>A305-2</No><Lines><Line><ItemNo>R2</ItemNo></Line></Lines></Invoice></Invoices>');
    end;

    /// <summary>Clarification 2: a namespace is on every element, and linked lines are still placed.</summary>
    [Test]
    procedure Scenario_Namespace()
    var
        LineDef: Record "Data Exch. Line Def";
        Request: JsonObject;
        DefCode: Code[20];
    begin
        Initialize();
        DefCode := NewDefinition(Request);
        LineDef.Get(DefCode, RootCode);
        LineDef.Namespace := 'urn:test:305';
        LineDef.Modify();
        AddColumn(DefCode, HeaderCode, 2, '/Invoice/Lines', 0);
        SetTag(DefCode, LinesCode, '/Invoices/Invoice/Lines');
        AssertFile(Request, '<Invoices xmlns="urn:test:305"><Company>CRONUS</Company><Invoice><No>A305-1</No><Lines><Line><ItemNo>R1</ItemNo></Line><Line><ItemNo>R3</ItemNo></Line></Lines></Invoice>' +
            '<Invoice><No>A305-2</No><Lines><Line><ItemNo>R2</ItemNo></Line></Lines></Invoice></Invoices>');
    end;

    /// <summary>AC2: with a composite key a line follows the header that matches every part.</summary>
    [Test]
    procedure Scenario_AC02_CompositeKey()
    var
        Request: JsonObject;
    begin
        Initialize();
        NewCompositeDefinition(Request);
        AddTarget('R1', 'Same', 1);
        AddTarget('R2', 'Same', 2);
        AssertFile(Request, '<Invoices><Company>CRONUS</Company><Invoice><No>A305-1</No><Line><ItemNo>R1</ItemNo></Line></Invoice><Invoice><No>A305-2</No><Line><ItemNo>R2</ItemNo></Line></Invoice></Invoices>');
    end;

    /// <summary>AC2: a line that matches one part of the key only has no header.</summary>
    [Test]
    procedure Scenario_AC02_OnePart()
    var
        Request: JsonObject;
    begin
        Initialize();
        NewCompositeDefinition(Request);
        AddTarget('R1', 'Same', 1);
        AddTarget('R2', 'Same', 3);
        AssertRefused(Request, LineFiltersTok, '1 ', LinesCode);
    end;

    /// <summary>AC3 and clarification 4: a normal definition with one header gives the same bytes with codeunit 1283.</summary>
    [Test]
    procedure Scenario_AC03_SameAs1283()
    var
        DataExchDef: Record "Data Exch. Def";
        Customer: Record Customer;
        LineDef: Record "Data Exch. Line Def";
        Request: JsonObject;
        NewFile: Text;
        DefCode: Code[20];
    begin
        Initialize();
        DefCode := CreateDefinition();
        LineDef.Get(DefCode, RootCode);
        LineDef.Namespace := 'urn:test:305';
        LineDef.Modify();
        AddColumn(DefCode, RootCode, 3, '/Invoices[@lang]', 0);
        AddLine(DefCode, HeaderCode, 1, Database::Customer, '', '/Invoices');
        AddColumn(DefCode, HeaderCode, 1, '/Invoice/No', CustomerNoField());
        AddColumn(DefCode, HeaderCode, 2, '/Invoice[@id]', CustomerNoField());
        AddColumn(DefCode, HeaderCode, 3, '/Invoice/Party/Name', Customer.FieldNo(Name));
        AddColumn(DefCode, HeaderCode, 4, '/Invoice/Party/Note', Customer.FieldNo("Name 2"));
        SetNotBlank(DefCode, HeaderCode, 4);
        AddColumn(DefCode, HeaderCode, 5, '/Invoice/Total[@cur="ISK" and @kind="net"]', Customer.FieldNo("Credit Limit (LCY)"));
        AddLine(DefCode, LinesCode, 0, Database::"DataExch Test Target ori", '', '/Invoices/Invoice');
        AddColumn(DefCode, LinesCode, 1, '/Line/ItemNo', TargetCodeField());
        AddColumn(DefCode, LinesCode, 2, '/Line/Text', TargetNameField());
        AddCustomer(FirstTok, 'Þórður & Co', 5);
        AddTarget('R1', 'Æ<b>', 0);
        AddTarget('R2', '', 0);
        NewRequest(Request, DefCode, Database::"DataExch Test Target ori", StrSubstNo(CodeViewTok, 'R*'));
        AddItem(Request, HeaderCode, StrSubstNo(NoViewTok, FirstTok));

        NewFile := ExportBase64(Request);
        LibraryAssert.IsTrue(Fixture.Decode(NewFile).Contains('Þórður &amp; Co'), Fixture.Decode(NewFile));
        DataExchDef.Get(DefCode);
        DataExchDef."Reading/Writing Codeunit" := Codeunit::"Export Generic XML";
        DataExchDef.Modify();
        LibraryAssert.AreEqual(Fixture.Decode(ExportBase64(Request)), Fixture.Decode(NewFile), 'The text of codeunit 1283.');
        LibraryAssert.AreEqual(ExportBase64(Request), NewFile, 'The bytes of codeunit 1283.');
    end;

    /// <summary>AC3: codeunits 1283, 10035207 and 10035208 still refuse a header with several records, also with Parent Code.</summary>
    [Test]
    procedure Scenario_AC03_OtherWriters()
    var
        DataExchDef: Record "Data Exch. Def";
        ColumnDef: Record "Data Exch. Column Def";
        Request: JsonObject;
    begin
        Initialize();
        DataExchDef.Get(NewDefinition(Request));
        DataExchDef."Reading/Writing Codeunit" := Codeunit::"Export Generic XML";
        DataExchDef.Modify();
        AssertRefused(Request, LineFiltersTok, HeaderCode, HeaderCode);

        DataExchDef."File Type" := DataExchDef."File Type"::"Variable Text";
        DataExchDef."Column Separator" := DataExchDef."Column Separator"::Comma;
        DataExchDef."Reading/Writing Codeunit" := Codeunit::"DataExch Csv Writer ori";
        DataExchDef.Modify();
        AssertRefused(Request, LineFiltersTok, HeaderCode, HeaderCode);

        // JSON needs a place of its own for every name.
        ColumnDef.SetRange("Data Exch. Def Code", DataExchDef.Code);
        ColumnDef.SetRange("Data Exch. Line Def Code", LinesCode);
        ColumnDef.ModifyAll(Path, '');
        SetPath(DataExchDef.Code, RootCode, 1, '/Root');
        SetPath(DataExchDef.Code, RootCode, 2, '/Company');
        DataExchDef."File Type" := DataExchDef."File Type"::Json;
        DataExchDef."Reading/Writing Codeunit" := Codeunit::"DataExch Json Writer ori";
        DataExchDef.Modify();
        AssertRefused(Request, LineFiltersTok, HeaderCode, HeaderCode);
    end;

    /// <summary>AC4: another File Type is refused.</summary>
    [Test]
    procedure Scenario_AC04_FileType()
    var
        DataExchDef: Record "Data Exch. Def";
        Request: JsonObject;
    begin
        Initialize();
        DataExchDef.Get(NewDefinition(Request));
        DataExchDef."File Type" := DataExchDef."File Type"::Json;
        DataExchDef.Modify();
        AssertRefused(Request, DefinitionParameterTok, WriterTok, DataExchDef.Code);
    end;

    /// <summary>AC4: no root, two roots and a root that is the line that is run are refused.</summary>
    [Test]
    procedure Scenario_AC04_Root()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        Initialize();
        DefCode := NewDefinition(Request);
        SetTag(DefCode, RootCode, '/Other');
        AssertRefused(Request, DefinitionParameterTok, DefCode, DefCode);
        SetTag(DefCode, RootCode, '');

        AddLine(DefCode, MoreTok, 1, Database::"Company Information", '', '');
        AssertRefused(Request, DefinitionParameterTok, '2', DefCode);
        SetTag(DefCode, MoreTok, '/Invoices');
        AddColumn(DefCode, MoreTok, 1, '/More', 0);

        Request.Replace('lineDef', RootCode);
        Request.Replace('tableId', Database::"Company Information");
        Request.Remove('tableView');
        Request.Remove(LineFiltersTok);
        AssertRefused(Request, DefinitionParameterTok, RootCode, DefCode);
    end;

    /// <summary>AC4: another line definition without a mapping is refused; table 0 counts as none.</summary>
    [Test]
    procedure Scenario_AC04_NoMapping()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        Initialize();
        DefCode := NewDefinition(Request);
        AddLine(DefCode, MoreTok, 0, 0, '', '/Invoices');
        AddColumn(DefCode, MoreTok, 1, '/More', 0);
        AssertRefused(Request, DefinitionParameterTok, MoreTok, DefCode);
    end;

    /// <summary>AC4: a Parent Code that is unknown, is the root or is linked itself is refused.</summary>
    [Test]
    procedure Scenario_AC04_Parent()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        Initialize();
        DefCode := NewDefinition(Request);
        SetParent(DefCode, LinesCode, 'NOWHERE');
        AssertRefused(Request, DefinitionParameterTok, 'NOWHERE', DefCode);
        SetParent(DefCode, LinesCode, RootCode);
        AssertRefused(Request, DefinitionParameterTok, RootCode, DefCode);
        SetParent(DefCode, LinesCode, HeaderCode);

        AddLinkedTargets(DefCode, MoreTok, '/Invoices/Invoice/Line', '/More/Code', TargetNameField(), Database::"DataExch Test Target ori", TargetNameField());
        SetParent(DefCode, MoreTok, LinesCode);
        AssertRefused(Request, DefinitionParameterTok, MoreTok, DefCode);
    end;

    /// <summary>AC4: a Parent Code without a key mapping, and a key that does not fit the header, are refused.</summary>
    [Test]
    procedure Scenario_AC04_Link()
    var
        Customer: Record Customer;
        Request: JsonObject;
        DefCode: Code[20];
    begin
        Initialize();
        DefCode := NewDefinition(Request);
        SetLink(DefCode, LinesCode, 1, 0, 0);
        AssertRefused(Request, DefinitionParameterTok, 'Target Field ID', DefCode);
        SetLink(DefCode, LinesCode, 1, Database::"Sales Invoice Header", 3);
        AssertRefused(Request, DefinitionParameterTok, '112', DefCode);
        SetLink(DefCode, LinesCode, 1, Database::Customer, Customer.FieldNo("Name 2"));
        AssertRefused(Request, DefinitionParameterTok, 'Target Field ID 4', DefCode);
    end;

    /// <summary>AC4: columns outside the first element, an attribute before its element and a line without a Path are refused.</summary>
    [Test]
    procedure Scenario_AC04_Paths()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        Initialize();
        DefCode := NewDefinition(Request);
        AddColumn(DefCode, HeaderCode, 2, '/Other/No', 0);
        AssertRefused(Request, DefinitionParameterTok, '2', DefCode);
        SetPath(DefCode, HeaderCode, 2, '/Invoice[@id]');
        AssertRefusedParts(Export(Request), 0);
        SetPath(DefCode, HeaderCode, 1, '/Invoice[@no]');
        AssertRefused(Request, DefinitionParameterTok, HeaderCode, DefCode);
        SetPath(DefCode, HeaderCode, 1, '/Invoice/No');
        SetPath(DefCode, LinesCode, 2, '');
        AssertRefused(Request, DefinitionParameterTok, LinesCode, DefCode);
    end;

    /// <summary>AC4: linked lines need the element of their header, or an element that it writes.</summary>
    [Test]
    procedure Scenario_AC04_LinkedTag()
    var
        Request: JsonObject;
        DefCode: Code[20];
        LineTag: Text;
    begin
        Initialize();
        DefCode := NewDefinition(Request);
        foreach LineTag in '|/Invoices|/Invoices/Other|/Invoices/Invoice/Lines|/Invoices/Invoice[No=A305-1]|//def:Invoice|/Invoices/*'.Split('|') do begin
            SetTag(DefCode, LinesCode, LineTag);
            AssertRefused(Request, DefinitionParameterTok, '/Invoices/Invoice', DefCode);
        end;
    end;

    /// <summary>AC4: a line without Parent Code must not point into a header with linked lines.</summary>
    [Test]
    procedure Scenario_AC04_UnlinkedTag()
    var
        Request: JsonObject;
        DefCode: Code[20];
        LineTag: Text;
    begin
        Initialize();
        DefCode := NewDefinition(Request);
        AddLine(DefCode, MoreTok, 0, Database::"Company Information", '', '/Invoices');
        AddCompanyColumn(DefCode, MoreTok, 1, '/More', 'M');
        AssertFile(Request, TwoInvoicesText().Replace('</Invoices>', '<More>M</More></Invoices>'));

        foreach LineTag in '/Invoices/Invoice|/Invoices/Invoice/No|/Invoices/Invoice[No=A305-1]|//def:Invoice'.Split('|') do begin
            SetTag(DefCode, MoreTok, LineTag);
            AssertRefused(Request, DefinitionParameterTok, MoreTok, DefCode);
        end;
    end;

    /// <summary>AC4: all problems of a definition are answered together, before any write.</summary>
    [Test]
    procedure Scenario_AC04_AllProblems()
    var
        DataExchDef: Record "Data Exch. Def";
        Request: JsonObject;
    begin
        Initialize();
        DataExchDef.Get(NewDefinition(Request));
        DataExchDef."File Type" := DataExchDef."File Type"::Json;
        DataExchDef.Modify();
        AddLine(DataExchDef.Code, MoreTok, 1, 0, '', '');
        SetLink(DataExchDef.Code, LinesCode, 1, 0, 0);
        SetTag(DataExchDef.Code, LinesCode, '/Invoices');
        AssertRefusedParts(Export(Request), 5);
    end;

    /// <summary>AC5: a selected line without a selected header is refused on lineFilters and names the count, not the key.</summary>
    [Test]
    procedure Scenario_AC05_LostLine()
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        Initialize();
        NewDefinition(Request);
        Request.Remove(LineFiltersTok);
        AddItem(Request, HeaderCode, StrSubstNo(NoViewTok, SecondTok));
        AssertRefused(Request, LineFiltersTok, '2 ', LinesCode);
        Response := Export(Request);
        LibraryAssert.IsFalse(Fixture.ReadText(Response, 'error').Contains(FirstTok), 'The key value is not shown.');
    end;

    /// <summary>AC5: two selected headers with the same key are refused, together with a lost line.</summary>
    [Test]
    procedure Scenario_AC05_SameKey()
    var
        Request: JsonObject;
    begin
        Initialize();
        NewNameDefinition(Request);
        AddTarget('R1', 'Same', 0);
        AssertRefused(Request, LineFiltersTok, '2 ', HeaderCode);

        AddTarget('R2', 'Other', 0);
        AssertRefusedParts(Export(Request), 2);
    end;

    /// <summary>AC5: a header without lines is written without line elements.</summary>
    [Test]
    procedure Scenario_AC05_NoLines()
    var
        Request: JsonObject;
    begin
        Initialize();
        NewDefinition(Request);
        Request.Replace('tableView', StrSubstNo(CodeViewTok, 'R2'));
        AssertFile(Request, '<Invoices><Company>CRONUS</Company><Invoice><No>A305-1</No></Invoice><Invoice><No>A305-2</No><Line><ItemNo>R2</ItemNo></Line></Invoice></Invoices>');
    end;

    /// <summary>Clarification 5: with Data Exch. Field Grouping one group is one header.</summary>
    [Test]
    procedure Scenario_GroupedHeader()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        Initialize();
        DefCode := NewNameDefinition(Request);
        AddGrouping(DefCode, HeaderCode, Database::Customer, CustomerNameField());
        AddTarget('R1', 'Same', 0);
        AddTarget('R2', 'Same', 0);
        AssertFile(Request, '<Invoices><Company>CRONUS</Company><Invoice><No>Same</No><Line><ItemNo>R1</ItemNo></Line><Line><ItemNo>R2</ItemNo></Line></Invoice></Invoices>');
    end;

    /// <summary>A group of lines that belong to different headers would hide a line, so it is refused.</summary>
    [Test]
    procedure Scenario_MixedGroup()
    var
        Target: Record "DataExch Test Target ori";
        Request: JsonObject;
        DefCode: Code[20];
    begin
        Initialize();
        DefCode := NewDefinition(Request);
        AddGrouping(DefCode, LinesCode, Database::"DataExch Test Target ori", Target.FieldNo(Amount));
        AssertRefused(Request, LineFiltersTok, '1 ', LinesCode);
    end;

    /// <summary>Clarification 5: when a transformation rule makes the mapped keys differ, the export fails and rolls back.</summary>
    [Test]
    procedure Scenario_TransformedKey()
    var
        TransformationRule: Record "Transformation Rule";
        FieldMapping: Record "Data Exch. Field Mapping";
        Request: JsonObject;
        DefCode: Code[20];
    begin
        Initialize();
        DefCode := NewNameDefinition(Request);
        Request.Remove(LineFiltersTok);
        AddItem(Request, HeaderCode, StrSubstNo(NoViewTok, FirstTok));
        AddTarget('R1', 'Same', 0);
        if not TransformationRule.Get('A305') then begin
            TransformationRule.Code := 'A305';
            TransformationRule."Transformation Type" := TransformationRule."Transformation Type"::Uppercase;
            TransformationRule.Insert();
        end;
        FieldMapping.Get(DefCode, LinesCode, Database::"DataExch Test Target ori", 1, TargetNameField());
        FieldMapping."Transformation Rule" := 'A305';
        FieldMapping.Modify();
        AssertFails(Request, DefCode, HeaderCode);
    end;

    /// <summary>Clarification 2: a header that does not write the element of its lines fails the call instead of dropping them.</summary>
    [Test]
    procedure Scenario_MissingElement()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        Initialize();
        DefCode := NewDefinition(Request);
        AddColumn(DefCode, HeaderCode, 2, '/Invoice/Lines', 0);
        SetNotBlank(DefCode, HeaderCode, 2);
        SetTag(DefCode, LinesCode, '/Invoices/Invoice/Lines');
        AssertFails(Request, DefCode, '/Invoices/Invoice/Lines');
    end;

    /// <summary>Clarification 4: a Data Line Tag that the file does not have fails the call; codeunit 1283 drops the lines.</summary>
    [Test]
    procedure Scenario_UnknownTag()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        Initialize();
        DefCode := NewDefinition(Request);
        AddLine(DefCode, MoreTok, 0, Database::"Company Information", '', '/Invoices/Nowhere');
        AddCompanyColumn(DefCode, MoreTok, 1, '/More', 'M');
        AssertFails(Request, DefCode, '/Invoices/Nowhere');
    end;

    /// <summary>AC6: the staged and the stored file are the inline file, and a call leaves one entry and no filter rows.</summary>
    [Test]
    procedure Scenario_AC06_Delivery()
    var
        DataExch: Record "Data Exch.";
        TableFilter: Record "Data Exch. Table Filter";
        MockState: Codeunit "Storage Mock State";
        Staging: Codeunit "Blob Staging ori";
        TempBlob: Codeunit "Temp Blob";
        Request: JsonObject;
        Data: JsonObject;
        InlineFile: Text;
        ContentType: Text;
        FileName: Text;
        StagingId: Guid;
        DefCode: Code[20];
        EntriesBefore: Integer;
        FiltersBefore: Integer;
    begin
        Initialize();
        Fixture.InitializeStorage();
        DefCode := NewDefinition(Request);
        EntriesBefore := DataExch.Count();
        FiltersBefore := TableFilter.Count();
        InlineFile := ExportBase64(Request);
        LibraryAssert.AreEqual(EntriesBefore + 1, DataExch.Count(), 'One new entry; none for further lines.');
        LibraryAssert.AreEqual(1, EntryCount(DefCode), 'It belongs to the definition.');
        LibraryAssert.AreEqual(FiltersBefore, TableFilter.Count(), 'No table filter rows are left.');

        Request.Remove('inline');
        Request.Add('storageCode', Fixture.StorageCode());
        Request.Add('path', 'out/a305.xml');
        AssertSuccess(Export(Request));
        LibraryAssert.AreEqual(InlineFile, MockState.GetFileContent('out/a305.xml'), 'The stored file.');

        Request.Remove('storageCode');
        Request.Remove('path');
        Request.Add('output', 'staged');
        Data := Fixture.Data(Export(Request));
        LibraryAssert.AreEqual('application/xml', Fixture.ReadText(Data, 'contentType'), 'The content type.');
        Evaluate(StagingId, Fixture.ReadText(Data, 'stagingId'));
        LibraryAssert.IsTrue(Staging.Take(StagingId, TempBlob, ContentType, FileName), 'The staged file exists.');
        LibraryAssert.AreEqual(Fixture.ReadInt(Data, 'byteSize'), TempBlob.Length(), 'The staged size.');
        LibraryAssert.AreEqual(Fixture.Decode(InlineFile), ReadBlob(TempBlob), 'The staged file.');
    end;

    /// <summary>AC6: a call that fails in the writer leaves no entry, no filter rows, no stored file and no staged file.</summary>
    [Test]
    procedure Scenario_AC06_RolledBack()
    var
        DataExch: Record "Data Exch.";
        TableFilter: Record "Data Exch. Table Filter";
        MockState: Codeunit "Storage Mock State";
        Request: JsonObject;
        DefCode: Code[20];
        EntriesBefore: Integer;
        FiltersBefore: Integer;
    begin
        Initialize();
        Fixture.InitializeStorage();
        DefCode := NewDefinition(Request);
        AddColumn(DefCode, HeaderCode, 2, '/Invoice/Lines', 0);
        SetNotBlank(DefCode, HeaderCode, 2);
        SetTag(DefCode, LinesCode, '/Invoices/Invoice/Lines');
        Request.Remove('inline');
        Request.Add('storageCode', Fixture.StorageCode());
        Request.Add('path', 'out/a305-failed.xml');
        EntriesBefore := DataExch.Count();
        FiltersBefore := TableFilter.Count();
        AssertFails(Request, DefCode, LinesCode);
        LibraryAssert.AreEqual(EntriesBefore, DataExch.Count(), 'No entry of any line definition.');
        LibraryAssert.AreEqual(FiltersBefore, TableFilter.Count(), 'No table filter rows.');
        LibraryAssert.IsFalse(MockState.HasFile('out/a305-failed.xml'), 'No stored file.');

        Request.Remove('storageCode');
        Request.Remove('path');
        Request.Add('output', 'staged');
        AssertFails(Request, DefCode, LinesCode);
        LibraryAssert.AreEqual(EntriesBefore, DataExch.Count(), 'No entry with output staged.');
    end;

    /// <summary>AC7: read permission is needed on the table of the header.</summary>
    [Test]
    [TestPermissions(TestPermissions::Restrictive)]
    procedure Scenario_AC07_NoHeaderRead()
    var
        Request: JsonObject;
    begin
        PreparePermission(Request);
        LowerPermissions.AddPermissionSet('Att303 TblFilter ori');
        AssertDenied(Request, Database::"Company Information");

        LowerPermissions.AddPermissionSet('Att302 CompInfo ori');
        AssertRoleExports(Request);
    end;

    /// <summary>AC7: permission is needed on table 1233, without and with lineFilters.</summary>
    [Test]
    [TestPermissions(TestPermissions::Restrictive)]
    procedure Scenario_AC07_NoFilterTable()
    var
        Request: JsonObject;
    begin
        PreparePermission(Request);
        LowerPermissions.AddPermissionSet('Att302 CompInfo ori');
        AssertDenied(Request, Database::"Data Exch. Table Filter");
        AddItem(Request, HeaderCode, 'WHERE(Name=FILTER(Test 305))');
        AssertDenied(Request, Database::"Data Exch. Table Filter");

        LowerPermissions.AddPermissionSet('Att303 TblFilter ori');
        Request.Remove(LineFiltersTok);
        AssertRoleExports(Request);
    end;

    /// <summary>AC8: a header with linked lines, more than one record and no item is refused; one record is enough without an item.</summary>
    [Test]
    procedure Scenario_AC08_NoItem()
    var
        Target: Record "DataExch Test Target ori";
        Request: JsonObject;
        DefCode: Code[20];
    begin
        Initialize();
        DefCode := CreateDefinition();
        AddLine(DefCode, HeaderCode, 1, Database::"DataExch Test Target ori", '', '/Invoices');
        AddColumn(DefCode, HeaderCode, 1, '/Invoice/No', Target.FieldNo(Name));
        AddLine(DefCode, LinesCode, 0, Database::Customer, HeaderCode, '/Invoices/Invoice');
        AddColumn(DefCode, LinesCode, 1, '/Line/ItemNo', CustomerNoField());
        SetLink(DefCode, LinesCode, 1, Database::"DataExch Test Target ori", Target.FieldNo(Name));
        AddCustomer(FirstTok, 'One', 0);
        AddTarget('H1', FirstTok, 0);
        NewRequest(Request, DefCode, Database::Customer, StrSubstNo(NoViewTok, FirstTok));
        AssertFile(Request, '<Invoices><Company>CRONUS</Company><Invoice><No>A305-1</No><Line><ItemNo>A305-1</ItemNo></Line></Invoice></Invoices>');

        AddTarget('H2', SecondTok, 0);
        AssertRefused(Request, LineFiltersTok, HeaderCode, HeaderCode);

        // The same for a header of another Line Type.
        SetLineType(DefCode, HeaderCode, 0);
        AssertRefused(Request, LineFiltersTok, HeaderCode, HeaderCode);
    end;

    /// <summary>Clarification 7: a header without linked lines still writes one record.</summary>
    [Test]
    procedure Scenario_UnlinkedHeader()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        Initialize();
        DefCode := NewDefinition(Request);
        SetParent(DefCode, LinesCode, '');
        SetTag(DefCode, LinesCode, '/Invoices');
        AssertRefused(Request, LineFiltersTok, HeaderCode, HeaderCode);
    end;

    /// <summary>Clarification 7: the root writes one record, so a root of Line Type Detail that selects several is refused.</summary>
    [Test]
    procedure Scenario_RootOneRecord()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        Initialize();
        DefCode := CreateDefinition();
        AddLine(DefCode, HeaderCode, 1, Database::"Company Information", '', '/Invoices');
        AddCompanyColumn(DefCode, HeaderCode, 1, '/Invoice/No', 'H');
        AddLine(DefCode, LinesCode, 0, Database::"Company Information", HeaderCode, '/Invoices/Invoice');
        AddCompanyColumn(DefCode, LinesCode, 1, '/Line/ItemNo', 'H');
        SetLink(DefCode, LinesCode, 1, Database::"Company Information", CompanyNameField());
        MoveRootToTarget(DefCode);
        AddTarget('T1', '', 0);
        NewRequest(Request, DefCode, Database::"Company Information", '');
        AssertFile(Request, '<Invoices><Company>T1</Company><Invoice><No>H</No><Line><ItemNo>H</ItemNo></Line></Invoice></Invoices>');

        AddTarget('T2', '', 0);
        AssertRefused(Request, LineFiltersTok, RootCode, RootCode);
    end;

    /// <summary>AC9: the refusals of the definition, of the selection and of a missing item are Icelandic at 1039 and English at 1033.</summary>
    [Test]
    procedure Scenario_AC09_Icelandic()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        Initialize();
        DefCode := NewDefinition(Request);
        Request.Remove(LineFiltersTok);
        AddItem(Request, HeaderCode, StrSubstNo(NoViewTok, SecondTok));
        AssertTexts(Request, 'have no selected header', 'Select the same documents', 'eiga engan valinn haus', 'Veldu sömu skjöl');
        Request.Remove(LineFiltersTok);
        AssertTexts(Request, 'has no item in lineFilters', 'Send lineFilters', 'hefur engan lið í lineFilters', 'Sendu lineFilters');
        SetParent(DefCode, LinesCode, 'NOWHERE');
        AssertTexts(Request, 'is not a line definition', 'Correct what the error names', 'er ekki línuskilgreining', 'Leiðréttu');
    end;

    /// <summary>AC9: the refusal of lineFilters for another writer names codeunit 10035209.</summary>
    [Test]
    procedure Scenario_WriterText()
    var
        DataExchDef: Record "Data Exch. Def";
        Request: JsonObject;
    begin
        Initialize();
        DataExchDef.Get(NewDefinition(Request));
        DataExchDef."Reading/Writing Codeunit" := Codeunit::"Exp. Writing Gen. Jnl.";
        DataExchDef.Modify();
        AssertTexts(Request, WriterTok, WriterTok, WriterTok, WriterTok);
    end;

    local procedure Initialize()
    var
        Target: Record "DataExch Test Target ori";
    begin
        SetLineCodes();
        Target.DeleteAll();
    end;

    local procedure SetLineCodes()
    begin
        RootCode := 'AROOT';
        HeaderCode := 'HEADER';
        LinesCode := 'LINES';
    end;

    // Two customers as headers; R1 and R3 belong to the first one, R2 to the second.
    local procedure NewDefinition(var Request: JsonObject) DefCode: Code[20]
    begin
        DefCode := CreateDefinition();
        AddLine(DefCode, HeaderCode, 1, Database::Customer, '', '/Invoices');
        AddColumn(DefCode, HeaderCode, 1, '/Invoice/No', CustomerNoField());
        AddLinkedTargets(DefCode, LinesCode, '/Invoices/Invoice', '/Line/ItemNo', TargetNameField(), Database::Customer, CustomerNoField());
        AddCustomer(FirstTok, 'One', 0);
        AddCustomer(SecondTok, 'Two', 0);
        AddTarget('R1', FirstTok, 0);
        AddTarget('R2', SecondTok, 0);
        AddTarget('R3', FirstTok, 0);
        NewCustomerRequest(Request, DefCode);
    end;

    // The key is the customer name, and both customers have the name Same.
    local procedure NewNameDefinition(var Request: JsonObject) DefCode: Code[20]
    begin
        DefCode := CreateDefinition();
        AddLine(DefCode, HeaderCode, 1, Database::Customer, '', '/Invoices');
        AddColumn(DefCode, HeaderCode, 1, '/Invoice/No', CustomerNameField());
        AddLinkedTargets(DefCode, LinesCode, '/Invoices/Invoice', '/Line/ItemNo', TargetNameField(), Database::Customer, CustomerNameField());
        AddCustomer(FirstTok, 'Same', 0);
        AddCustomer(SecondTok, 'Same', 0);
        NewCustomerRequest(Request, DefCode);
    end;

    // The key is the customer name with the credit limit; the names are the same.
    local procedure NewCompositeDefinition(var Request: JsonObject) DefCode: Code[20]
    var
        Customer: Record Customer;
        Target: Record "DataExch Test Target ori";
    begin
        DefCode := CreateDefinition();
        AddLine(DefCode, HeaderCode, 1, Database::Customer, '', '/Invoices');
        AddColumn(DefCode, HeaderCode, 1, '/Invoice/No', CustomerNoField());
        AddColumn(DefCode, HeaderCode, 2, '', CustomerNameField());
        AddColumn(DefCode, HeaderCode, 3, '', Customer.FieldNo("Credit Limit (LCY)"));
        AddLinkedTargets(DefCode, LinesCode, '/Invoices/Invoice', '/Line/ItemNo', TargetNameField(), Database::Customer, CustomerNameField());
        AddColumn(DefCode, LinesCode, 3, '', Target.FieldNo(Amount));
        SetLink(DefCode, LinesCode, 3, Database::Customer, Customer.FieldNo("Credit Limit (LCY)"));
        AddCustomer(FirstTok, 'Same', 1);
        AddCustomer(SecondTok, 'Same', 2);
        NewCustomerRequest(Request, DefCode);
    end;

    local procedure NewCustomerRequest(var Request: JsonObject; DefCode: Code[20])
    begin
        NewRequest(Request, DefCode, Database::"DataExch Test Target ori", StrSubstNo(CodeViewTok, 'R*'));
        AddItem(Request, HeaderCode, StrSubstNo(NoViewTok, BothTok));
    end;

    // Lines on the test target: column 1 is the key and has no Path, column 2 writes the code.
    local procedure AddLinkedTargets(DefCode: Code[20]; LineCode: Code[20]; LineTag: Text; CodePath: Text; KeyField: Integer; HeaderTable: Integer; HeaderField: Integer)
    begin
        AddLine(DefCode, LineCode, 0, Database::"DataExch Test Target ori", HeaderCode, LineTag);
        AddColumn(DefCode, LineCode, 1, '', KeyField);
        AddColumn(DefCode, LineCode, 2, CodePath, TargetCodeField());
        SetLink(DefCode, LineCode, 1, HeaderTable, HeaderField);
    end;

    // The definition with its root: Invoices with the element Company.
    local procedure CreateDefinition() DefCode: Code[20]
    var
        DataExchDef: Record "Data Exch. Def";
    begin
        DefCode := Fixture.NewCode('DXX');
        DataExchDef.Init();
        DataExchDef.Code := DefCode;
        DataExchDef.Name := 'Test XML export';
        DataExchDef.Type := DataExchDef.Type::"Generic Export";
        DataExchDef."File Type" := DataExchDef."File Type"::Xml;
        DataExchDef."Reading/Writing Codeunit" := Codeunit::"DataExch Xml Writer ori";
        DataExchDef.Insert();
        AddLine(DefCode, RootCode, 1, Database::"Company Information", '', '');
        AddColumn(DefCode, RootCode, 1, '/Invoices', 0);
        AddCompanyColumn(DefCode, RootCode, 2, '/Invoices/Company', 'CRONUS');
    end;

    local procedure AddLine(DefCode: Code[20]; LineCode: Code[20]; LineType: Integer; TableId: Integer; ParentCode: Code[20]; LineTag: Text)
    var
        LineDef: Record "Data Exch. Line Def";
        Mapping: Record "Data Exch. Mapping";
    begin
        LineDef.Init();
        LineDef."Data Exch. Def Code" := DefCode;
        LineDef.Code := LineCode;
        LineDef.Name := LineCode;
        LineDef."Line Type" := LineType;
        LineDef."Parent Code" := ParentCode;
        LineDef."Data Line Tag" := CopyStr(LineTag, 1, MaxStrLen(LineDef."Data Line Tag"));
        LineDef.Insert();
        Mapping.Init();
        Mapping."Data Exch. Def Code" := DefCode;
        Mapping."Data Exch. Line Def Code" := LineCode;
        Mapping."Table ID" := TableId;
        Mapping.Name := LineCode;
        Mapping."Mapping Codeunit" := Codeunit::"Export Mapping";
        Mapping.Insert();
    end;

    // Adds a Text column; field 0 adds no field mapping, so the column is empty.
    local procedure AddColumn(DefCode: Code[20]; LineCode: Code[20]; ColumnNo: Integer; ColumnPath: Text; FieldId: Integer)
    var
        ColumnDef: Record "Data Exch. Column Def";
        LineDef: Record "Data Exch. Line Def";
        Mapping: Record "Data Exch. Mapping";
        FieldMapping: Record "Data Exch. Field Mapping";
    begin
        ColumnDef.Init();
        ColumnDef."Data Exch. Def Code" := DefCode;
        ColumnDef."Data Exch. Line Def Code" := LineCode;
        ColumnDef."Column No." := ColumnNo;
        ColumnDef.Name := 'C' + Format(ColumnNo, 0, 9);
        ColumnDef.Path := CopyStr(ColumnPath, 1, MaxStrLen(ColumnDef.Path));
        ColumnDef.Insert();
        LineDef.Get(DefCode, LineCode);
        LineDef."Column Count" := ColumnNo;
        LineDef.Modify();
        if FieldId = 0 then
            exit;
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

    // A column on Company Information with a fixed value.
    local procedure AddCompanyColumn(DefCode: Code[20]; LineCode: Code[20]; ColumnNo: Integer; ColumnPath: Text; ColumnValue: Text[250])
    var
        CompanyInformation: Record "Company Information";
        FieldMapping: Record "Data Exch. Field Mapping";
    begin
        AddColumn(DefCode, LineCode, ColumnNo, ColumnPath, CompanyInformation.FieldNo(Name));
        FieldMapping.Get(DefCode, LineCode, Database::"Company Information", ColumnNo, CompanyInformation.FieldNo(Name));
        FieldMapping."Use Default Value" := true;
        FieldMapping."Default Value" := ColumnValue;
        FieldMapping.Modify();
    end;

    // The root as a Detail line on the test target, with its code as Company.
    local procedure MoveRootToTarget(DefCode: Code[20])
    var
        FieldMapping: Record "Data Exch. Field Mapping";
        Mapping: Record "Data Exch. Mapping";
    begin
        SetLineType(DefCode, RootCode, 0);
        FieldMapping.Get(DefCode, RootCode, Database::"Company Information", 2, CompanyNameField());
        FieldMapping.Delete();
        FieldMapping."Table ID" := Database::"DataExch Test Target ori";
        FieldMapping."Field ID" := TargetCodeField();
        FieldMapping."Use Default Value" := false;
        FieldMapping."Default Value" := '';
        FieldMapping.Insert();
        Mapping.Get(DefCode, RootCode, Database::"Company Information");
        Mapping.Delete();
        Mapping."Table ID" := Database::"DataExch Test Target ori";
        Mapping.Insert();
    end;

    local procedure SetLink(DefCode: Code[20]; LineCode: Code[20]; ColumnNo: Integer; HeaderTable: Integer; HeaderField: Integer)
    var
        FieldMapping: Record "Data Exch. Field Mapping";
    begin
        FieldMapping.SetRange("Data Exch. Def Code", DefCode);
        FieldMapping.SetRange("Data Exch. Line Def Code", LineCode);
        FieldMapping.SetRange("Column No.", ColumnNo);
        FieldMapping.FindFirst();
        FieldMapping."Target Table ID" := HeaderTable;
        FieldMapping."Target Field ID" := HeaderField;
        FieldMapping.Modify();
    end;

    local procedure SetTag(DefCode: Code[20]; LineCode: Code[20]; LineTag: Text)
    var
        LineDef: Record "Data Exch. Line Def";
    begin
        LineDef.Get(DefCode, LineCode);
        LineDef."Data Line Tag" := CopyStr(LineTag, 1, MaxStrLen(LineDef."Data Line Tag"));
        LineDef.Modify();
    end;

    local procedure SetParent(DefCode: Code[20]; LineCode: Code[20]; ParentCode: Code[20])
    var
        LineDef: Record "Data Exch. Line Def";
    begin
        LineDef.Get(DefCode, LineCode);
        LineDef."Parent Code" := ParentCode;
        LineDef.Modify();
    end;

    local procedure SetLineType(DefCode: Code[20]; LineCode: Code[20]; LineType: Integer)
    var
        LineDef: Record "Data Exch. Line Def";
    begin
        LineDef.Get(DefCode, LineCode);
        LineDef."Line Type" := LineType;
        LineDef.Modify();
    end;

    local procedure SetPath(DefCode: Code[20]; LineCode: Code[20]; ColumnNo: Integer; ColumnPath: Text)
    var
        ColumnDef: Record "Data Exch. Column Def";
    begin
        ColumnDef.Get(DefCode, LineCode, ColumnNo);
        ColumnDef.Path := CopyStr(ColumnPath, 1, MaxStrLen(ColumnDef.Path));
        ColumnDef.Modify();
    end;

    local procedure SetNotBlank(DefCode: Code[20]; LineCode: Code[20]; ColumnNo: Integer)
    var
        ColumnDef: Record "Data Exch. Column Def";
    begin
        ColumnDef.Get(DefCode, LineCode, ColumnNo);
        ColumnDef."Export If Not Blank" := true;
        ColumnDef.Modify();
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

    local procedure AddCustomer(CustomerNo: Code[20]; CustomerName: Text[100]; CreditLimit: Decimal)
    var
        Customer: Record Customer;
    begin
        if Customer.Get(CustomerNo) then
            Customer.Delete();
        Customer.Init();
        Customer."No." := CustomerNo;
        Customer.Name := CustomerName;
        Customer."Credit Limit (LCY)" := CreditLimit;
        Customer.Insert();
    end;

    local procedure AddInvoice(InvoiceNo: Code[20]; ItemNos: Text)
    var
        SalesInvoiceHeader: Record "Sales Invoice Header";
        SalesInvoiceLine: Record "Sales Invoice Line";
        ItemNo: Text;
    begin
        SalesInvoiceHeader.Init();
        SalesInvoiceHeader."No." := InvoiceNo;
        SalesInvoiceHeader.Insert();
        SalesInvoiceLine."Document No." := InvoiceNo;
        foreach ItemNo in ItemNos.Split('|') do begin
            SalesInvoiceLine."Line No." += 10000;
            SalesInvoiceLine."No." := CopyStr(ItemNo, 1, MaxStrLen(SalesInvoiceLine."No."));
            SalesInvoiceLine.Insert();
        end;
    end;

    local procedure AddTarget(TargetCode: Code[20]; TargetName: Text[100]; TargetAmount: Decimal)
    var
        Target: Record "DataExch Test Target ori";
        LineNo: Integer;
    begin
        if Target.FindLast() then
            LineNo := Target."Line No.";
        Target.Init();
        Target."Data Exch. No." := 305;
        Target."Line No." := LineNo + 1;
        Target.Code := TargetCode;
        Target.Name := TargetName;
        Target.Amount := TargetAmount;
        Target.Insert();
    end;

    local procedure NewRequest(var Request: JsonObject; DefCode: Code[20]; TableId: Integer; TableView: Text)
    begin
        Clear(Request);
        Request.Add(DefinitionParameterTok, DefCode);
        Request.Add('lineDef', LinesCode);
        Request.Add('tableId', TableId);
        Request.Add('tableView', TableView);
        Request.Add('inline', true);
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

    // The root and the lines are on Document Attachment, the header on Company Information; the key is its name.
    local procedure PreparePermission(var Request: JsonObject)
    var
        DocumentAttachment: Record "Document Attachment";
        CompanyInformation: Record "Company Information";
        Mapping: Record "Data Exch. Mapping";
        FieldMapping: Record "Data Exch. Field Mapping";
        DefCode: Code[20];
    begin
        // The restrictive test starts without rights to the test target.
        SetLineCodes();
        CompanyInformation.Get();
        CompanyInformation.Name := 'Test 305';
        CompanyInformation.Modify();
        DefCode := CreateDefinition();
        FieldMapping.SetRange("Data Exch. Def Code", DefCode);
        FieldMapping.DeleteAll();
        Mapping.SetRange("Data Exch. Def Code", DefCode);
        Mapping.DeleteAll();
        Mapping.Init();
        Mapping."Data Exch. Def Code" := DefCode;
        Mapping."Data Exch. Line Def Code" := RootCode;
        Mapping."Table ID" := Database::"Document Attachment";
        Mapping.Insert();
        AddColumn(DefCode, RootCode, 3, '/Invoices/No', DocumentAttachment.FieldNo("No."));
        AddLine(DefCode, HeaderCode, 1, Database::"Company Information", '', '/Invoices');
        AddColumn(DefCode, HeaderCode, 1, '/Invoice/Name', CompanyInformation.FieldNo(Name));
        AddLine(DefCode, LinesCode, 0, Database::"Document Attachment", HeaderCode, '/Invoices/Invoice');
        AddColumn(DefCode, LinesCode, 1, '/Line/File', DocumentAttachment.FieldNo("File Name"));
        SetLink(DefCode, LinesCode, 1, Database::"Company Information", CompanyInformation.FieldNo(Name));
        DocumentAttachment.SetRange("No.", 'ATT305');
        DocumentAttachment.DeleteAll();
        DocumentAttachment.Init();
        DocumentAttachment."Table ID" := Database::Customer;
        DocumentAttachment."No." := 'ATT305';
        DocumentAttachment."File Name" := 'Test 305';
        DocumentAttachment.Insert();
        NewRequest(Request, DefCode, Database::"Document Attachment", StrSubstNo(NoViewTok, 'ATT305'));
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
        Response := Export(Request);
        LibraryAssert.AreEqual('PermissionDenied', Fixture.ReadText(Response, 'code'), 'code. ' + Fixture.ReadText(Response, 'error'));
        LibraryAssert.AreEqual(Format(TableId, 0, 9), Fixture.ReadText(Response, 'received'), 'received.');
    end;

    local procedure AssertRoleExports(Request: JsonObject)
    var
        Response: JsonObject;
    begin
        Response := Export(Request);
        LowerPermissions.SetOutsideO365Scope();
        AssertSuccess(Response);
        LibraryAssert.AreEqual('<Invoices><Company></Company><No>ATT305</No><Invoice><Name>Test 305</Name><Line><File>Test 305</File></Line></Invoice></Invoices>', FileText(Response), 'The file.');
    end;

    local procedure Export(Request: JsonObject): JsonObject
    begin
        exit(Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request));
    end;

    local procedure ExportBase64(Request: JsonObject): Text
    var
        Response: JsonObject;
    begin
        Response := Export(Request);
        AssertSuccess(Response);
        exit(Fixture.ReadText(Fixture.Data(Response), 'contentBase64'));
    end;

    local procedure AssertSuccess(Response: JsonObject)
    begin
        LibraryAssert.AreEqual('Success', Fixture.ReadText(Response, 'status'), Fixture.ReadText(Response, 'error'));
    end;

    local procedure AssertFile(Request: JsonObject; Expected: Text)
    var
        Response: JsonObject;
    begin
        Response := Export(Request);
        AssertSuccess(Response);
        LibraryAssert.AreEqual(Expected, FileText(Response), 'The file.');
    end;

    local procedure TwoInvoicesText(): Text
    begin
        exit(TwoInvoicesTok);
    end;

    // The file without the declaration and without the line breaks and spaces between elements.
    local procedure FileText(Response: JsonObject) Content: Text
    var
        LineBreak: Text[2];
    begin
        LineBreak[1] := 13;
        LineBreak[2] := 10;
        Content := Fixture.Decode(Fixture.ReadText(Fixture.Data(Response), 'contentBase64'));
        LibraryAssert.IsTrue(Content.Contains('<?xml version="1.0" encoding="utf-8" standalone="yes"?>'), 'The declaration. ' + CopyStr(Content, 1, 80));
        Content := DelChr(CopyStr(Content, StrPos(Content, '<Invoices')), '=', LineBreak);
        while Content.Contains('> ') do
            Content := Content.Replace('> ', '>');
    end;

    local procedure ReadBlob(var TempBlob: Codeunit "Temp Blob") Content: Text
    var
        Base64: Text;
    begin
        Base64 := BlobBase64(TempBlob);
        Content := Fixture.Decode(Base64);
    end;

    local procedure BlobBase64(var TempBlob: Codeunit "Temp Blob"): Text
    var
        Base64Convert: Codeunit System.Text."Base64 Convert";
        BlobInStream: InStream;
    begin
        TempBlob.CreateInStream(BlobInStream);
        exit(Base64Convert.ToBase64(BlobInStream));
    end;

    // The refusal names the parameter, the received code and a part of its text, and writes nothing.
    local procedure AssertRefused(Request: JsonObject; ParameterName: Text; ErrorPart: Text; Received: Text)
    var
        DataExch: Record "Data Exch.";
        TableFilter: Record "Data Exch. Table Filter";
        Response: JsonObject;
        EntriesBefore: Integer;
        FiltersBefore: Integer;
    begin
        EntriesBefore := DataExch.Count();
        FiltersBefore := TableFilter.Count();
        Response := Export(Request);
        Fixture.AssertRefusal(Response, 'PreconditionFailed', ParameterName);
        LibraryAssert.IsTrue(Fixture.ReadText(Response, 'error').Contains(ErrorPart), Fixture.ReadText(Response, 'error'));
        LibraryAssert.AreEqual(Received, Fixture.ReadText(Response, 'received'), 'received.');
        LibraryAssert.AreEqual(EntriesBefore, DataExch.Count(), 'No new entry.');
        LibraryAssert.AreEqual(FiltersBefore, TableFilter.Count(), 'No table filter rows.');
    end;

    // 0 problems is a successful call.
    local procedure AssertRefusedParts(Response: JsonObject; ProblemCount: Integer)
    begin
        if ProblemCount = 0 then
            AssertSuccess(Response)
        else
            LibraryAssert.AreEqual(ProblemCount, Fixture.ReadArray(Response, 'errors').Count(), 'The number of problems.');
    end;

    local procedure AssertFails(Request: JsonObject; DefCode: Code[20]; ErrorPart: Text)
    begin
        // asserterror rolls back the open transaction; commit the fixture so only the export is undone.
        Commit();
        asserterror Export(Request);
        LibraryAssert.IsTrue(GetLastErrorText().Contains(ErrorPart), GetLastErrorText());
        LibraryAssert.AreEqual(0, EntryCount(DefCode), 'No entry.');
    end;

    local procedure AssertTexts(Request: JsonObject; EnglishError: Text; EnglishNextStep: Text; IcelandicError: Text; IcelandicNextStep: Text)
    begin
        AssertText(Request, 1033, EnglishError, EnglishNextStep);
        AssertText(Request, 1039, IcelandicError, IcelandicNextStep);
    end;

    local procedure AssertText(Request: JsonObject; LanguageId: Integer; ErrorPart: Text; NextStepPart: Text)
    var
        Dispatcher: Codeunit "Dispatcher ori";
        Confirmation: Codeunit "Storage Test Confirmation ori";
        Response: JsonObject;
    begin
        Response := Confirmation.Dispatch(Dispatcher, "Message Type ori"::"DataExchange.Export.Run", Request, LanguageId, false);
        LibraryAssert.IsTrue(Fixture.ReadText(Response, 'error').Contains(ErrorPart), Fixture.ReadText(Response, 'error'));
        LibraryAssert.IsTrue(Fixture.ReadText(Response, 'nextStep').Contains(NextStepPart), Fixture.ReadText(Response, 'nextStep'));
    end;

    local procedure EntryCount(DefCode: Code[20]): Integer
    var
        DataExch: Record "Data Exch.";
    begin
        DataExch.SetRange("Data Exch. Def Code", DefCode);
        exit(DataExch.Count());
    end;

    local procedure CompanyNameField(): Integer
    var
        CompanyInformation: Record "Company Information";
    begin
        exit(CompanyInformation.FieldNo(Name));
    end;

    local procedure CustomerNoField(): Integer
    var
        Customer: Record Customer;
    begin
        exit(Customer.FieldNo("No."));
    end;

    local procedure CustomerNameField(): Integer
    var
        Customer: Record Customer;
    begin
        exit(Customer.FieldNo(Name));
    end;

    local procedure TargetCodeField(): Integer
    var
        Target: Record "DataExch Test Target ori";
    begin
        exit(Target.FieldNo(Code));
    end;

    local procedure TargetNameField(): Integer
    var
        Target: Record "DataExch Test Target ori";
    begin
        exit(Target.FieldNo(Name));
    end;
}
