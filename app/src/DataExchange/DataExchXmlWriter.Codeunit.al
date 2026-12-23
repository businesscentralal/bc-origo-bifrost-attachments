namespace Origo.Bifrost.Attachments;

using System.IO;

/// <summary>
/// Writing codeunit for Generic Export definitions with File Type Xml: writes several headers in one file, each
/// with only its own lines. Select it in "Reading/Writing Codeunit" of the definition.
/// </summary>
/// <remarks>
/// A line definition is linked to its header with "Parent Code", and its key columns with "Target Table ID" and
/// "Target Field ID" of the field mapping. Columns, namespace and declaration are written as codeunit 1283
/// Export Generic XML writes them. Two things differ: a line that has no place in the file fails the export
/// instead of being left out, and a layout that cannot be written unambiguously is refused before the export.
/// </remarks>
codeunit 10035209 "DataExch Xml Writer ori"
{
    Access = Internal;
    TableNo = "Data Exch.";

    trigger OnRun()
    begin
        WriteFile(Rec);
    end;

    var
        TempColumnDef: Record "Data Exch. Column Def" temporary;
        TempLineDef: Record "Data Exch. Line Def" temporary;
        NamespaceManager: XmlNamespaceManager;
        DefaultNamespace: Text;
        EntryNos: Dictionary of [Code[20], Integer];
        HeaderKeyColumns: Dictionary of [Code[20], List of [Integer]];
        LineKeyColumns: Dictionary of [Code[20], List of [Integer]];
        LinesByKey: Dictionary of [Text, List of [Integer]];
        DefaultPrefixTok: Label 'def', Locked = true;
        RootNameTok: Label 'root', Locked = true;

    /// <summary>Finds everything in a definition that this writer cannot write. Reads only the definition.</summary>
    /// <param name="DataExchDef">The export definition.</param>
    /// <param name="RunLineCode">The line definition that is run; the others are written beside it.</param>
    /// <returns>One translated text per problem; empty when the definition can be written.</returns>
    procedure FindProblems(DataExchDef: Record "Data Exch. Def"; RunLineCode: Code[20]) Problems: List of [Text]
    var
        DataExchLineDef: Record "Data Exch. Line Def";
        FileTypeErr: Label 'Data Exchange definition %1 has File Type %2, but writing codeunit 10035209 DataExch Xml Writer writes only File Type Xml.', Comment = '%1 = definition code, %2 = file type||is-IS=Skilgreining gagnaskipta %1 er með skráargerð (File Type) %2 en skriftarkóðaeining 10035209, DataExch Xml Writer, skrifar aðeins skráargerðina Xml.';
        NoLineMappingErr: Label 'Line definition %1 has no mapping to a table, so the XML file cannot be written.', Comment = '%1 = line definition code||is-IS=Línuskilgreining %1 hefur enga vörpun á töflu og því er ekki hægt að skrifa XML-skrána.';
    begin
        if DataExchDef."File Type" <> DataExchDef."File Type"::Xml then
            Problems.Add(StrSubstNo(FileTypeErr, DataExchDef.Code, DataExchDef."File Type"));
        CheckRoot(DataExchDef.Code, RunLineCode, Problems);
        FilterLines(DataExchDef.Code, DataExchLineDef);
        if DataExchLineDef.FindSet() then
            repeat
                if (DataExchLineDef.Code <> RunLineCode) and (MappedTable(DataExchLineDef) = 0) then
                    Problems.Add(StrSubstNo(NoLineMappingErr, DataExchLineDef.Code));
                if not IsRoot(DataExchLineDef) then begin
                    CheckPaths(DataExchLineDef, Problems);
                    if DataExchLineDef."Parent Code" = '' then
                        CheckUnlinkedTag(DataExchLineDef, Problems)
                    else
                        CheckLink(DataExchLineDef, Problems);
                end;
            until DataExchLineDef.Next() = 0;
    end;

    /// <summary>Tells whether a line definition is the header of linked lines.</summary>
    /// <param name="DefCode">The definition.</param>
    /// <param name="LineCode">The line definition.</param>
    /// <returns>True when another line definition names it in Parent Code.</returns>
    procedure HasLinkedLines(DefCode: Code[20]; LineCode: Code[20]): Boolean
    var
        DataExchLineDef: Record "Data Exch. Line Def";
    begin
        DataExchLineDef.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchLineDef.SetRange("Data Exch. Def Code", DefCode);
        DataExchLineDef.SetRange("Parent Code", LineCode);
        exit(not DataExchLineDef.IsEmpty());
    end;

    /// <summary>
    /// Compares the key fields of the selected headers and lines before anything is written. The definition has
    /// passed <c>FindProblems</c>, and the caller may read the tables of all line definitions.
    /// </summary>
    /// <param name="MainMapping">The mapping that is run.</param>
    /// <param name="MainView">The validated view of the main selection.</param>
    /// <param name="TableFilters">The validated view per filtered table.</param>
    /// <param name="ProblemLines">Returns the line definition of each problem.</param>
    /// <returns>One translated text per problem; empty when every selected line has exactly one selected header.</returns>
    procedure FindSelectionProblems(MainMapping: Record "Data Exch. Mapping"; MainView: Text; TableFilters: Dictionary of [Integer, Text]; var ProblemLines: List of [Code[20]]) Problems: List of [Text]
    var
        HeaderLineDef: Record "Data Exch. Line Def";
        DataExchLineDef: Record "Data Exch. Line Def";
        HeaderKeys: Dictionary of [Text, Integer];
        RepeatedCount: Integer;
        LostCount: Integer;
        MixedCount: Integer;
        RepeatedHeaderErr: Label '%2 selected records of header line definition %1 share their key with another selected header, so their lines cannot be told apart.', Comment = '%1 = line definition code, %2 = number of records||is-IS=%2 valdar færslur hauslínuskilgreiningar %1 hafa sama lykil og annar valinn haus og því er ekki hægt að greina línur þeirra að.';
        LostLineErr: Label '%2 selected records of line definition %1 have no selected header in line definition %3.', Comment = '%1 = line definition code, %2 = number of records, %3 = header line definition code||is-IS=%2 valdar færslur línuskilgreiningar %1 eiga engan valinn haus í línuskilgreiningu %3.';
        MixedGroupErr: Label 'Data Exch. Field Grouping of line definition %1 puts %2 selected records into a group with lines of another header.', Comment = '%1 = line definition code, %2 = number of records||is-IS=Data Exch. Field Grouping í línuskilgreiningu %1 setur %2 valdar færslur í hóp með línum annars hauss.';
    begin
        Clear(ProblemLines);
        FilterLines(MainMapping."Data Exch. Def Code", DataExchLineDef);
        DataExchLineDef.SetFilter("Parent Code", '<>%1', '');
        if DataExchLineDef.FindSet() then
            repeat
                HeaderLineDef.Get(DataExchLineDef."Data Exch. Def Code", DataExchLineDef."Parent Code");
                RepeatedCount := ReadHeaderKeys(HeaderLineDef, DataExchLineDef, SelectionView(HeaderLineDef, MainMapping, MainView, TableFilters), HeaderKeys);
                CheckLineKeys(DataExchLineDef, SelectionView(DataExchLineDef, MainMapping, MainView, TableFilters), HeaderKeys, LostCount, MixedCount);
                if RepeatedCount > 0 then
                    AddSelectionProblem(HeaderLineDef.Code, StrSubstNo(RepeatedHeaderErr, HeaderLineDef.Code, RepeatedCount), Problems, ProblemLines);
                if LostCount > 0 then
                    AddSelectionProblem(DataExchLineDef.Code, StrSubstNo(LostLineErr, DataExchLineDef.Code, LostCount, HeaderLineDef.Code), Problems, ProblemLines);
                if MixedCount > 0 then
                    AddSelectionProblem(DataExchLineDef.Code, StrSubstNo(MixedGroupErr, DataExchLineDef.Code, MixedCount), Problems, ProblemLines);
            until DataExchLineDef.Next() = 0;
    end;

    // Two line definitions of one header can find the same problem.
    local procedure AddSelectionProblem(LineCode: Code[20]; Problem: Text; var Problems: List of [Text]; var ProblemLines: List of [Code[20]])
    begin
        if Problems.Contains(Problem) then
            exit;
        Problems.Add(Problem);
        ProblemLines.Add(LineCode);
    end;

    // The filter a line definition gets: the same rules as MapFurtherLine of the JSON writer.
    local procedure SelectionView(DataExchLineDef: Record "Data Exch. Line Def"; MainMapping: Record "Data Exch. Mapping"; MainView: Text; TableFilters: Dictionary of [Integer, Text]): Text
    var
        TableId: Integer;
    begin
        if DataExchLineDef.Code = MainMapping."Data Exch. Line Def Code" then
            exit(MainView);
        TableId := MappedTable(DataExchLineDef);
        if TableFilters.ContainsKey(TableId) then
            exit(TableFilters.Get(TableId));
        if TableId = MainMapping."Table ID" then
            exit(MainView);
        exit('');
    end;

    // One group of Data Exch. Field Grouping is one header; Export Mapping takes its key from the first record.
    local procedure ReadHeaderKeys(HeaderLineDef: Record "Data Exch. Line Def"; DataExchLineDef: Record "Data Exch. Line Def"; HeaderView: Text; var HeaderKeys: Dictionary of [Text, Integer]) RepeatedCount: Integer
    var
        TempKeyMapping: Record "Data Exch. Field Mapping" temporary;
        HeaderRef: RecordRef;
        GroupFields: List of [Integer];
        Groups: List of [Text];
        GroupText: Text;
        KeyText: Text;
        IsNewHeader: Boolean;
        KeyCount: Integer;
    begin
        Clear(HeaderKeys);
        ReadKeyMappings(DataExchLineDef, HeaderLineDef, true, TempKeyMapping);
        ReadGroupFields(HeaderLineDef, GroupFields);
        OpenSelection(HeaderLineDef, HeaderView, TempKeyMapping, GroupFields, HeaderRef);
        if HeaderRef.FindSet() then
            repeat
                IsNewHeader := true;
                if GroupFields.Count() > 0 then begin
                    GroupText := GroupValues(HeaderRef, GroupFields);
                    IsNewHeader := not Groups.Contains(GroupText);
                    if IsNewHeader then
                        Groups.Add(GroupText);
                end;
                if IsNewHeader then begin
                    KeyText := SourceKey(HeaderRef, TempKeyMapping);
                    KeyCount := 0;
                    if HeaderKeys.ContainsKey(KeyText) then
                        KeyCount := HeaderKeys.Get(KeyText);
                    HeaderKeys.Set(KeyText, KeyCount + 1);
                end;
            until HeaderRef.Next() = 0;
        foreach KeyCount in HeaderKeys.Values() do
            if KeyCount > 1 then
                RepeatedCount += KeyCount;
    end;

    local procedure CheckLineKeys(DataExchLineDef: Record "Data Exch. Line Def"; LineView: Text; HeaderKeys: Dictionary of [Text, Integer]; var LostCount: Integer; var MixedCount: Integer)
    var
        HeaderLineDef: Record "Data Exch. Line Def";
        TempKeyMapping: Record "Data Exch. Field Mapping" temporary;
        LineRef: RecordRef;
        GroupFields: List of [Integer];
        GroupKeys: Dictionary of [Text, Text];
        GroupText: Text;
        KeyText: Text;
    begin
        LostCount := 0;
        MixedCount := 0;
        ReadKeyMappings(DataExchLineDef, HeaderLineDef, false, TempKeyMapping);
        ReadGroupFields(DataExchLineDef, GroupFields);
        OpenSelection(DataExchLineDef, LineView, TempKeyMapping, GroupFields, LineRef);
        if LineRef.FindSet() then
            repeat
                KeyText := SourceKey(LineRef, TempKeyMapping);
                if not HeaderKeys.ContainsKey(KeyText) then
                    LostCount += 1;
                if GroupFields.Count() > 0 then begin
                    GroupText := GroupValues(LineRef, GroupFields);
                    if not GroupKeys.ContainsKey(GroupText) then
                        GroupKeys.Add(GroupText, KeyText)
                    else
                        if GroupKeys.Get(GroupText) <> KeyText then
                            MixedCount += 1;
                end;
            until LineRef.Next() = 0;
    end;

    local procedure OpenSelection(DataExchLineDef: Record "Data Exch. Line Def"; TableView: Text; var TempKeyMapping: Record "Data Exch. Field Mapping" temporary; GroupFields: List of [Integer]; var SourceRef: RecordRef)
    var
        FieldId: Integer;
    begin
        SourceRef.Open(MappedTable(DataExchLineDef));
        if TableView <> '' then
            // tableView validated by the caller
            SourceRef.SetView(TableView);
        SourceRef.ReadIsolation := IsolationLevel::ReadCommitted;
        if TempKeyMapping.FindSet() then
            repeat
                AddLoadField(SourceRef, TempKeyMapping."Field ID");
            until TempKeyMapping.Next() = 0;
        foreach FieldId in GroupFields do
            AddLoadField(SourceRef, FieldId);
    end;

    local procedure AddLoadField(var SourceRef: RecordRef; FieldId: Integer)
    begin
        if not SourceRef.FieldExist(FieldId) then
            exit;
        if SourceRef.Field(FieldId).Class() = FieldClass::Normal then
            SourceRef.AddLoadFields(FieldId);
    end;

    local procedure ReadGroupFields(DataExchLineDef: Record "Data Exch. Line Def"; var GroupFields: List of [Integer])
    var
        DataExchFieldGrouping: Record "Data Exch. Field Grouping";
    begin
        Clear(GroupFields);
        DataExchFieldGrouping.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchFieldGrouping.SetLoadFields("Field ID");
        DataExchFieldGrouping.SetRange("Data Exch. Def Code", DataExchLineDef."Data Exch. Def Code");
        DataExchFieldGrouping.SetRange("Data Exch. Line Def Code", DataExchLineDef.Code);
        if DataExchFieldGrouping.FindSet() then
            repeat
                GroupFields.Add(DataExchFieldGrouping."Field ID");
            until DataExchFieldGrouping.Next() = 0;
    end;

    local procedure GroupValues(var SourceRef: RecordRef; GroupFields: List of [Integer]) Result: Text
    var
        Values: JsonArray;
        FieldId: Integer;
    begin
        foreach FieldId in GroupFields do
            Values.Add(Format(SourceRef.Field(FieldId).Value(), 0, 9));
        Values.WriteTo(Result);
    end;

    // A JSON array keeps the parts of a composite key apart whatever characters they hold.
    local procedure SourceKey(var SourceRef: RecordRef; var TempKeyMapping: Record "Data Exch. Field Mapping" temporary) Result: Text
    var
        SourceField: FieldRef;
        Values: JsonArray;
    begin
        if TempKeyMapping.FindSet() then
            repeat
                if TempKeyMapping."Use Default Value" then
                    Values.Add(TempKeyMapping."Default Value")
                else begin
                    SourceField := SourceRef.Field(TempKeyMapping."Field ID");
                    if SourceField.Class() = FieldClass::FlowField then
                        SourceField.CalcField();
                    Values.Add(Format(SourceField.Value(), 0, 9));
                end;
            until TempKeyMapping.Next() = 0;
        Values.WriteTo(Result);
    end;

    // The key mappings of a linked line, numbered in the same order for the line and for its header.
    local procedure ReadKeyMappings(DataExchLineDef: Record "Data Exch. Line Def"; HeaderLineDef: Record "Data Exch. Line Def"; OfHeader: Boolean; var TempKeyMapping: Record "Data Exch. Field Mapping" temporary)
    var
        LinkMapping: Record "Data Exch. Field Mapping";
        KeyMapping: Record "Data Exch. Field Mapping";
        KeyNo: Integer;
    begin
        TempKeyMapping.Reset();
        TempKeyMapping.DeleteAll();
        FilterFieldMappings(DataExchLineDef, LinkMapping);
        if LinkMapping.FindSet() then
            repeat
                if IsLink(LinkMapping) then begin
                    KeyMapping := LinkMapping;
                    if OfHeader then
                        FindHeaderMapping(HeaderLineDef, LinkMapping, KeyMapping);
                    KeyNo += 1;
                    TempKeyMapping := KeyMapping;
                    // The temporary record is sorted by "Table ID", which carries the order of the key parts here.
                    TempKeyMapping."Data Exch. Def Code" := '';
                    TempKeyMapping."Data Exch. Line Def Code" := '';
                    TempKeyMapping."Table ID" := KeyNo;
                    TempKeyMapping.Insert();
                end;
            until LinkMapping.Next() = 0;
    end;

    local procedure IsLink(DataExchFieldMapping: Record "Data Exch. Field Mapping"): Boolean
    begin
        exit((DataExchFieldMapping."Target Table ID" <> 0) or (DataExchFieldMapping."Target Field ID" <> 0));
    end;

    local procedure FindHeaderMapping(HeaderLineDef: Record "Data Exch. Line Def"; LinkMapping: Record "Data Exch. Field Mapping"; var HeaderMapping: Record "Data Exch. Field Mapping"): Boolean
    var
        DataExchFieldMapping: Record "Data Exch. Field Mapping";
    begin
        FilterFieldMappings(HeaderLineDef, DataExchFieldMapping);
        DataExchFieldMapping.SetRange("Field ID", LinkMapping."Target Field ID");
        if not DataExchFieldMapping.FindFirst() then
            exit(false);
        HeaderMapping := DataExchFieldMapping;
        exit(true);
    end;

    local procedure FilterFieldMappings(DataExchLineDef: Record "Data Exch. Line Def"; var DataExchFieldMapping: Record "Data Exch. Field Mapping")
    begin
        DataExchFieldMapping.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchFieldMapping.SetLoadFields("Target Table ID", "Target Field ID", "Use Default Value", "Default Value");
        DataExchFieldMapping.SetRange("Data Exch. Def Code", DataExchLineDef."Data Exch. Def Code");
        DataExchFieldMapping.SetRange("Data Exch. Line Def Code", DataExchLineDef.Code);
        DataExchFieldMapping.SetRange("Table ID", MappedTable(DataExchLineDef));
    end;

    local procedure FilterLines(DefCode: Code[20]; var DataExchLineDef: Record "Data Exch. Line Def")
    begin
        DataExchLineDef.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchLineDef.SetLoadFields("Line Type", "Data Line Tag", "Parent Code", Namespace);
        DataExchLineDef.SetRange("Data Exch. Def Code", DefCode);
    end;

    // The first mapping is the one that is run; table 0 counts as no mapping.
    local procedure MappedTable(DataExchLineDef: Record "Data Exch. Line Def"): Integer
    var
        DataExchMapping: Record "Data Exch. Mapping";
    begin
        DataExchMapping.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchMapping.SetLoadFields("Table ID");
        DataExchMapping.SetRange("Data Exch. Def Code", DataExchLineDef."Data Exch. Def Code");
        DataExchMapping.SetRange("Data Exch. Line Def Code", DataExchLineDef.Code);
        if DataExchMapping.FindFirst() then
            exit(DataExchMapping."Table ID");
    end;

    /// <summary>Tells whether a line definition writes the root element.</summary>
    /// <param name="DataExchLineDef">The line definition.</param>
    /// <returns>True when its Data Line Tag and its Parent Code are blank.</returns>
    procedure IsRoot(DataExchLineDef: Record "Data Exch. Line Def"): Boolean
    begin
        exit((DataExchLineDef."Data Line Tag" = '') and (DataExchLineDef."Parent Code" = ''));
    end;

    local procedure CheckRoot(DefCode: Code[20]; RunLineCode: Code[20]; var Problems: List of [Text])
    var
        DataExchLineDef: Record "Data Exch. Line Def";
        RootCount: Integer;
        NoRootErr: Label 'Data Exchange definition %1 has no root: one line definition must have a blank Data Line Tag and a blank Parent Code.', Comment = '%1 = definition code||is-IS=Skilgreining gagnaskipta %1 hefur enga rót: ein línuskilgreining verður að hafa autt Data Line Tag og autt Parent Code.';
        SeveralRootsErr: Label 'Data Exchange definition %1 has %2 line definitions with a blank Data Line Tag and a blank Parent Code. Only one can write the root.', Comment = '%1 = definition code, %2 = number of line definitions||is-IS=Skilgreining gagnaskipta %1 hefur %2 línuskilgreiningar með autt Data Line Tag og autt Parent Code. Aðeins ein getur skrifað rótina.';
        RunRootErr: Label 'Line definition %1 is the one that is run, but its Data Line Tag and Parent Code are blank, so it would write the root. Send lineDef with another line definition, or set its Data Line Tag.', Comment = '%1 = line definition code||is-IS=Línuskilgreining %1 er sú sem er keyrð en Data Line Tag og Parent Code hennar eru auð og því myndi hún skrifa rótina. Sendu lineDef með annarri línuskilgreiningu eða stilltu Data Line Tag hennar.';
    begin
        FilterLines(DefCode, DataExchLineDef);
        DataExchLineDef.SetRange("Data Line Tag", '');
        DataExchLineDef.SetRange("Parent Code", '');
        RootCount := DataExchLineDef.Count();
        if RootCount = 0 then
            Problems.Add(StrSubstNo(NoRootErr, DefCode));
        if RootCount > 1 then
            Problems.Add(StrSubstNo(SeveralRootsErr, DefCode, RootCount));
        DataExchLineDef.SetRange(Code, RunLineCode);
        if not DataExchLineDef.IsEmpty() then
            Problems.Add(StrSubstNo(RunRootErr, RunLineCode));
    end;

    // The first part of the Path is the element that repeats, so every column has to stay inside it.
    local procedure CheckPaths(DataExchLineDef: Record "Data Exch. Line Def"; var Problems: List of [Text])
    var
        DataExchColumnDef: Record "Data Exch. Column Def";
        Parts: List of [Text];
        FirstPart: Text;
        NoPathErr: Label 'Line definition %1 has no column with a Path, so its records write nothing to the XML file.', Comment = '%1 = line definition code||is-IS=Línuskilgreining %1 hefur engan dálk með Path og því skrifa færslur hennar ekkert í XML-skrána.';
        FirstPartErr: Label 'The Path of column %2 of line definition %1 does not start with the element %3. All columns of a line definition must share the first part of the Path, which is the element written once per record.', Comment = '%1 = line definition code, %2 = column no., %3 = element name||is-IS=Path fyrir dálk %2 í línuskilgreiningu %1 byrjar ekki á einindinu %3. Allir dálkar línuskilgreiningar verða að hafa sama fyrsta hluta í Path, en hann er einindið sem er skrifað einu sinni fyrir hverja færslu.';
        FirstAttributeErr: Label 'The first Path of line definition %1, in column %2, names an attribute of the element %3. A column before it must write the element.', Comment = '%1 = line definition code, %2 = column no., %3 = element name||is-IS=Fyrsta Path línuskilgreiningar %1, í dálki %2, tilgreinir eigind einindisins %3. Dálkur á undan honum verður að skrifa einindið.';
    begin
        FilterColumns(DataExchLineDef, DataExchColumnDef);
        if DataExchColumnDef.FindSet() then
            repeat
                Parts := PathParts(DataExchColumnDef.Path);
                if Parts.Count() > 0 then
                    if FirstPart = '' then begin
                        FirstPart := Parts.Get(1);
                        if IsAttributePart(FirstPart) then
                            Problems.Add(StrSubstNo(FirstAttributeErr, DataExchLineDef.Code, DataExchColumnDef."Column No.", BaseName(FirstPart)));
                    end else
                        if not SharesFirstPart(Parts.Get(1), FirstPart) then
                            Problems.Add(StrSubstNo(FirstPartErr, DataExchLineDef.Code, DataExchColumnDef."Column No.", BaseName(FirstPart)));
            until DataExchColumnDef.Next() = 0;
        if FirstPart = '' then
            Problems.Add(StrSubstNo(NoPathErr, DataExchLineDef.Code));
    end;

    local procedure SharesFirstPart(Part: Text; FirstPart: Text): Boolean
    begin
        if (Part = FirstPart) or (Part = BaseName(FirstPart)) then
            exit(true);
        exit(IsAttributePart(Part) and (BaseName(Part) = BaseName(FirstPart)));
    end;

    local procedure FilterColumns(DataExchLineDef: Record "Data Exch. Line Def"; var DataExchColumnDef: Record "Data Exch. Column Def")
    begin
        DataExchColumnDef.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchColumnDef.SetLoadFields(Path);
        DataExchColumnDef.SetRange("Data Exch. Def Code", DataExchLineDef."Data Exch. Def Code");
        DataExchColumnDef.SetRange("Data Exch. Line Def Code", DataExchLineDef.Code);
    end;

    local procedure CheckLink(DataExchLineDef: Record "Data Exch. Line Def"; var Problems: List of [Text])
    var
        HeaderLineDef: Record "Data Exch. Line Def";
        UnknownParentErr: Label 'Parent Code %2 of line definition %1 is not a line definition of the same Data Exchange definition.', Comment = '%1 = line definition code, %2 = parent code||is-IS=Parent Code %2 í línuskilgreiningu %1 er ekki línuskilgreining í sömu skilgreiningu gagnaskipta.';
        RootParentErr: Label 'Parent Code %2 of line definition %1 names the root, which is written once. Leave Parent Code blank, or name the line definition that writes the header.', Comment = '%1 = line definition code, %2 = parent code||is-IS=Parent Code %2 í línuskilgreiningu %1 tilgreinir rótina sem er skrifuð einu sinni. Hafðu Parent Code autt eða tilgreindu línuskilgreininguna sem skrifar hausinn.';
        LinkLevelErr: Label 'Line definition %1 is linked to line definition %2, which itself has a Parent Code. Only one link level is supported.', Comment = '%1 = line definition code, %2 = parent code||is-IS=Línuskilgreining %1 er tengd línuskilgreiningu %2 sem er sjálf með Parent Code. Aðeins eitt tengistig er stutt.';
    begin
        if not HeaderLineDef.Get(DataExchLineDef."Data Exch. Def Code", DataExchLineDef."Parent Code") then begin
            Problems.Add(StrSubstNo(UnknownParentErr, DataExchLineDef.Code, DataExchLineDef."Parent Code"));
            exit;
        end;
        if HeaderLineDef."Parent Code" <> '' then begin
            Problems.Add(StrSubstNo(LinkLevelErr, DataExchLineDef.Code, HeaderLineDef.Code));
            exit;
        end;
        if IsRoot(HeaderLineDef) then begin
            Problems.Add(StrSubstNo(RootParentErr, DataExchLineDef.Code, HeaderLineDef.Code));
            exit;
        end;
        CheckLinkMappings(DataExchLineDef, HeaderLineDef, Problems);
        CheckLinkedTag(DataExchLineDef, HeaderLineDef, Problems);
    end;

    local procedure CheckLinkMappings(DataExchLineDef: Record "Data Exch. Line Def"; HeaderLineDef: Record "Data Exch. Line Def"; var Problems: List of [Text])
    var
        LinkMapping: Record "Data Exch. Field Mapping";
        HeaderMapping: Record "Data Exch. Field Mapping";
        HasLink: Boolean;
        NoLinkErr: Label 'Line definition %1 has Parent Code %2, but none of its field mappings has a Target Table ID and Target Field ID that name the key of the header.', Comment = '%1 = line definition code, %2 = parent code||is-IS=Línuskilgreining %1 er með Parent Code %2 en engin reitavörpun hennar er með Target Table ID og Target Field ID sem tilgreina lykil haussins.';
        LinkTableErr: Label 'The mapping of column %2 of line definition %1 has Target Table ID %3, but its header %4 is mapped to table %5.', Comment = '%1 = line definition code, %2 = column no., %3 = target table id, %4 = parent code, %5 = table id of the parent||is-IS=Vörpun dálks %2 í línuskilgreiningu %1 er með Target Table ID %3 en hausinn %4 er varpaður á töflu %5.';
        LinkFieldErr: Label 'The mapping of column %2 of line definition %1 has Target Field ID %3, but its header %4 maps that field to no column.', Comment = '%1 = line definition code, %2 = column no., %3 = target field id, %4 = parent code||is-IS=Vörpun dálks %2 í línuskilgreiningu %1 er með Target Field ID %3 en hausinn %4 varpar þeim reit ekki á neinn dálk.';
    begin
        // A line definition without a mapping is reported on its own.
        if (MappedTable(DataExchLineDef) = 0) or (MappedTable(HeaderLineDef) = 0) then
            exit;
        FilterFieldMappings(DataExchLineDef, LinkMapping);
        if LinkMapping.FindSet() then
            repeat
                if IsLink(LinkMapping) then begin
                    HasLink := true;
                    if LinkMapping."Target Table ID" <> MappedTable(HeaderLineDef) then
                        Problems.Add(StrSubstNo(LinkTableErr, DataExchLineDef.Code, LinkMapping."Column No.", LinkMapping."Target Table ID", HeaderLineDef.Code, MappedTable(HeaderLineDef)))
                    else
                        if not FindHeaderMapping(HeaderLineDef, LinkMapping, HeaderMapping) then
                            Problems.Add(StrSubstNo(LinkFieldErr, DataExchLineDef.Code, LinkMapping."Column No.", LinkMapping."Target Field ID", HeaderLineDef.Code));
                end;
            until LinkMapping.Next() = 0;
        if not HasLink then
            Problems.Add(StrSubstNo(NoLinkErr, DataExchLineDef.Code, HeaderLineDef.Code));
    end;

    // Linked lines go into the repeating element of the header, or into an element that the header writes in it.
    local procedure CheckLinkedTag(DataExchLineDef: Record "Data Exch. Line Def"; HeaderLineDef: Record "Data Exch. Line Def"; var Problems: List of [Text])
    var
        HeaderPlace: Text;
        LinkedTagErr: Label 'Data Line Tag %2 of line definition %1 must be %3, the element of its header %4, or an element below it that a column of the header writes.', Comment = '%1 = line definition code, %2 = data line tag, %3 = expected data line tag, %4 = parent code||is-IS=Data Line Tag %2 í línuskilgreiningu %1 verður að vera %3, einindi haussins %4, eða einindi undir því sem dálkur haussins skrifar.';
    begin
        HeaderPlace := ElementPlace(HeaderLineDef);
        // Without a Path the header has no element; that is reported on the header.
        if HeaderPlace = '' then
            exit;
        if not IsLinkedPlace(DataExchLineDef."Data Line Tag", HeaderLineDef, HeaderPlace) then
            Problems.Add(StrSubstNo(LinkedTagErr, DataExchLineDef.Code, DataExchLineDef."Data Line Tag", HeaderPlace, HeaderLineDef.Code));
    end;

    local procedure IsLinkedPlace(LineTag: Text; HeaderLineDef: Record "Data Exch. Line Def"; HeaderPlace: Text): Boolean
    var
        DataExchColumnDef: Record "Data Exch. Column Def";
        LinePlace: Text;
        TagPlace: Text;
    begin
        if not IsPlainTag(LineTag) then
            exit(false);
        // A [node = value] part selects a header; the link does that here. The header's own tag may have one.
        if LineTag.Contains('[') then begin
            if not LineTag.StartsWith(HeaderLineDef."Data Line Tag") then
                exit(false);
            if CopyStr(LineTag, StrLen(HeaderLineDef."Data Line Tag") + 1).Contains('[') then
                exit(false);
        end;
        LinePlace := PlaceOf(LineTag);
        if LinePlace = HeaderPlace then
            exit(true);
        if not LinePlace.StartsWith(HeaderPlace + '/') then
            exit(false);
        TagPlace := PlaceOf(HeaderLineDef."Data Line Tag");
        FilterColumns(HeaderLineDef, DataExchColumnDef);
        if DataExchColumnDef.FindSet() then
            repeat
                if (TagPlace + WrittenPlace(DataExchColumnDef.Path) + '/').StartsWith(LinePlace + '/') then
                    exit(true);
            until DataExchColumnDef.Next() = 0;
        exit(false);
    end;

    // Without a link such a line would land in the first header only.
    local procedure CheckUnlinkedTag(DataExchLineDef: Record "Data Exch. Line Def"; var Problems: List of [Text])
    var
        HeaderLineDef: Record "Data Exch. Line Def";
        HeaderPlace: Text;
        LinePlace: Text;
        HasHeader: Boolean;
        UnlinkedTagErr: Label 'Data Line Tag %2 of line definition %1 points into header %3, which has linked lines. Set Parent Code %3 and a key mapping on it as well, or move it out of the header.', Comment = '%1 = line definition code, %2 = data line tag, %3 = header line definition code||is-IS=Data Line Tag %2 í línuskilgreiningu %1 vísar inn í hausinn %3 sem er með tengdar línur. Stilltu einnig Parent Code %3 og lykilvörpun á hana eða færðu hana út úr hausnum.';
        PlainTagErr: Label 'Data Line Tag %2 of line definition %1 must be a plain path such as /Invoices when the definition has linked lines.', Comment = '%1 = line definition code, %2 = data line tag||is-IS=Data Line Tag %2 í línuskilgreiningu %1 verður að vera einföld slóð, eins og /Invoices, þegar skilgreiningin er með tengdar línur.';
    begin
        LinePlace := PlaceOf(DataExchLineDef."Data Line Tag");
        FilterLines(DataExchLineDef."Data Exch. Def Code", HeaderLineDef);
        if HeaderLineDef.FindSet() then
            repeat
                if HasLinkedLines(HeaderLineDef."Data Exch. Def Code", HeaderLineDef.Code) then begin
                    HasHeader := true;
                    HeaderPlace := ElementPlace(HeaderLineDef);
                    if (HeaderPlace <> '') and (HeaderLineDef.Code <> DataExchLineDef.Code) and not IsRoot(HeaderLineDef) then
                        if (LinePlace + '/').StartsWith(HeaderPlace + '/') then
                            Problems.Add(StrSubstNo(UnlinkedTagErr, DataExchLineDef.Code, DataExchLineDef."Data Line Tag", HeaderLineDef.Code));
                end;
            until HeaderLineDef.Next() = 0;
        if HasHeader and not IsPlainTag(DataExchLineDef."Data Line Tag") then
            Problems.Add(StrSubstNo(PlainTagErr, DataExchLineDef.Code, DataExchLineDef."Data Line Tag"));
    end;

    // An absolute path of element names, apart from [node = value] parts: only then its place is known.
    local procedure IsPlainTag(LineTag: Text): Boolean
    var
        Parts: List of [Text];
        Part: Text;
        Index: Integer;
    begin
        LineTag := WithoutPredicates(LineTag);
        if not LineTag.StartsWith('/') then
            exit(false);
        Parts := LineTag.Split('/');
        for Index := 2 to Parts.Count() do begin
            Part := Parts.Get(Index);
            if (Part in ['', '.', '..']) or Part.Contains('*') or Part.Contains('|') or Part.Contains('(') or Part.Contains('::') then
                exit(false);
        end;
        exit(true);
    end;

    // The element names of a tag or path without [..] parts and namespace prefixes, such as /Invoices/Invoice.
    local procedure PlaceOf(PathText: Text) Place: Text
    var
        Part: Text;
    begin
        foreach Part in WithoutPredicates(PathText).Split('/') do
            if Part <> '' then
                Place += '/' + ElementName(Part);
    end;

    // The element a line definition writes once per record, with its place in the file.
    local procedure ElementPlace(DataExchLineDef: Record "Data Exch. Line Def"): Text
    var
        DataExchColumnDef: Record "Data Exch. Column Def";
        Parts: List of [Text];
    begin
        FilterColumns(DataExchLineDef, DataExchColumnDef);
        if DataExchColumnDef.FindSet() then
            repeat
                Parts := PathParts(DataExchColumnDef.Path);
                if Parts.Count() > 0 then
                    exit(PlaceOf(DataExchLineDef."Data Line Tag") + '/' + ElementName(Parts.Get(1)));
            until DataExchColumnDef.Next() = 0;
    end;

    // The elements a column writes. A part that only sets an attribute writes no element.
    local procedure WrittenPlace(PathText: Text) Place: Text
    var
        Part: Text;
    begin
        foreach Part in PathParts(PathText) do begin
            if IsAttributePart(Part) then
                exit;
            Place += '/' + ElementName(Part);
        end;
    end;

    local procedure WithoutPredicates(PathText: Text): Text
    var
        Result: TextBuilder;
        Letter: Text;
        Index: Integer;
        Depth: Integer;
    begin
        for Index := 1 to StrLen(PathText) do begin
            Letter := CopyStr(PathText, Index, 1);
            if Letter = '[' then
                Depth += 1;
            if Depth = 0 then
                Result.Append(Letter);
            if (Letter = ']') and (Depth > 0) then
                Depth -= 1;
        end;
        exit(Result.ToText());
    end;

    local procedure PathParts(PathText: Text) Parts: List of [Text]
    var
        Part: Text;
    begin
        foreach Part in PathText.Split('/') do
            if Part <> '' then
                Parts.Add(Part);
    end;

    // Element[@name] sets an attribute; Element[@name="value"] writes an element with fixed attributes.
    local procedure IsAttributePart(Part: Text): Boolean
    begin
        exit(Part.Contains('@') and not Part.Contains('='));
    end;

    local procedure BaseName(Part: Text): Text
    begin
        exit(Part.Split('[').Get(1));
    end;

    local procedure ElementName(Part: Text): Text
    begin
        Part := BaseName(Part);
        exit(CopyStr(Part, StrPos(Part, ':') + 1));
    end;

    local procedure WriteFile(var DataExch: Record "Data Exch.")
    var
        DataExchDef: Record "Data Exch. Def";
        LineDataExch: Record "Data Exch.";
        XmlDoc: XmlDocument;
        Problems: List of [Text];
        LineCode: Code[20];
        FileOutStream: OutStream;
    begin
        DataExchDef.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchDef.SetLoadFields("File Type");
        DataExchDef.Get(DataExch."Data Exch. Def Code");
        Problems := FindProblems(DataExchDef, DataExch."Data Exch. Line Def Code");
        if Problems.Count() > 0 then
            Error(Problems.Get(1));

        ReadDefinition(DataExchDef.Code);
        MapLines(DataExch);
        WriteRoot(XmlDoc);
        foreach LineCode in WriteOrder(DataExch."Data Exch. Line Def Code") do
            WriteLine(LineCode, DataExch."Data Exch. Line Def Code", XmlDoc);

        DataExch."File Content".CreateOutStream(FileOutStream);
        XmlDoc.WriteTo(FileOutStream);
        DataExch.Modify(true);
        foreach LineCode in EntryNos.Keys() do
            if LineCode <> DataExch."Data Exch. Line Def Code" then begin
                LineDataExch.Get(EntryNos.Get(LineCode));
                LineDataExch.Delete(true);
            end;
    end;

    local procedure ReadDefinition(DefCode: Code[20])
    var
        DataExchColumnDef: Record "Data Exch. Column Def";
        DataExchLineDef: Record "Data Exch. Line Def";
    begin
        TempLineDef.Reset();
        TempLineDef.DeleteAll();
        TempColumnDef.Reset();
        TempColumnDef.DeleteAll();
        DataExchLineDef.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchLineDef.SetRange("Data Exch. Def Code", DefCode);
        if DataExchLineDef.FindSet() then
            repeat
                TempLineDef := DataExchLineDef;
                TempLineDef.Insert();
            until DataExchLineDef.Next() = 0;
        DataExchColumnDef.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchColumnDef.SetRange("Data Exch. Def Code", DefCode);
        if DataExchColumnDef.FindSet() then
            repeat
                TempColumnDef := DataExchColumnDef;
                TempColumnDef.Insert();
            until DataExchColumnDef.Next() = 0;
    end;

    // Every line definition is mapped before the first one is written, so the order of the codes does not matter.
    local procedure MapLines(var DataExch: Record "Data Exch.")
    var
        LineDataExch: Record "Data Exch.";
        JsonWriter: Codeunit "DataExch Json Writer ori";
    begin
        Clear(EntryNos);
        EntryNos.Add(DataExch."Data Exch. Line Def Code", DataExch."Entry No.");
        TempLineDef.Reset();
        TempLineDef.SetFilter(Code, '<>%1', DataExch."Data Exch. Line Def Code");
        if TempLineDef.FindSet() then
            repeat
                JsonWriter.MapFurtherLine(DataExch, TempLineDef, LineDataExch);
                EntryNos.Add(TempLineDef.Code, LineDataExch."Entry No.");
            until TempLineDef.Next() = 0;
    end;

    // Headers first, then further lines, then the line that is run; within each, a container before its content.
    // Linked lines are missing here: they are written together with their header.
    local procedure WriteOrder(RunLineCode: Code[20]) LineCodes: List of [Code[20]]
    var
        Depth: Integer;
        MaxDepth: Integer;
    begin
        MaxDepth := 1;
        TempLineDef.Reset();
        if TempLineDef.FindSet() then
            repeat
                if TagDepth(TempLineDef) > MaxDepth then
                    MaxDepth := TagDepth(TempLineDef);
            until TempLineDef.Next() = 0;
        for Depth := 1 to MaxDepth do
            AddLines(RunLineCode, true, Depth, LineCodes);
        for Depth := 1 to MaxDepth do
            AddLines(RunLineCode, false, Depth, LineCodes);
        TempLineDef.SetRange(Code, RunLineCode);
        TempLineDef.FindFirst();
        if (TempLineDef."Parent Code" = '') and not LineCodes.Contains(RunLineCode) then
            LineCodes.Add(RunLineCode);
    end;

    local procedure AddLines(RunLineCode: Code[20]; Headers: Boolean; Depth: Integer; var LineCodes: List of [Code[20]])
    var
        IsHeader: Boolean;
        IsLinkedHeader: Boolean;
    begin
        if TempLineDef.FindSet() then
            repeat
                if (TempLineDef."Parent Code" = '') and not IsRoot(TempLineDef) and (TagDepth(TempLineDef) = Depth) then begin
                    IsLinkedHeader := HasLinkedLines(TempLineDef."Data Exch. Def Code", TempLineDef.Code);
                    IsHeader := IsLinkedHeader or (TempLineDef."Line Type" = TempLineDef."Line Type"::Header);
                    if (IsHeader = Headers) and (IsLinkedHeader or (TempLineDef.Code <> RunLineCode)) then
                        LineCodes.Add(TempLineDef.Code);
                end;
            until TempLineDef.Next() = 0;
    end;

    // At least 1, so a tag that is not a path of names is still written.
    local procedure TagDepth(DataExchLineDef: Record "Data Exch. Line Def"): Integer
    begin
        exit(PlaceOf(DataExchLineDef."Data Line Tag").Split('/').Count());
    end;

    // The first column with a Path gives the name and the text of the root element.
    local procedure WriteRoot(var XmlDoc: XmlDocument)
    var
        RootElement: XmlElement;
        Current: XmlElement;
        RecordElement: XmlElement;
        HasElement: Boolean;
        RootName: Text;
        RootEntryNo: Integer;
    begin
        TempLineDef.Reset();
        TempLineDef.SetRange("Data Line Tag", '');
        TempLineDef.SetRange("Parent Code", '');
        TempLineDef.FindFirst();
        RootEntryNo := EntryNos.Get(TempLineDef.Code);
        DefaultNamespace := TempLineDef.Namespace;

        XmlDoc := XmlDocument.Create();
        XmlDoc.SetDeclaration(XmlDeclaration.Create('1.0', 'utf-8', 'yes'));
        NamespaceManager.NameTable(XmlDoc.NameTable());
        NamespaceManager.AddNamespace(DefaultPrefixTok, DefaultNamespace);

        TempColumnDef.SetRange("Data Exch. Line Def Code", TempLineDef.Code);
        TempColumnDef.SetFilter(Path, '<>%1', '');
        if not TempColumnDef.FindSet() then begin
            XmlDoc.Add(XmlElement.Create(RootNameTok, DefaultNamespace));
            exit;
        end;
        if not TempColumnDef.Path.Split('/').Get(2, RootName) then
            RootName := RootNameTok;
        XmlDoc.Add(XmlElement.Create(RootName, DefaultNamespace, FieldValue(RootEntryNo, 1, TempColumnDef."Column No.")));
        HasElement := true;
        while TempColumnDef.Next() <> 0 do begin
            XmlDoc.GetRoot(RootElement);
            Current := RootElement;
            AddColumn(TempColumnDef, FieldValue(RootEntryNo, 1, TempColumnDef."Column No."), Current, RecordElement, HasElement);
        end;
    end;

    // A Header or Footer line without linked lines writes one record; every other line writes all of them.
    local procedure WriteLine(LineCode: Code[20]; RunLineCode: Code[20]; var XmlDoc: XmlDocument)
    var
        DataExchLineDef: Record "Data Exch. Line Def";
        TempLinkedLineDef: Record "Data Exch. Line Def" temporary;
        Container: XmlElement;
        RecordElement: XmlElement;
        LinkedKey: Text;
        UsedKeys: List of [Text];
        HasElement: Boolean;
        LineNo: Integer;
        LineCount: Integer;
        LostCount: Integer;
        LostLineErr: Label '%2 lines have no header in line definition %1 after the values were mapped, so nothing was exported. Use the same Data Format and transformation rule on the key columns of both.', Comment = '%1 = header line definition code, %2 = number of lines||is-IS=%2 línur eiga engan haus í línuskilgreiningu %1 eftir vörpun gilda og því var ekkert flutt út. Notaðu sama Data Format og sömu umbreytingarreglu á lykildálka beggja.';
    begin
        TempLineDef.Reset();
        TempLineDef.SetRange(Code, LineCode);
        TempLineDef.FindFirst();
        DataExchLineDef := TempLineDef;
        Container := FindContainer(XmlDoc, DataExchLineDef);
        ReadLinkedLines(DataExchLineDef, TempLinkedLineDef);
        LineCount := LastLineNo(EntryNos.Get(LineCode));
        if (LineCode <> RunLineCode) and TempLinkedLineDef.IsEmpty() and (DataExchLineDef."Line Type" <> DataExchLineDef."Line Type"::Detail) then
            LineCount := 1;
        for LineNo := 1 to LineCount do begin
            HasElement := BuildElement(LineCode, LineNo, RecordElement);
            AddLinkedLines(DataExchLineDef, LineNo, RunLineCode, TempLinkedLineDef, HasElement, UsedKeys, RecordElement);
            if HasElement then
                Container.Add(RecordElement);
        end;
        foreach LinkedKey in LinesByKey.Keys() do
            LostCount += LinesByKey.Get(LinkedKey).Count();
        if LostCount > 0 then
            Error(LostLineErr, LineCode, LostCount);
    end;

    // Reads the linked line definitions of a header and, by mapped key, the lines of each.
    local procedure ReadLinkedLines(HeaderLineDef: Record "Data Exch. Line Def"; var TempLinkedLineDef: Record "Data Exch. Line Def" temporary)
    var
        EntryNo: Integer;
        LineNo: Integer;
    begin
        Clear(LinesByKey);
        Clear(LineKeyColumns);
        Clear(HeaderKeyColumns);
        TempLineDef.Reset();
        TempLineDef.SetRange("Parent Code", HeaderLineDef.Code);
        if TempLineDef.FindSet() then
            repeat
                TempLinkedLineDef := TempLineDef;
                TempLinkedLineDef.Insert();
                LineKeyColumns.Add(TempLineDef.Code, KeyColumns(TempLineDef, HeaderLineDef, false));
                HeaderKeyColumns.Add(TempLineDef.Code, KeyColumns(TempLineDef, HeaderLineDef, true));
                EntryNo := EntryNos.Get(TempLineDef.Code);
                for LineNo := 1 to LastLineNo(EntryNo) do
                    AddLineToKey(MappedKey(TempLineDef.Code, LineKeyColumns.Get(TempLineDef.Code), EntryNo, LineNo), LineNo);
            until TempLineDef.Next() = 0;
    end;

    local procedure KeyColumns(DataExchLineDef: Record "Data Exch. Line Def"; HeaderLineDef: Record "Data Exch. Line Def"; OfHeader: Boolean) Columns: List of [Integer]
    var
        TempKeyMapping: Record "Data Exch. Field Mapping" temporary;
    begin
        ReadKeyMappings(DataExchLineDef, HeaderLineDef, OfHeader, TempKeyMapping);
        if TempKeyMapping.FindSet() then
            repeat
                Columns.Add(TempKeyMapping."Column No.");
            until TempKeyMapping.Next() = 0;
    end;

    local procedure AddLineToKey(LinkedKey: Text; LineNo: Integer)
    var
        LineNos: List of [Integer];
    begin
        if LinesByKey.ContainsKey(LinkedKey) then
            LineNos := LinesByKey.Get(LinkedKey);
        LineNos.Add(LineNo);
        LinesByKey.Set(LinkedKey, LineNos);
    end;

    // The key names the linked line definition too: each can have key columns of its own.
    local procedure MappedKey(LinkedCode: Code[20]; Columns: List of [Integer]; EntryNo: Integer; LineNo: Integer) Result: Text
    var
        Values: JsonArray;
        ColumnNo: Integer;
    begin
        Values.Add(LinkedCode);
        foreach ColumnNo in Columns do
            Values.Add(FieldValue(EntryNo, LineNo, ColumnNo));
        Values.WriteTo(Result);
    end;

    // The line definition that is run is written after the other lines of the header.
    local procedure AddLinkedLines(HeaderLineDef: Record "Data Exch. Line Def"; HeaderLineNo: Integer; RunLineCode: Code[20]; var TempLinkedLineDef: Record "Data Exch. Line Def" temporary; HasElement: Boolean; var UsedKeys: List of [Text]; var HeaderElement: XmlElement)
    begin
        TempLinkedLineDef.SetFilter(Code, '<>%1', RunLineCode);
        if TempLinkedLineDef.FindSet() then
            repeat
                AddLinkedLine(HeaderLineDef, HeaderLineNo, TempLinkedLineDef, HasElement, UsedKeys, HeaderElement);
            until TempLinkedLineDef.Next() = 0;
        TempLinkedLineDef.SetRange(Code, RunLineCode);
        if TempLinkedLineDef.FindFirst() then
            AddLinkedLine(HeaderLineDef, HeaderLineNo, TempLinkedLineDef, HasElement, UsedKeys, HeaderElement);
        TempLinkedLineDef.SetRange(Code);
    end;

    local procedure AddLinkedLine(HeaderLineDef: Record "Data Exch. Line Def"; HeaderLineNo: Integer; DataExchLineDef: Record "Data Exch. Line Def"; HasElement: Boolean; var UsedKeys: List of [Text]; var HeaderElement: XmlElement)
    var
        Container: XmlElement;
        RecordElement: XmlElement;
        LinkedKey: Text;
        LineNo: Integer;
        SameKeyErr: Label 'Several records of header line definition %1 have the same key for line definition %2 after the values were mapped, so nothing was exported.', Comment = '%1 = header line definition code, %2 = line definition code||is-IS=Fleiri en ein færsla hauslínuskilgreiningar %1 hafa sama lykil fyrir línuskilgreiningu %2 eftir vörpun gilda og því var ekkert flutt út.';
    begin
        LinkedKey := MappedKey(DataExchLineDef.Code, HeaderKeyColumns.Get(DataExchLineDef.Code), EntryNos.Get(HeaderLineDef.Code), HeaderLineNo);
        if UsedKeys.Contains(LinkedKey) then
            Error(SameKeyErr, HeaderLineDef.Code, DataExchLineDef.Code);
        UsedKeys.Add(LinkedKey);
        if not LinesByKey.ContainsKey(LinkedKey) then
            exit;
        Container := FindLinkedContainer(HeaderLineDef, DataExchLineDef, HasElement, HeaderElement);
        foreach LineNo in LinesByKey.Get(LinkedKey) do
            if BuildElement(DataExchLineDef.Code, LineNo, RecordElement) then
                Container.Add(RecordElement);
        LinesByKey.Remove(LinkedKey);
    end;

    // Looks only inside the header element of the line, never in the whole file.
    local procedure FindLinkedContainer(HeaderLineDef: Record "Data Exch. Line Def"; DataExchLineDef: Record "Data Exch. Line Def"; HasElement: Boolean; HeaderElement: XmlElement) Container: XmlElement
    var
        Node: XmlNode;
        Parts: List of [Text];
        Index: Integer;
        FirstBelow: Integer;
        MissingElementErr: Label 'A record of header line definition %1 did not write the element %2 that holds its lines of line definition %3, so nothing was exported. Check Export If Not Blank on the columns of the header.', Comment = '%1 = header line definition code, %2 = data line tag, %3 = line definition code||is-IS=Færsla hauslínuskilgreiningar %1 skrifaði ekki einindið %2 sem geymir línur hennar í línuskilgreiningu %3 og því var ekkert flutt út. Athugaðu Export If Not Blank á dálkum haussins.';
    begin
        if not HasElement then
            Error(MissingElementErr, HeaderLineDef.Code, DataExchLineDef."Data Line Tag", DataExchLineDef.Code);
        Container := HeaderElement;
        Parts := PathParts(PlaceOf(DataExchLineDef."Data Line Tag"));
        FirstBelow := PathParts(ElementPlace(HeaderLineDef)).Count() + 1;
        for Index := FirstBelow to Parts.Count() do begin
            if not Container.SelectSingleNode(DefaultPrefixTok + ':' + Parts.Get(Index), NamespaceManager, Node) then
                Error(MissingElementErr, HeaderLineDef.Code, DataExchLineDef."Data Line Tag", DataExchLineDef.Code);
            Container := Node.AsXmlElement();
        end;
    end;

    // The same lookup as codeunit 1283, but a missing element is an error instead of lost lines.
    local procedure FindContainer(XmlDoc: XmlDocument; DataExchLineDef: Record "Data Exch. Line Def"): XmlElement
    var
        Node: XmlNode;
        NodePath: Text;
        TagNotFoundErr: Label 'The file has no element %2, the Data Line Tag of line definition %1, so its records have no place and nothing was exported.', Comment = '%1 = line definition code, %2 = data line tag||is-IS=Skráin hefur ekkert einindi %2, sem er Data Line Tag línuskilgreiningar %1, og því eiga færslur hennar engan stað og ekkert var flutt út.';
    begin
        NodePath := DataExchLineDef."Data Line Tag";
        if not NodePath.Contains(':') then
            NodePath := NodePath.Replace('/', '/' + DefaultPrefixTok + ':').Replace('[', '[' + DefaultPrefixTok + ':').Replace('[' + DefaultPrefixTok + ':@', '[@');
        if not XmlDoc.SelectSingleNode(NodePath, NamespaceManager, Node) then
            Error(TagNotFoundErr, DataExchLineDef.Code, DataExchLineDef."Data Line Tag");
        exit(Node.AsXmlElement());
    end;

    // Builds the element of one record outside the file. False when no column writes anything.
    local procedure BuildElement(LineCode: Code[20]; LineNo: Integer; var RecordElement: XmlElement) HasElement: Boolean
    var
        Holder: XmlElement;
        HolderDoc: XmlDocument;
        EntryNo: Integer;
    begin
        // Columns are looked up in the whole document, as codeunit 1283 does, so each record has its own.
        HolderDoc := XmlDocument.Create();
        Holder := XmlElement.Create(RootNameTok);
        HolderDoc.Add(Holder);
        EntryNo := EntryNos.Get(LineCode);
        TempColumnDef.Reset();
        TempColumnDef.SetRange("Data Exch. Line Def Code", LineCode);
        if TempColumnDef.FindSet() then
            repeat
                AddColumn(TempColumnDef, FieldValue(EntryNo, LineNo, TempColumnDef."Column No."), Holder, RecordElement, HasElement);
            until TempColumnDef.Next() = 0;
    end;

    // Follows the Path from the last written element, as codeunit 1283 does: a part that exists is entered, the
    // last part is always written.
    local procedure AddColumn(DataExchColumnDef: Record "Data Exch. Column Def"; ColumnValue: Text; var Current: XmlElement; var RecordElement: XmlElement; var HasElement: Boolean)
    var
        Existing: XmlElement;
        NewElement: XmlElement;
        Parts: List of [Text];
        ElementNamespace: Text;
        ElementText: Text;
        Part: Text;
        Prefix: Text;
        Index: Integer;
        IsLast: Boolean;
    begin
        ElementNamespace := DefaultNamespace;
        Prefix := DefaultPrefixTok;
        Parts := DataExchColumnDef.Path.Split('/');
        for Index := 1 to Parts.Count() do begin
            Part := Parts.Get(Index);
            IsLast := Index = Parts.Count();
            if Part <> '' then begin
                if BaseName(Part).Contains(':') then begin
                    Prefix := CopyStr(Part, 1, StrPos(Part, ':') - 1);
                    NamespaceManager.LookupNamespace(Prefix, ElementNamespace);
                    Part := CopyStr(Part, StrPos(Part, ':') + 1);
                end;
                if (not IsLast) and FindLast(Current, Prefix, Part, Existing) then
                    Current := Existing
                else
                    if IsAttributePart(Part) then begin
                        if FindLast(Current, Prefix, BaseName(Part), Existing) then begin
                            Current := Existing;
                            if DataExchColumnDef."Export If Not Blank" and (ColumnValue = '') then
                                exit;
                            Current.SetAttribute(Part.Split('[@').Get(2).TrimEnd(']'), ColumnValue);
                        end;
                    end else begin
                        if DataExchColumnDef."Export If Not Blank" and (ColumnValue = '') then
                            exit;
                        ElementText := '';
                        if IsLast then
                            ElementText := ColumnValue;
                        if Part.Contains('@') then begin
                            NewElement := XmlElement.Create(BaseName(Part), ElementNamespace, ElementText);
                            SetFixedAttributes(Part, NewElement);
                        end else
                            NewElement := XmlElement.Create(Part, ElementNamespace, ElementText);
                        Current.Add(NewElement);
                        Current := NewElement;
                        if not HasElement then begin
                            RecordElement := NewElement;
                            HasElement := true;
                        end;
                    end;
            end;
        end;
    end;

    local procedure FindLast(Current: XmlElement; Prefix: Text; Part: Text; var Found: XmlElement): Boolean
    var
        Nodes: XmlNodeList;
        Node: XmlNode;
    begin
        if not Current.SelectNodes('//' + Prefix + ':' + Part, NamespaceManager, Nodes) then
            exit(false);
        if Nodes.Count() = 0 then
            exit(false);
        Nodes.Get(Nodes.Count(), Node);
        Found := Node.AsXmlElement();
        exit(true);
    end;

    // Element[@a="1" and @b="2"]
    local procedure SetFixedAttributes(Part: Text; var NewElement: XmlElement)
    var
        Attribute: Text;
    begin
        foreach Attribute in Part.Split('[').Get(2).TrimEnd(']').Split(' and ') do
            NewElement.SetAttribute(Attribute.Split('=').Get(1).TrimStart('@'), Attribute.Split('=').Get(2).TrimStart('"').TrimEnd('"'));
    end;

    local procedure FieldValue(EntryNo: Integer; LineNo: Integer; ColumnNo: Integer): Text
    var
        DataExchField: Record "Data Exch. Field";
    begin
        if DataExchField.Get(EntryNo, LineNo, ColumnNo) then
            exit(DataExchField.GetValue());
    end;

    local procedure LastLineNo(EntryNo: Integer): Integer
    var
        DataExchField: Record "Data Exch. Field";
    begin
        DataExchField.SetLoadFields("Line No.");
        DataExchField.SetRange("Data Exch. No.", EntryNo);
        if DataExchField.FindLast() then
            exit(DataExchField."Line No.");
    end;
}
