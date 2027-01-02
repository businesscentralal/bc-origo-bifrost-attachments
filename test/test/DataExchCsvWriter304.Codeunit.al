namespace Origo.Bifrost.Attachments.Test;

using Microsoft.Foundation.Attachment;
using Microsoft.Foundation.Company;
using Microsoft.Sales.Customer;
using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.IO;
using System.TestLibraries.Utilities;
using System.Text;
using System.Utilities;

/// <summary>
/// Story #304: writing codeunit 10035208 DataExch Csv Writer and its checks in DataExchange.Export.Run.
/// Every scenario builds its own CSV definition and records, goes through the public dispatcher and compares
/// the bytes of the whole file. The definitions are UTF-8 with comma and CRLF unless a scenario changes that.
/// </summary>
codeunit 96272 "DataExch Csv Writer 304 ori"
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
        MoreTok: Label 'YEXTRA', Locked = true;
        CodeViewTok: Label 'WHERE(Code=FILTER(%1))', Locked = true;
        NoViewTok: Label 'WHERE(No.=FILTER(%1))', Locked = true;
        DefinitionParameterTok: Label 'dataExchDefCode', Locked = true;
        LineFiltersTok: Label 'lineFilters', Locked = true;
        IcelandicTok: Label 'Þórður Æði', Locked = true;
        WriterTok: Label '10035208', Locked = true;

    /// <summary>AC01: one row per record.</summary>
    [Test]
    procedure Scenario_AC01_Rows()
    var
        Request: JsonObject;
    begin
        NewDefinition(Request);
        AddTargets('R1|R2|R3');

        AssertFile(Request, '"R1"' + CrLf() + '"R2"' + CrLf() + '"R3"' + CrLf());
    end;

    /// <summary>AC02: with File Encoding UTF-8, Icelandic text is stored as its UTF-8 bytes.</summary>
    [Test]
    procedure Scenario_AC02_Utf8()
    var
        Request: JsonObject;
    begin
        PrepareName(Request, IcelandicTok);
        LibraryAssert.AreEqual('22C39EC3B372C3B0757220C386C3B069220D0A', ExportHex(Request), 'The UTF-8 bytes.');
    end;

    /// <summary>AC03: with UTF-8 the first byte of the file is a double quote.</summary>
    [Test]
    procedure Scenario_AC03_NoBom()
    var
        Request: JsonObject;
    begin
        PrepareName(Request, IcelandicTok);
        LibraryAssert.AreEqual('22', CopyStr(ExportHex(Request), 1, 2), 'No byte order mark.');
    end;

    /// <summary>AC04: with UTF-16 the file is little-endian without a byte order mark and gives the same text.</summary>
    [Test]
    procedure Scenario_AC04_Utf16()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := PrepareName(Request, IcelandicTok);
        SetEncoding(DefCode, 2);

        LibraryAssert.AreEqual('"' + IcelandicTok + '"', ReadFirstLine(Request, TextEncoding::UTF16), 'The text read as UTF-16.');
        LibraryAssert.AreEqual('2200DE00F3007200F000750072002000C600F000690022000D000A00', ExportHex(Request), 'The UTF-16 bytes.');
    end;

    /// <summary>AC05: with WINDOWS the text is one byte per letter.</summary>
    [Test]
    procedure Scenario_AC05_Windows()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := PrepareName(Request, IcelandicTok);
        SetEncoding(DefCode, 3);
        LibraryAssert.AreEqual('22DEF372F0757220C6F069220D0A', ExportHex(Request), 'The Windows bytes.');
    end;

    /// <summary>#373 AC1/AC3: all twenty Icelandic letters use the fixed code page 850 bytes, without a BOM.</summary>
    [Test]
    procedure Scenario_AC06_MsDos()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := PrepareName(Request, 'ÁÐÉÍÓÚÝÞÆÖáðéíóúýþæö');
        SetEncoding(DefCode, 0);

        LibraryAssert.AreEqual('22B5D190D6E0E9EDE89299A0D082A1A2A3ECE79194220D0A', ExportHex(Request), 'The published code page 850 bytes, quotes and CRLF.');
    end;

    /// <summary>#373: every Icelandic letter is also supported as a custom separator, with its code page 850 byte.</summary>
    [Test]
    procedure Issue373_MsDosSeparators()
    var
        Request: JsonObject;
        DefCode: Code[20];
        Index: Integer;
        LettersTok: Label 'ÁÐÉÍÓÚÝÞÆÖáðéíóúýþæö', Locked = true;
        BytesTok: Label 'B5D190D6E0E9EDE89299A0D082A1A2A3ECE79194', Locked = true;
        SeparatorHex: Text;
    begin
        DefCode := PrepareThreeColumns(Request, 'X');
        SetEncoding(DefCode, 0);
        for Index := 1 to StrLen(LettersTok) do begin
            SetCustomSeparator(DefCode, CopyStr(LettersTok, Index, 1));
            SeparatorHex := CopyStr(BytesTok, Index * 2 - 1, 2);
            LibraryAssert.AreEqual('22523122' + SeparatorHex + '225822' + SeparatorHex + '225231220D0A', ExportHex(Request), 'The separator is encoded with code page 850.');
        end;
    end;

    /// <summary>#373: a euro sign, absent from code page 850, is refused as both a value and a custom separator.</summary>
    [Test]
    procedure Issue373_MsDosEuroRefused()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := PrepareName(Request, 'Secret €');
        SetEncoding(DefCode, 0);
        Commit();
        AssertFails(Request, DefCode, LineTok);
        LibraryAssert.IsFalse(GetLastErrorText().Contains('Secret'), 'The value is private.');

        DefCode := PrepareThreeColumns(Request, 'X');
        SetCustomSeparator(DefCode, '€');
        SetEncoding(DefCode, 0);
        AssertFails(Request, DefCode, 'Custom Column Separator');
    end;

    /// <summary>#373 clarification 4: a bad later row rolls back every entry before inline, staging or storage delivery.</summary>
    [Test]
    procedure Issue373_MsDosLaterRowRollback()
    var
        MockState: Codeunit "Storage Mock State";
        BlobStaging: RecordRef;
        Request: JsonObject;
        DefCode: Code[20];
        StagedRows: Integer;
    begin
        Fixture.InitializeStorage();
        DefCode := PrepareLostLetter(Request);
        AddTarget('R0', 'Valid Þ', 0);
        SetEncoding(DefCode, 0);
        // Foundation's Blob Staging table is internal; count it by number, as the export staging tests do.
        BlobStaging.Open(10078382);
        StagedRows := BlobStaging.Count();
        CheckLostLetter(Request, DefCode, 'MS-DOS');

        Request.Add('output', 'staged');
        Request.Remove('inline');
        CheckLostLetter(Request, DefCode, 'MS-DOS');
        LibraryAssert.AreEqual(StagedRows, BlobStaging.Count(), 'No staged file.');

        Request.Remove('output');
        Request.Add('storageCode', 'MOCK');
        Request.Add('path', 'X373-refused.csv');
        CheckLostLetter(Request, DefCode, 'MS-DOS');
        LibraryAssert.IsFalse(MockState.HasFile('X373-refused.csv'), 'No stored file.');
        LibraryAssert.AreEqual(0, MockState.GetWriteCalls(), 'The connector was never called.');
    end;

    /// <summary>#373 AC2: public help names code page 850 and explains the Business Central import difference.</summary>
    [Test]
    procedure Issue373_MsDosHelp()
    var
        Request: JsonObject;
        Response: JsonObject;
        ResponseText: Text;
    begin
        Request.ReadFrom('{"messageTypes":["DataExchange.Export.Run"],"chapters":["notes","errors"]}');
        Response := Fixture.Dispatch("Message Type ori"::"Help.Implementation.Get", Request);
        Response.WriteTo(ResponseText);
        LibraryAssert.IsTrue(ResponseText.Contains('MS-DOS (code page 850)'), 'The help names the code page.');
        LibraryAssert.IsTrue(ResponseText.Contains('Business Central imports MS-DOS with a different character table; use UTF-8'), 'The import advice is explicit.');
    end;

    /// <summary>AC07: with WINDOWS a Cyrillic letter fails and names the line definition, the column and the encoding, not the value.</summary>
    [Test]
    procedure Scenario_AC07_LostLetter()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := PrepareLostLetter(Request);
        SetEncoding(DefCode, 3);
        CheckLostLetter(Request, DefCode, 'WINDOWS');
    end;

    /// <summary>Clarification 5: the same for MS-DOS.</summary>
    [Test]
    procedure Scenario_MsDosLostLetter()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := PrepareLostLetter(Request);
        SetEncoding(DefCode, 0);
        CheckLostLetter(Request, DefCode, 'MS-DOS');
    end;

    /// <summary>The letter of AC07 is written with UTF-8.</summary>
    [Test]
    procedure Scenario_UnicodeHoldsAll()
    var
        Request: JsonObject;
    begin
        PrepareLostLetter(Request);
        AssertFile(Request, '"R1","Secret Ж"' + CrLf());
    end;

    /// <summary>Clarification 1: a custom separator that WINDOWS cannot hold fails and names the separator.</summary>
    [Test]
    procedure Scenario_SeparatorLostLetter()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := PrepareThreeColumns(Request, 'N1');
        SetCustomSeparator(DefCode, 'Ж');
        SetEncoding(DefCode, 3);
        AssertFails(Request, DefCode, 'Custom Column Separator');

        SetEncoding(DefCode, 1);
        AssertFile(Request, '"R1"Ж"N1"Ж"R1"' + CrLf());
    end;

    /// <summary>AC08: the failed call of AC07 leaves no Data Exch. entry, also when a header line was written first.</summary>
    [Test]
    procedure Scenario_AC08_RolledBack()
    var
        DataExch: Record "Data Exch.";
        Request: JsonObject;
        DefCode: Code[20];
        Before: Integer;
    begin
        DefCode := PrepareLostLetter(Request);
        SetEncoding(DefCode, 3);
        AddLine(DefCode, HeaderTok, 1, Database::"DataExch Test Target ori");
        AddColumn(DefCode, HeaderTok, 1, TargetCodeField());
        Before := DataExch.Count();

        AssertFails(Request, DefCode, LineTok);

        LibraryAssert.AreEqual(Before, DataExch.Count(), 'No entry is left, also not of the header line.');
    end;

    /// <summary>AC10: a Header line on Company Information is the first row.</summary>
    [Test]
    procedure Scenario_AC10_Header()
    var
        Request: JsonObject;
    begin
        SetCompanyName();
        AddCompanyLine(NewDefinition(Request), HeaderTok, 1);
        AssertFile(Request, '"Test 304"' + CrLf() + '"R1"' + CrLf() + '"R2"' + CrLf());
    end;

    /// <summary>AC11: with lineFilters the header row is the selected record.</summary>
    [Test]
    procedure Scenario_AC11_HeaderFilter()
    var
        Request: JsonObject;
        CustomerNos: List of [Code[20]];
        DefCode: Code[20];
    begin
        DefCode := NewDefinition(Request);
        CustomerNos := Fixture.CreateCustomers(2, 'ATT 304');
        AddLine(DefCode, HeaderTok, 1, Database::Customer);
        AddColumn(DefCode, HeaderTok, 1, CustomerNoField());
        AddItem(Request, HeaderTok, StrSubstNo(NoViewTok, CustomerNos.Get(2)));

        AssertFile(Request, '"' + CustomerNos.Get(2) + '"' + CrLf() + '"R1"' + CrLf() + '"R2"' + CrLf());
    end;

    /// <summary>A Header line on the exported table writes line 1 of the selection only.</summary>
    [Test]
    procedure Scenario_SameTableHeader()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := NewDefinition(Request);
        AddLine(DefCode, HeaderTok, 1, Database::"DataExch Test Target ori");
        AddColumn(DefCode, HeaderTok, 1, TargetCodeField());
        AssertFile(Request, '"R1"' + CrLf() + '"R1"' + CrLf() + '"R2"' + CrLf());
    end;

    /// <summary>AC12: a Footer line is the last row, also when its code sorts first and a further Detail line follows.</summary>
    [Test]
    procedure Scenario_AC12_Footer()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        SetCompanyName();
        DefCode := NewDefinition(Request);
        AddCompanyLine(DefCode, HeaderTok, 2);
        AddConstantLine(DefCode, ExtraTok);
        AssertFile(Request, '"R1"' + CrLf() + '"R2"' + CrLf() + '"XEXTRA"' + CrLf() + '"Test 304"' + CrLf());
    end;

    /// <summary>AC13: a further Detail line follows the rows of the exported line and writes every row.</summary>
    [Test]
    procedure Scenario_AC13_SecondDetail()
    var
        Request: JsonObject;
        CustomerNos: List of [Code[20]];
        DefCode: Code[20];
    begin
        DefCode := NewDefinition(Request);
        CustomerNos := Fixture.CreateCustomers(2, 'ATT 304');
        AddLine(DefCode, 'ADETAIL', 0, Database::Customer);
        AddColumn(DefCode, 'ADETAIL', 1, CustomerNameField());
        AddItem(Request, 'ADETAIL', StrSubstNo(NoViewTok, CustomerNos.Get(1) + '|' + CustomerNos.Get(2)));

        AssertFile(Request, '"R1"' + CrLf() + '"R2"' + CrLf() + CustomerRows(CustomerNos));
    end;

    /// <summary>Clarification 5: two further Detail lines come in line definition code order.</summary>
    [Test]
    procedure Scenario_DetailOrder()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := NewDefinition(Request);
        AddConstantLine(DefCode, MoreTok);
        AddConstantLine(DefCode, ExtraTok);
        AssertFile(Request, '"R1"' + CrLf() + '"R2"' + CrLf() + '"XEXTRA"' + CrLf() + '"YEXTRA"' + CrLf());
    end;

    /// <summary>AC14: a quote inside a value is doubled.</summary>
    [Test]
    procedure Scenario_AC14_Quote()
    var
        Request: JsonObject;
    begin
        PrepareName(Request, 'BIFT "Öðlingar" ehf.');
        AssertFile(Request, '"BIFT ""Öðlingar"" ehf."' + CrLf());
    end;

    /// <summary>AC15: a value with a line break stays in one quoted field.</summary>
    [Test]
    procedure Scenario_AC15_LineBreak()
    var
        Request: JsonObject;
    begin
        PrepareName(Request, 'A' + CrLf() + 'B');
        AssertFile(Request, '"A' + CrLf() + 'B"' + CrLf());
    end;

    /// <summary>AC16: an empty value is an empty field in its own position.</summary>
    [Test]
    procedure Scenario_AC16_Empty()
    var
        Request: JsonObject;
    begin
        PrepareThreeColumns(Request, '');
        AssertFile(Request, '"R1","","R1"' + CrLf());
    end;

    /// <summary>Clarification 5: an empty value with Export If Not Blank keeps its place.</summary>
    [Test]
    procedure Scenario_EmptyIfNotBlank()
    var
        ColumnDef: Record "Data Exch. Column Def";
        Request: JsonObject;
    begin
        ColumnDef.Get(PrepareThreeColumns(Request, ''), LineTok, 2);
        ColumnDef."Export If Not Blank" := true;
        ColumnDef.Modify();
        AssertFile(Request, '"R1","","R1"' + CrLf());
    end;

    /// <summary>Clarification 5: a missing middle column gives an empty field in its place.</summary>
    [Test]
    procedure Scenario_MissingColumn()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := NewDefinition(Request);
        AddColumn(DefCode, LineTok, 3, TargetCodeField());
        AssertFile(Request, '"R1","","R1"' + CrLf() + '"R2","","R2"' + CrLf());
    end;

    /// <summary>AC17: Column Separator Semicolon separates the fields with a semicolon.</summary>
    [Test]
    procedure Scenario_AC17_Semicolon()
    var
        DataExchDef: Record "Data Exch. Def";
        Request: JsonObject;
    begin
        DataExchDef.Get(PrepareThreeColumns(Request, 'N;1'));
        DataExchDef."Column Separator" := DataExchDef."Column Separator"::Semicolon;
        DataExchDef.Modify();
        AssertFile(Request, '"R1";"N;1";"R1"' + CrLf());
    end;

    /// <summary>AC18: a Custom Column Separator separates the fields.</summary>
    [Test]
    procedure Scenario_AC18_Custom()
    var
        Request: JsonObject;
    begin
        SetCustomSeparator(PrepareThreeColumns(Request, 'N1'), '::');
        AssertFile(Request, '"R1"::"N1"::"R1"' + CrLf());
    end;

    /// <summary>AC19: Line Separator LF ends every row, also the last, with LF only; CR likewise.</summary>
    [Test]
    procedure Scenario_AC19_LineFeed()
    var
        DataExchDef: Record "Data Exch. Def";
        Request: JsonObject;
    begin
        DataExchDef.Get(NewDefinition(Request));
        DataExchDef."Line Separator" := DataExchDef."Line Separator"::LF;
        DataExchDef.Modify();
        AssertFile(Request, '"R1"' + CopyStr(CrLf(), 2, 1) + '"R2"' + CopyStr(CrLf(), 2, 1));

        DataExchDef."Line Separator" := DataExchDef."Line Separator"::CR;
        DataExchDef.Modify();
        AssertFile(Request, '"R1"' + CopyStr(CrLf(), 1, 1) + '"R2"' + CopyStr(CrLf(), 1, 1));
    end;

    /// <summary>AC20: with Data Exch. Field Grouping there is one row per group with the summed amount.</summary>
    [Test]
    procedure Scenario_AC20_Grouped()
    var
        Target: Record "DataExch Test Target ori";
        ColumnDef: Record "Data Exch. Column Def";
        Request: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := CreateDefinition();
        AddLine(DefCode, LineTok, 0, Database::"DataExch Test Target ori");
        AddColumn(DefCode, LineTok, 1, Target.FieldNo(Name));
        AddColumn(DefCode, LineTok, 2, Target.FieldNo(Amount));
        ColumnDef.Get(DefCode, LineTok, 2);
        ColumnDef."Data Type" := ColumnDef."Data Type"::Decimal;
        ColumnDef."Data Format" := '<Precision,2:2><Standard Format,9>';
        ColumnDef.Modify();
        AddGrouping(DefCode, LineTok, Database::"DataExch Test Target ori", Target.FieldNo(Name));
        NewRequest(Request, DefCode);
        ClearTargets();
        AddTarget('R1', 'A', 10.25);
        AddTarget('R2', 'A', 5.5);
        AddTarget('R3', 'B', 7);

        AssertFile(Request, '"A","15.75"' + CrLf() + '"B","7.00"' + CrLf());
    end;

    /// <summary>AC21: another File Type is refused.</summary>
    [Test]
    procedure Scenario_AC21_FileType()
    var
        DataExchDef: Record "Data Exch. Def";
        Request: JsonObject;
    begin
        DataExchDef.Get(NewDefinition(Request));
        DataExchDef."File Type" := DataExchDef."File Type"::Xml;
        DataExchDef.Modify();
        AssertRefused(Request, DefinitionParameterTok, WriterTok);
    end;

    /// <summary>AC37: the refusal of AC21 is translated.</summary>
    [Test]
    procedure Scenario_AC37_Icelandic()
    var
        DataExchDef: Record "Data Exch. Def";
        Request: JsonObject;
        Response: JsonObject;
    begin
        DataExchDef.Get(NewDefinition(Request));
        DataExchDef."File Type" := DataExchDef."File Type"::Xml;
        DataExchDef.Modify();

        Response := DispatchIn(Request, 1033);
        LibraryAssert.IsTrue(Fixture.ReadText(Response, 'error').Contains('writes only File Type Variable Text'), Fixture.ReadText(Response, 'error'));
        Response := DispatchIn(Request, 1039);
        LibraryAssert.IsTrue(Fixture.ReadText(Response, 'error').Contains('skrifar aðeins skráargerðina Variable Text'), Fixture.ReadText(Response, 'error'));
        LibraryAssert.IsTrue(Fixture.ReadText(Response, 'nextStep').Contains('Leiðréttu'), Fixture.ReadText(Response, 'nextStep'));
    end;

    /// <summary>AC22: a blank Column Separator is refused.</summary>
    [Test]
    procedure Scenario_AC22_NoSeparator()
    var
        DataExchDef: Record "Data Exch. Def";
        Request: JsonObject;
    begin
        DataExchDef.Get(NewDefinition(Request));
        DataExchDef."Column Separator" := 0;
        DataExchDef.Modify();
        AssertRefused(Request, DefinitionParameterTok, DataExchDef.Code);
    end;

    /// <summary>AC23: Column Separator Custom without a custom separator is refused.</summary>
    [Test]
    procedure Scenario_AC23_NoCustom()
    var
        Request: JsonObject;
    begin
        SetCustomSeparator(NewDefinition(Request), '');
        AssertRefused(Request, DefinitionParameterTok, 'Custom');
    end;

    /// <summary>AC24: a custom separator containing a double quote is refused.</summary>
    [Test]
    procedure Scenario_AC24_QuoteSeparator()
    var
        Request: JsonObject;
    begin
        SetCustomSeparator(NewDefinition(Request), ';"');
        AssertRefused(Request, DefinitionParameterTok, 'Custom Column Separator');
    end;

    /// <summary>AC25: a custom separator containing a line break is refused, for CR and for LF.</summary>
    [Test]
    procedure Scenario_AC25_BreakSeparator()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := NewDefinition(Request);
        SetCustomSeparator(DefCode, CopyStr(';' + CopyStr(CrLf(), 1, 1), 1, 10));
        AssertRefused(Request, DefinitionParameterTok, 'Custom Column Separator');
        SetCustomSeparator(DefCode, CopyStr(';' + CopyStr(CrLf(), 2, 1), 1, 10));
        AssertRefused(Request, DefinitionParameterTok, 'Custom Column Separator');
    end;

    /// <summary>AC26: a further line without a mapping is refused; table 0 counts as none.</summary>
    [Test]
    procedure Scenario_AC26_NoMapping()
    var
        Mapping: Record "Data Exch. Mapping";
        Request: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := NewDefinition(Request);
        AddLine(DefCode, HeaderTok, 1, 0);
        AssertRefused(Request, DefinitionParameterTok, HeaderTok);

        Mapping.SetRange("Data Exch. Def Code", DefCode);
        Mapping.SetRange("Data Exch. Line Def Code", HeaderTok);
        Mapping.DeleteAll();
        AssertRefused(Request, DefinitionParameterTok, HeaderTok);
    end;

    /// <summary>Clarification 2: a column above the Column Count is refused, for the exported line and for a further line, also with Column Count 0.</summary>
    [Test]
    procedure Scenario_ColumnCount()
    var
        Request: JsonObject;
        DefCode: Code[20];
    begin
        DefCode := NewDefinition(Request);
        AddColumn(DefCode, LineTok, 7, TargetCodeField());
        SetColumnCount(DefCode, LineTok, 6);
        AssertRefused(Request, DefinitionParameterTok, LineTok);
        AssertRefused(Request, DefinitionParameterTok, '7');
        SetColumnCount(DefCode, LineTok, 7);

        AddConstantLine(DefCode, ExtraTok);
        SetColumnCount(DefCode, ExtraTok, 0);
        AssertRefused(Request, DefinitionParameterTok, ExtraTok);
    end;

    /// <summary>All problems of a definition are answered together.</summary>
    [Test]
    procedure Scenario_AllProblems()
    var
        DataExchDef: Record "Data Exch. Def";
        Request: JsonObject;
    begin
        DataExchDef.Get(NewDefinition(Request));
        DataExchDef."File Type" := DataExchDef."File Type"::"Fixed Text";
        DataExchDef."Column Separator" := 0;
        DataExchDef.Modify();
        SetColumnCount(DataExchDef.Code, LineTok, 0);
        LibraryAssert.AreEqual(3, Fixture.ReadArray(DispatchIn(Request, 0), 'errors').Count(), 'File type, separator and column count.');
    end;

    /// <summary>AC27: a Header line on another table with two records and no item is refused on lineFilters.</summary>
    [Test]
    procedure Scenario_AC27_TwoHeaders()
    var
        Request: JsonObject;
        CustomerNos: List of [Code[20]];
        DefCode: Code[20];
    begin
        CustomerNos := Fixture.CreateCustomers(1, 'ATT 304');
        DefCode := CreateDefinition();
        AddLine(DefCode, LineTok, 0, Database::Customer);
        AddColumn(DefCode, LineTok, 1, CustomerNoField());
        AddLine(DefCode, HeaderTok, 1, Database::"DataExch Test Target ori");
        AddColumn(DefCode, HeaderTok, 1, TargetCodeField());
        NewRequest(Request, DefCode);
        Request.Replace('tableId', Database::Customer);
        Request.Replace('tableView', StrSubstNo(NoViewTok, CustomerNos.Get(1)));
        AddTargets('H1|H2');
        AssertRefused(Request, LineFiltersTok, HeaderTok);
    end;

    /// <summary>AC28: read permission is needed on the header table.</summary>
    [Test]
    [TestPermissions(TestPermissions::Restrictive)]
    procedure Scenario_AC28_NoHeaderRead()
    var
        Request: JsonObject;
    begin
        PreparePermission(Request);
        LowerPermissions.AddPermissionSet('Att303 TblFilter ori');

        AssertDenied(Request, Database::"Company Information");

        LowerPermissions.AddPermissionSet('Att302 CompInfo ori');
        AssertRoleExports(Request);
    end;

    /// <summary>AC29: read permission is needed on table 1233 when a further line is written.</summary>
    [Test]
    [TestPermissions(TestPermissions::Restrictive)]
    procedure Scenario_AC29_NoFilterRead()
    var
        Request: JsonObject;
    begin
        PreparePermission(Request);
        LowerPermissions.AddPermissionSet('Att302 CompInfo ori');

        AssertDenied(Request, Database::"Data Exch. Table Filter");

        LowerPermissions.AddPermissionSet('Att303 TblFilter ori');
        AssertRoleExports(Request);
    end;

    /// <summary>AC30: a caller with BIFROST DataExch ori and standard table rights gets the file.</summary>
    [Test]
    [TestPermissions(TestPermissions::Restrictive)]
    procedure Scenario_AC30_Role()
    var
        Request: JsonObject;
    begin
        PreparePermission(Request);
        LowerPermissions.AddPermissionSet('Att302 CompInfo ori');
        LowerPermissions.AddPermissionSet('Att303 TblFilter ori');
        AssertRoleExports(Request);
    end;

    /// <summary>AC31: a successful call with a header line leaves exactly one new Data Exch. entry.</summary>
    [Test]
    procedure Scenario_AC31_OneEntry()
    var
        DataExch: Record "Data Exch.";
        Request: JsonObject;
        DefCode: Code[20];
        Before: Integer;
    begin
        SetCompanyName();
        DefCode := NewDefinition(Request);
        AddCompanyLine(DefCode, HeaderTok, 1);
        Before := DataExch.Count();

        DispatchIn(Request, 0);

        LibraryAssert.AreEqual(Before + 1, DataExch.Count(), 'One new entry.');
        LibraryAssert.AreEqual(1, EntryCount(DefCode), 'It belongs to the definition.');
    end;

    /// <summary>AC32: File Content of the entry equals the delivered file.</summary>
    [Test]
    procedure Scenario_AC32_EntryFile()
    var
        DataExch: Record "Data Exch.";
        Base64Convert: Codeunit "Base64 Convert";
        FileInStream: InStream;
        Request: JsonObject;
        Response: JsonObject;
    begin
        PrepareName(Request, IcelandicTok);

        Response := DispatchIn(Request, 0);

        DataExch.SetAutoCalcFields("File Content");
        DataExch.Get(Fixture.ReadInt(Fixture.Data(Response), 'entryNo'));
        DataExch."File Content".CreateInStream(FileInStream);
        LibraryAssert.AreEqual(Fixture.ReadText(Fixture.Data(Response), 'contentBase64'), Base64Convert.ToBase64(FileInStream), 'The same bytes.');
    end;

    /// <summary>AC33: no Data Exch. Field rows are left, for the entry or for a further line.</summary>
    [Test]
    procedure Scenario_AC33_NoFields()
    var
        DataExchField: Record "Data Exch. Field";
        Request: JsonObject;
        Before: Integer;
    begin
        SetCompanyName();
        AddCompanyLine(NewDefinition(Request), HeaderTok, 1);
        Before := DataExchField.Count();

        DataExchField.SetRange("Data Exch. No.", Fixture.ReadInt(Fixture.Data(DispatchIn(Request, 0)), 'entryNo'));

        LibraryAssert.IsTrue(DataExchField.IsEmpty(), 'No fields of the entry.');
        DataExchField.Reset();
        LibraryAssert.AreEqual(Before, DataExchField.Count(), 'No fields of the header line.');
    end;

    /// <summary>AC34: the refusal of a Variable Text definition without a writer names codeunit 10035208 in nextStep; Fixed Text keeps its text.</summary>
    [Test]
    procedure Scenario_AC34_NextStep()
    var
        DataExchDef: Record "Data Exch. Def";
        Request: JsonObject;
        Response: JsonObject;
        LanguageId: Integer;
    begin
        DataExchDef.Get(NewDefinition(Request));
        DataExchDef."Reading/Writing Codeunit" := 0;
        DataExchDef.Modify();
        foreach LanguageId in Languages() do begin
            Response := DispatchIn(Request, LanguageId);
            LibraryAssert.AreEqual('PreconditionFailed', Fixture.ReadText(Response, 'code'), 'code.');
            LibraryAssert.AreEqual(DefinitionParameterTok, Fixture.ReadText(Response, 'parameter'), 'parameter.');
            LibraryAssert.IsTrue(Fixture.ReadText(Response, 'nextStep').Contains(WriterTok), Fixture.ReadText(Response, 'nextStep'));
        end;
        DataExchDef."File Type" := DataExchDef."File Type"::"Fixed Text";
        DataExchDef.Modify();
        Response := DispatchIn(Request, 1033);
        LibraryAssert.IsFalse(Fixture.ReadText(Response, 'nextStep').Contains(WriterTok), Fixture.ReadText(Response, 'nextStep'));
    end;

    /// <summary>Clarification 4: the refusal of lineFilters for another writer names codeunit 10035208.</summary>
    [Test]
    procedure Scenario_WriterText()
    var
        DataExchDef: Record "Data Exch. Def";
        Request: JsonObject;
        Response: JsonObject;
        LanguageId: Integer;
    begin
        DataExchDef.Get(NewDefinition(Request));
        DataExchDef."Reading/Writing Codeunit" := Codeunit::"Exp. Writing Gen. Jnl.";
        DataExchDef.Modify();
        AddItem(Request, HeaderTok, StrSubstNo(CodeViewTok, 'H1'));
        foreach LanguageId in Languages() do begin
            Response := DispatchIn(Request, LanguageId);
            LibraryAssert.AreEqual('PreconditionFailed', Fixture.ReadText(Response, 'code'), 'code.');
            LibraryAssert.AreEqual(LineFiltersTok, Fixture.ReadText(Response, 'parameter'), 'parameter.');
            LibraryAssert.IsTrue(Fixture.ReadText(Response, 'error').Contains(WriterTok), Fixture.ReadText(Response, 'error'));
            LibraryAssert.IsTrue(Fixture.ReadText(Response, 'nextStep').Contains(WriterTok), Fixture.ReadText(Response, 'nextStep'));
        end;
    end;

    /// <summary>AC36: codeunit 1276 with XMLport 1230 keeps its bytes: Windows-1252, the exported line only, quotes not doubled, no line break at the end.</summary>
    [Test]
    procedure Scenario_AC36_Old1276()
    var
        DataExchDef: Record "Data Exch. Def";
        Request: JsonObject;
    begin
        SetCompanyName();
        DataExchDef.Get(PrepareThreeColumns(Request, 'Þ "Æ"'));
        AddCompanyLine(DataExchDef.Code, HeaderTok, 1);
        DataExchDef."Reading/Writing Codeunit" := Codeunit::"Exp. Writing Gen. Jnl.";
        DataExchDef."Reading/Writing XMLport" := Xmlport::"Export Generic CSV";
        DataExchDef.Modify();
        LibraryAssert.AreEqual('225231222C22DE2022C622222C22523122', ExportHex(Request), 'The file of codeunit 1276.');
    end;

    // The run line LINE writes column 1, the code of the test target.
    local procedure NewDefinition(var Request: JsonObject) DefCode: Code[20]
    begin
        DefCode := CreateDefinition();
        AddLine(DefCode, LineTok, 0, Database::"DataExch Test Target ori");
        AddColumn(DefCode, LineTok, 1, TargetCodeField());
        NewRequest(Request, DefCode);
        AddTargets('R1|R2');
    end;

    local procedure CreateDefinition() DefCode: Code[20]
    var
        DataExchDef: Record "Data Exch. Def";
    begin
        DefCode := Fixture.NewCode('DXC');
        DataExchDef.Init();
        DataExchDef.Code := DefCode;
        DataExchDef.Name := 'Test CSV export';
        DataExchDef.Type := DataExchDef.Type::"Generic Export";
        DataExchDef."File Type" := DataExchDef."File Type"::"Variable Text";
        DataExchDef."File Encoding" := DataExchDef."File Encoding"::"UTF-8";
        DataExchDef."Column Separator" := DataExchDef."Column Separator"::Comma;
        DataExchDef."Reading/Writing Codeunit" := Codeunit::"DataExch Csv Writer ori";
        DataExchDef.Insert();
    end;

    // One row with one column: the name.
    local procedure PrepareName(var Request: JsonObject; Content: Text) DefCode: Code[20]
    var
        Target: Record "DataExch Test Target ori";
    begin
        DefCode := CreateDefinition();
        AddLine(DefCode, LineTok, 0, Database::"DataExch Test Target ori");
        AddColumn(DefCode, LineTok, 1, Target.FieldNo(Name));
        NewRequest(Request, DefCode);
        ClearTargets();
        AddTarget('R1', Content, 0);
    end;

    // One row with the columns code, name, code.
    local procedure PrepareThreeColumns(var Request: JsonObject; Content: Text) DefCode: Code[20]
    var
        Target: Record "DataExch Test Target ori";
    begin
        DefCode := NewDefinition(Request);
        AddColumn(DefCode, LineTok, 2, Target.FieldNo(Name));
        AddColumn(DefCode, LineTok, 3, TargetCodeField());
        ClearTargets();
        AddTarget('R1', Content, 0);
    end;

    // One row with the columns code and Quantity, which holds a Cyrillic letter.
    local procedure PrepareLostLetter(var Request: JsonObject) DefCode: Code[20]
    var
        ColumnDef: Record "Data Exch. Column Def";
        Target: Record "DataExch Test Target ori";
    begin
        DefCode := NewDefinition(Request);
        AddColumn(DefCode, LineTok, 2, Target.FieldNo(Name));
        ColumnDef.Get(DefCode, LineTok, 2);
        ColumnDef.Name := 'Quantity';
        ColumnDef.Modify();
        ClearTargets();
        AddTarget('R1', 'Secret Ж', 0);
    end;

    // The AL boundary raises the error; the external API answers it as BusinessCentralError on dataExchDefCode.
    local procedure CheckLostLetter(Request: JsonObject; DefCode: Code[20]; Encoding: Text)
    var
        LanguageId: Integer;
    begin
        Commit();
        foreach LanguageId in Languages() do begin
            asserterror DispatchIn(Request, LanguageId);
            LibraryAssert.IsTrue(GetLastErrorText().Contains(LineTok), GetLastErrorText());
            LibraryAssert.IsTrue(GetLastErrorText().Contains('2 (Quantity)'), GetLastErrorText());
            LibraryAssert.IsTrue(GetLastErrorText().Contains(Encoding), GetLastErrorText());
            LibraryAssert.IsFalse(GetLastErrorText().Contains('Secret'), 'The value is not shown.');
            LibraryAssert.AreEqual(0, EntryCount(DefCode), 'No entry.');
        end;
        LibraryAssert.IsTrue(GetLastErrorText().Contains('inniheldur staf'), 'Translated: ' + GetLastErrorText());
    end;

    local procedure AddLine(DefCode: Code[20]; LineCode: Code[20]; LineType: Integer; TableId: Integer)
    var
        LineDef: Record "Data Exch. Line Def";
        Mapping: Record "Data Exch. Mapping";
    begin
        LineDef.Init();
        LineDef."Data Exch. Def Code" := DefCode;
        LineDef.Code := LineCode;
        LineDef.Name := LineCode;
        LineDef."Line Type" := LineType;
        LineDef.Insert();
        Mapping.Init();
        Mapping."Data Exch. Def Code" := DefCode;
        Mapping."Data Exch. Line Def Code" := LineCode;
        Mapping."Table ID" := TableId;
        Mapping.Name := LineCode;
        Mapping.Insert();
    end;

    // Adds a mapped Text column and raises the Column Count of the line definition to it.
    local procedure AddColumn(DefCode: Code[20]; LineCode: Code[20]; ColumnNo: Integer; FieldId: Integer)
    var
        ColumnDef: Record "Data Exch. Column Def";
        Mapping: Record "Data Exch. Mapping";
        FieldMapping: Record "Data Exch. Field Mapping";
    begin
        ColumnDef.Init();
        ColumnDef."Data Exch. Def Code" := DefCode;
        ColumnDef."Data Exch. Line Def Code" := LineCode;
        ColumnDef."Column No." := ColumnNo;
        ColumnDef.Insert();
        SetColumnCount(DefCode, LineCode, ColumnNo);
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

    // A further Detail line with one row: its own code, as the default value of a field of Company Information.
    local procedure AddConstantLine(DefCode: Code[20]; LineCode: Code[20])
    var
        FieldMapping: Record "Data Exch. Field Mapping";
    begin
        AddCompanyLine(DefCode, LineCode, 0);
        FieldMapping.SetRange("Data Exch. Def Code", DefCode);
        FieldMapping.SetRange("Data Exch. Line Def Code", LineCode);
        FieldMapping.FindFirst();
        FieldMapping."Use Default Value" := true;
        FieldMapping."Default Value" := LineCode;
        FieldMapping.Modify();
    end;

    local procedure SetColumnCount(DefCode: Code[20]; LineCode: Code[20]; ColumnCount: Integer)
    var
        LineDef: Record "Data Exch. Line Def";
    begin
        LineDef.Get(DefCode, LineCode);
        LineDef."Column Count" := ColumnCount;
        LineDef.Modify();
    end;

    // Encoding is the option of the definition: 0 MS-DOS, 1 UTF-8, 2 UTF-16, 3 WINDOWS.
    local procedure SetEncoding(DefCode: Code[20]; Encoding: Integer)
    var
        DataExchDef: Record "Data Exch. Def";
    begin
        DataExchDef.Get(DefCode);
        DataExchDef."File Encoding" := Encoding;
        DataExchDef.Modify();
    end;

    local procedure SetCustomSeparator(DefCode: Code[20]; Separator: Text[10])
    var
        DataExchDef: Record "Data Exch. Def";
    begin
        DataExchDef.Get(DefCode);
        DataExchDef."Column Separator" := DataExchDef."Column Separator"::Custom;
        DataExchDef."Custom Column Separator" := Separator;
        DataExchDef.Modify();
    end;

    local procedure SetCompanyName()
    var
        CompanyInformation: Record "Company Information";
    begin
        CompanyInformation.Get();
        CompanyInformation.Name := 'Test 304';
        CompanyInformation.Modify();
    end;

    local procedure AddCompanyLine(DefCode: Code[20]; LineCode: Code[20]; LineType: Integer)
    var
        CompanyInformation: Record "Company Information";
    begin
        AddLine(DefCode, LineCode, LineType, Database::"Company Information");
        AddColumn(DefCode, LineCode, 1, CompanyInformation.FieldNo(Name));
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

    local procedure NewRequest(var Request: JsonObject; DefCode: Code[20])
    begin
        Clear(Request);
        Request.Add(DefinitionParameterTok, DefCode);
        Request.Add('lineDef', LineTok);
        Request.Add('tableId', Database::"DataExch Test Target ori");
        Request.Add('tableView', StrSubstNo(CodeViewTok, 'R*'));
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
        Target."Data Exch. No." := 304;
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
        AddCompanyLine(DefCode, HeaderTok, 1);
        AddLine(DefCode, LineTok, 0, Database::"Document Attachment");
        AddColumn(DefCode, LineTok, 1, DocumentAttachment.FieldNo("No."));
        DocumentAttachment.SetRange("No.", 'ATT304');
        DocumentAttachment.DeleteAll();
        DocumentAttachment.Init();
        DocumentAttachment."Table ID" := Database::Customer;
        DocumentAttachment."No." := 'ATT304';
        DocumentAttachment."File Name" := 'att304';
        DocumentAttachment.Insert();
        NewRequest(Request, DefCode);
        Request.Replace('tableId', Database::"Document Attachment");
        Request.Replace('tableView', StrSubstNo(NoViewTok, 'ATT304'));
        SetEncoding(DefCode, 0);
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
    begin
        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Export.Run", Request);
        LowerPermissions.SetOutsideO365Scope();
        LibraryAssert.AreEqual('"Test 304"' + CrLf() + '"ATT304"' + CrLf(), Fixture.Decode(Fixture.ReadText(Fixture.Data(Response), 'contentBase64')), 'The file.');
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

    local procedure Languages() Result: List of [Integer]
    begin
        Result.Add(1033);
        Result.Add(1039);
    end;

    // Compares every byte of the file with the UTF-8 bytes of the expected text.
    local procedure AssertFile(Request: JsonObject; Expected: Text)
    var
        ContentBase64: Text;
    begin
        ContentBase64 := ExportBase64(Request);
        LibraryAssert.AreEqual(Expected, Fixture.Decode(ContentBase64), 'The file.');
        LibraryAssert.AreEqual(Fixture.Encode(Expected), ContentBase64, 'The bytes of the file.');
    end;

    local procedure ExportBase64(Request: JsonObject): Text
    begin
        exit(Fixture.ReadText(Fixture.Data(DispatchIn(Request, 0)), 'contentBase64'));
    end;

    local procedure ExportHex(Request: JsonObject) Hex: Text
    var
        TempBlob: Codeunit "Temp Blob";
        FileInStream: InStream;
        Letter: Byte;
        DigitsTok: Label '0123456789ABCDEF', Locked = true;
    begin
        ReadFile(Request, TempBlob);
        TempBlob.CreateInStream(FileInStream);
        while FileInStream.Read(Letter) > 0 do
            Hex += CopyStr(DigitsTok, Letter div 16 + 1, 1) + CopyStr(DigitsTok, Letter mod 16 + 1, 1);
    end;

    local procedure ReadFirstLine(Request: JsonObject; Encoding: TextEncoding) Line: Text
    var
        TempBlob: Codeunit "Temp Blob";
        FileInStream: InStream;
    begin
        ReadFile(Request, TempBlob);
        TempBlob.CreateInStream(FileInStream, Encoding);
        FileInStream.ReadText(Line);
    end;

    local procedure ReadFile(Request: JsonObject; var TempBlob: Codeunit "Temp Blob")
    var
        Base64Convert: Codeunit "Base64 Convert";
        FileOutStream: OutStream;
    begin
        TempBlob.CreateOutStream(FileOutStream);
        Base64Convert.FromBase64(ExportBase64(Request), FileOutStream);
    end;

    // The customers come in the order of their number.
    local procedure CustomerRows(CustomerNos: List of [Code[20]]) Rows: Text
    var
        Customer: Record Customer;
    begin
        Customer.SetFilter("No.", '%1|%2', CustomerNos.Get(1), CustomerNos.Get(2));
        if Customer.FindSet() then
            repeat
                Rows += '"' + Customer.Name + '"' + CrLf();
            until Customer.Next() = 0;
    end;

    local procedure CrLf() Result: Text[2]
    begin
        Result[1] := 13;
        Result[2] := 10;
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
}
