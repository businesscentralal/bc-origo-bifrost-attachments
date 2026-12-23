namespace Origo.Bifrost.Attachments;

using System.IO;

/// <summary>
/// Writing codeunit for Generic Export definitions with File Type Json: writes the mapped Data Exch.
/// fields as a UTF-8 JSON file. Select it in "Reading/Writing Codeunit" of the definition.
/// </summary>
/// <remarks>
/// The entry holds the mapped fields of the line definition that is run. The writer maps every other line
/// definition itself, as codeunit 1283 Export Generic XML does. The Path of a column gives its place: the
/// last part is the property name, the parts before it are nested objects and, for a list, the last of
/// them is the list. Header and Footer lines write line 1 as properties; the line that is run and further
/// Detail lines write a list with one object per line.
/// </remarks>
codeunit 10035207 "DataExch Json Writer ori"
{
    Access = Internal;
    TableNo = "Data Exch.";

    trigger OnRun()
    begin
        WriteFile(Rec);
    end;

    var
        PlaceKinds: Dictionary of [Text, Text];
        ListTok: Label 'list', Locked = true;
        ObjectTok: Label 'object', Locked = true;
        PropertyTok: Label 'property', Locked = true;

    /// <summary>Finds everything in a definition that this writer cannot write as JSON. Reads only the definition.</summary>
    /// <param name="DataExchDef">The export definition.</param>
    /// <param name="RunLineCode">The line definition that is run; the others are written beside it.</param>
    /// <returns>One translated text per problem; empty when the definition can be written.</returns>
    procedure FindProblems(DataExchDef: Record "Data Exch. Def"; RunLineCode: Code[20]) Problems: List of [Text]
    var
        DataExchLineDef: Record "Data Exch. Line Def";
        FileTypeErr: Label 'Data Exchange definition %1 has File Type %2, but writing codeunit 10035207 DataExch Json Writer writes only File Type Json.', Comment = '%1 = definition code, %2 = file type||is-IS=Skilgreining gagnaskipta %1 er með skráargerð (File Type) %2 en skriftarkóðaeining 10035207, DataExch Json Writer, skrifar aðeins skráargerðina Json.';
        NoLineMappingErr: Label 'Line definition %1 has no mapping to a table, so the JSON file cannot be written.', Comment = '%1 = line definition code||is-IS=Línuskilgreining %1 hefur enga vörpun á töflu og því er ekki hægt að skrifa JSON-skrána.';
    begin
        Clear(PlaceKinds);
        if DataExchDef."File Type" <> DataExchDef."File Type"::Json then
            Problems.Add(StrSubstNo(FileTypeErr, DataExchDef.Code, DataExchDef."File Type"));
        DataExchLineDef.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchLineDef.SetLoadFields("Line Type");
        DataExchLineDef.SetRange("Data Exch. Def Code", DataExchDef.Code);
        if DataExchLineDef.FindSet() then
            repeat
                if DataExchLineDef.Code <> RunLineCode then
                    if not HasMapping(DataExchLineDef) then
                        Problems.Add(StrSubstNo(NoLineMappingErr, DataExchLineDef.Code));
                CheckLineLayout(DataExchLineDef, WritesList(DataExchLineDef, RunLineCode), Problems);
            until DataExchLineDef.Next() = 0;
    end;

    /// <summary>Tells whether a line definition has a mapping to a table. Shared with the CSV writer.</summary>
    /// <param name="DataExchLineDef">The line definition.</param>
    /// <returns>True when its first mapping, the one that is run, names a table; table 0 counts as no mapping.</returns>
    procedure HasMapping(DataExchLineDef: Record "Data Exch. Line Def"): Boolean
    var
        DataExchMapping: Record "Data Exch. Mapping";
    begin
        DataExchMapping.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchMapping.SetLoadFields("Table ID");
        DataExchMapping.SetRange("Data Exch. Def Code", DataExchLineDef."Data Exch. Def Code");
        DataExchMapping.SetRange("Data Exch. Line Def Code", DataExchLineDef.Code);
        if not DataExchMapping.FindFirst() then
            exit(false);
        exit(DataExchMapping."Table ID" <> 0);
    end;

    local procedure WritesList(DataExchLineDef: Record "Data Exch. Line Def"; RunLineCode: Code[20]): Boolean
    begin
        exit((DataExchLineDef.Code = RunLineCode) or
             not (DataExchLineDef."Line Type" in [DataExchLineDef."Line Type"::Header, DataExchLineDef."Line Type"::Footer]));
    end;

    local procedure CheckLineLayout(DataExchLineDef: Record "Data Exch. Line Def"; IsList: Boolean; var Problems: List of [Text])
    var
        DataExchColumnDef: Record "Data Exch. Column Def";
        Parents: List of [Text];
        PropertyName: Text;
        ParentPlace: Text;
        ListPlace: Text;
        HasList: Boolean;
        NoNameErr: Label 'Column %2 of line definition %1 has neither a Path nor a Name, so its JSON property has no name.', Comment = '%1 = line definition code, %2 = column no.||is-IS=Dálkur %2 í línuskilgreiningu %1 hefur hvorki Path né Name og því hefur JSON-eigindi hans ekkert heiti.';
        PathSyntaxErr: Label 'The Path of column %2 of line definition %1 contains [ or @, which JSON cannot express.', Comment = '%1 = line definition code, %2 = column no.||is-IS=Path fyrir dálk %2 í línuskilgreiningu %1 inniheldur [ eða @ sem ekki er hægt að tákna í JSON.';
        MixedParentsErr: Label 'Column %2 of line definition %1 has another parent path than the columns before it. All columns of one list need the same parent path.', Comment = '%1 = line definition code, %2 = column no.||is-IS=Dálkur %2 í línuskilgreiningu %1 er með aðra yfirslóð en dálkarnir á undan. Allir dálkar í sama lista þurfa að hafa sömu yfirslóð.';
        SamePlaceErr: Label 'Column %2 of line definition %1 writes %3, but that name is already used in the same place of the JSON file.', Comment = '%1 = line definition code, %2 = column no., %3 = property name||is-IS=Dálkur %2 í línuskilgreiningu %1 skrifar %3 en það heiti er þegar notað á sama stað í JSON-skránni.';
        SameListErr: Label 'Line definition %1 writes the list %2, but that name is already used in the same place of the JSON file.', Comment = '%1 = line definition code, %2 = list name||is-IS=Línuskilgreining %1 skrifar listann %2 en það heiti er þegar notað á sama stað í JSON-skránni.';
    begin
        DataExchColumnDef.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchColumnDef.SetLoadFields(Name, Path);
        DataExchColumnDef.SetRange("Data Exch. Def Code", DataExchLineDef."Data Exch. Def Code");
        DataExchColumnDef.SetRange("Data Exch. Line Def Code", DataExchLineDef.Code);
        if DataExchColumnDef.FindSet() then
            repeat
                SplitPath(DataExchColumnDef, Parents, PropertyName);
                if IsList and (Parents.Count() = 0) then
                    Parents.Add(DataExchLineDef.Code);
                ParentPlace := PlaceOf(Parents);
                case true of
                    PropertyName = '':
                        Problems.Add(StrSubstNo(NoNameErr, DataExchLineDef.Code, DataExchColumnDef."Column No."));
                    (StrPos(DataExchColumnDef.Path, '[') <> 0) or (StrPos(DataExchColumnDef.Path, '@') <> 0):
                        Problems.Add(StrSubstNo(PathSyntaxErr, DataExchLineDef.Code, DataExchColumnDef."Column No."));
                    IsList and HasList and (ParentPlace <> ListPlace):
                        Problems.Add(StrSubstNo(MixedParentsErr, DataExchLineDef.Code, DataExchColumnDef."Column No."));
                    IsList and not HasList:
                        begin
                            HasList := true;
                            ListPlace := ParentPlace;
                            if not ReservePlace(Parents, ListTok) then
                                Problems.Add(StrSubstNo(SameListErr, DataExchLineDef.Code, Parents.Get(Parents.Count())))
                            else
                                PlaceKinds.Add(ParentPlace + PlacePart(PropertyName), PropertyTok);
                        end;
                    IsList:
                        if PlaceKinds.ContainsKey(ParentPlace + PlacePart(PropertyName)) then
                            Problems.Add(StrSubstNo(SamePlaceErr, DataExchLineDef.Code, DataExchColumnDef."Column No.", PropertyName))
                        else
                            PlaceKinds.Add(ParentPlace + PlacePart(PropertyName), PropertyTok);
                    else begin
                        Parents.Add(PropertyName);
                        if not ReservePlace(Parents, PropertyTok) then
                            Problems.Add(StrSubstNo(SamePlaceErr, DataExchLineDef.Code, DataExchColumnDef."Column No.", PropertyName));
                    end;
                end;
            until DataExchColumnDef.Next() = 0;
    end;

    // Reserves the last part for a property or a list and every part before it as a shared object.
    local procedure ReservePlace(Parts: List of [Text]; Kind: Text): Boolean
    var
        Place: Text;
        Index: Integer;
    begin
        for Index := 1 to Parts.Count() - 1 do begin
            Place += PlacePart(Parts.Get(Index));
            if not PlaceKinds.ContainsKey(Place) then
                PlaceKinds.Add(Place, ObjectTok)
            else
                if PlaceKinds.Get(Place) <> ObjectTok then
                    exit(false);
        end;
        Place += PlacePart(Parts.Get(Parts.Count()));
        if PlaceKinds.ContainsKey(Place) then
            exit(false);
        PlaceKinds.Add(Place, Kind);
        exit(true);
    end;

    local procedure PlaceOf(Parts: List of [Text]) Place: Text
    var
        Part: Text;
    begin
        foreach Part in Parts do
            Place += PlacePart(Part);
    end;

    // The length keeps names apart that hold a slash, such as the Name "No./Code".
    local procedure PlacePart(Part: Text): Text
    begin
        exit('/' + Format(StrLen(Part), 0, 9) + ':' + Part);
    end;

    // A Path without any name, such as blank or "//", counts as blank: the column Name is used.
    local procedure SplitPath(DataExchColumnDef: Record "Data Exch. Column Def"; var Parents: List of [Text]; var PropertyName: Text)
    var
        Part: Text;
    begin
        Clear(Parents);
        PropertyName := '';
        foreach Part in DataExchColumnDef.Path.Split('/') do
            if Part.Trim() <> '' then begin
                if PropertyName <> '' then
                    Parents.Add(PropertyName);
                PropertyName := Part;
            end;
        if PropertyName = '' then
            PropertyName := DataExchColumnDef.Name.Trim();
    end;

    local procedure WriteFile(var DataExch: Record "Data Exch.")
    var
        DataExchDef: Record "Data Exch. Def";
        DataExchLineDef: Record "Data Exch. Line Def";
        Root: JsonObject;
        Problems: List of [Text];
        FileText: Text;
        FileOutStream: OutStream;
    begin
        DataExchDef.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchDef.SetLoadFields("File Type");
        DataExchDef.Get(DataExch."Data Exch. Def Code");
        Problems := FindProblems(DataExchDef, DataExch."Data Exch. Line Def Code");
        if Problems.Count() > 0 then
            Error(Problems.Get(1));

        DataExchLineDef.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchLineDef.SetLoadFields("Line Type");
        DataExchLineDef.SetRange("Data Exch. Def Code", DataExch."Data Exch. Def Code");
        DataExchLineDef.SetFilter(Code, '<>%1', DataExch."Data Exch. Line Def Code");
        if DataExchLineDef.FindSet() then
            repeat
                WriteFurtherLine(DataExch, DataExchLineDef, WritesList(DataExchLineDef, DataExch."Data Exch. Line Def Code"), Root);
            until DataExchLineDef.Next() = 0;
        WriteFields(DataExch, true, Root);

        Root.WriteTo(FileText);
        DataExch."File Content".CreateOutStream(FileOutStream, TextEncoding::UTF8);
        FileOutStream.WriteText(FileText);
        DataExch.Modify(true);
    end;

    local procedure WriteFurtherLine(var DataExch: Record "Data Exch."; DataExchLineDef: Record "Data Exch. Line Def"; IsList: Boolean; Root: JsonObject)
    var
        LineDataExch: Record "Data Exch.";
    begin
        MapFurtherLine(DataExch, DataExchLineDef, LineDataExch);
        WriteFields(LineDataExch, IsList, Root);
        LineDataExch.Delete(true);
    end;

    /// <summary>
    /// Maps a line definition that is not run in its own entry, as codeunit 1283 does. Shared with the CSV writer.
    /// The caller writes the fields of the entry and then deletes it with <c>Delete(true)</c>.
    /// </summary>
    /// <param name="DataExch">The entry of the export; gives the table filters.</param>
    /// <param name="DataExchLineDef">The line definition to map; it has a mapping.</param>
    /// <param name="LineDataExch">Returns the inserted entry with the mapped fields.</param>
    procedure MapFurtherLine(var DataExch: Record "Data Exch."; DataExchLineDef: Record "Data Exch. Line Def"; var LineDataExch: Record "Data Exch.")
    var
        DataExchMapping: Record "Data Exch. Mapping";
    begin
        DataExchMapping.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchMapping.SetLoadFields("Pre-Mapping Codeunit", "Mapping Codeunit", "Post-Mapping Codeunit");
        DataExchMapping.SetRange("Data Exch. Def Code", DataExchLineDef."Data Exch. Def Code");
        DataExchMapping.SetRange("Data Exch. Line Def Code", DataExchLineDef.Code);
        DataExchMapping.FindFirst();

        Clear(LineDataExch);
        LineDataExch.Init();
        LineDataExch."Data Exch. Def Code" := DataExchLineDef."Data Exch. Def Code";
        LineDataExch."Data Exch. Line Def Code" := DataExchLineDef.Code;
        CopyTableFilters(DataExch, DataExchMapping."Table ID", LineDataExch);
        LineDataExch.Insert(true);
        if DataExchMapping."Pre-Mapping Codeunit" > 0 then
            Codeunit.Run(DataExchMapping."Pre-Mapping Codeunit", LineDataExch);
        if DataExchMapping."Mapping Codeunit" > 0 then
            Codeunit.Run(DataExchMapping."Mapping Codeunit", LineDataExch)
        else
            Codeunit.Run(Codeunit::"Export Mapping", LineDataExch);
        if DataExchMapping."Post-Mapping Codeunit" > 0 then
            Codeunit.Run(DataExchMapping."Post-Mapping Codeunit", LineDataExch);
    end;

    // The filter of the table in table 1233 wins; a line on the table that is run takes the main selection.
    local procedure CopyTableFilters(var DataExch: Record "Data Exch."; TableId: Integer; var LineDataExch: Record "Data Exch.")
    var
        DataExchTableFilter: Record "Data Exch. Table Filter";
        MainMapping: Record "Data Exch. Mapping";
    begin
        DataExchTableFilter.SetAutoCalcFields("Table Filters");
        if DataExchTableFilter.Get(DataExch."Entry No.", TableId) then begin
            LineDataExch."Table Filters" := DataExchTableFilter."Table Filters";
            exit;
        end;
        MainMapping.ReadIsolation := IsolationLevel::ReadCommitted;
        MainMapping.SetRange("Data Exch. Def Code", DataExch."Data Exch. Def Code");
        MainMapping.SetRange("Data Exch. Line Def Code", DataExch."Data Exch. Line Def Code");
        MainMapping.SetRange("Table ID", TableId);
        if MainMapping.IsEmpty() then
            exit;
        DataExch.CalcFields("Table Filters");
        LineDataExch."Table Filters" := DataExch."Table Filters";
    end;

    local procedure WriteFields(DataExch: Record "Data Exch."; IsList: Boolean; Root: JsonObject)
    var
        TempDataExchColumnDef: Record "Data Exch. Column Def" temporary;
        DataExchField: Record "Data Exch. Field";
        Rows: JsonArray;
        Values: Dictionary of [Integer, Text];
        LineNo: Integer;
    begin
        LineNo := 0;
        ReadColumns(DataExch, TempDataExchColumnDef);
        if IsList then
            Rows := AddList(DataExch, TempDataExchColumnDef, Root);
        DataExchField.SetRange("Data Exch. No.", DataExch."Entry No.");
        if not IsList then
            DataExchField.SetRange("Line No.", 1);
        if DataExchField.FindSet() then
            repeat
                if IsList and (LineNo <> 0) and (DataExchField."Line No." <> LineNo) then begin
                    AddRow(TempDataExchColumnDef, Values, Rows);
                    Clear(Values);
                end;
                LineNo := DataExchField."Line No.";
                Values.Set(DataExchField."Column No.", DataExchField.GetValue());
            until DataExchField.Next() = 0;
        if not IsList then
            AddProperties(TempDataExchColumnDef, Values, Root)
        else
            if LineNo <> 0 then
                AddRow(TempDataExchColumnDef, Values, Rows);
    end;

    local procedure ReadColumns(DataExch: Record "Data Exch."; var TempDataExchColumnDef: Record "Data Exch. Column Def" temporary)
    var
        DataExchColumnDef: Record "Data Exch. Column Def";
    begin
        DataExchColumnDef.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchColumnDef.SetRange("Data Exch. Def Code", DataExch."Data Exch. Def Code");
        DataExchColumnDef.SetRange("Data Exch. Line Def Code", DataExch."Data Exch. Line Def Code");
        if DataExchColumnDef.FindSet() then
            repeat
                TempDataExchColumnDef := DataExchColumnDef;
                TempDataExchColumnDef.Insert(false);
            until DataExchColumnDef.Next() = 0;
    end;

    // The columns of a list share one parent path (FindProblems), so the first column names the list.
    local procedure AddList(DataExch: Record "Data Exch."; var TempDataExchColumnDef: Record "Data Exch. Column Def" temporary; Root: JsonObject): JsonArray
    var
        Parent: JsonObject;
        Rows: JsonArray;
        Token: JsonToken;
        Parents: List of [Text];
        ListName: Text;
        PropertyName: Text;
    begin
        ListName := DataExch."Data Exch. Line Def Code";
        if TempDataExchColumnDef.FindFirst() then
            SplitPath(TempDataExchColumnDef, Parents, PropertyName);
        if Parents.Count() > 0 then begin
            ListName := Parents.Get(Parents.Count());
            Parents.RemoveAt(Parents.Count());
        end;
        Parent := GetObject(Root, Parents);
        Parent.Add(ListName, Rows);
        Parent.Get(ListName, Token);
        exit(Token.AsArray());
    end;

    local procedure AddRow(var TempDataExchColumnDef: Record "Data Exch. Column Def" temporary; Values: Dictionary of [Integer, Text]; Rows: JsonArray)
    var
        Row: JsonObject;
        Parents: List of [Text];
        PropertyName: Text;
    begin
        if TempDataExchColumnDef.FindSet() then
            repeat
                SplitPath(TempDataExchColumnDef, Parents, PropertyName);
                AddValue(TempDataExchColumnDef, PropertyName, Values, Row);
            until TempDataExchColumnDef.Next() = 0;
        Rows.Add(Row);
    end;

    local procedure AddProperties(var TempDataExchColumnDef: Record "Data Exch. Column Def" temporary; Values: Dictionary of [Integer, Text]; Root: JsonObject)
    var
        Parents: List of [Text];
        PropertyName: Text;
    begin
        if TempDataExchColumnDef.FindSet() then
            repeat
                SplitPath(TempDataExchColumnDef, Parents, PropertyName);
                AddValue(TempDataExchColumnDef, PropertyName, Values, GetObject(Root, Parents));
            until TempDataExchColumnDef.Next() = 0;
    end;

    local procedure GetObject(Root: JsonObject; Names: List of [Text]) Target: JsonObject
    var
        Child: JsonObject;
        Token: JsonToken;
        ObjectName: Text;
    begin
        Target := Root;
        foreach ObjectName in Names do begin
            if not Target.Get(ObjectName, Token) then begin
                Clear(Child);
                Target.Add(ObjectName, Child);
                Target.Get(ObjectName, Token);
            end;
            Target := Token.AsObject();
        end;
    end;

    local procedure AddValue(DataExchColumnDef: Record "Data Exch. Column Def"; PropertyName: Text; Values: Dictionary of [Integer, Text]; Target: JsonObject)
    var
        NullValue: JsonValue;
        ValueText: Text;
        DecimalValue: Decimal;
        BooleanValue: Boolean;
        IsEmptyValue: Boolean;
    begin
        if Values.ContainsKey(DataExchColumnDef."Column No.") then
            ValueText := Values.Get(DataExchColumnDef."Column No.");
        // Business Central pads the Constant of a column with spaces to its Length.
        if DataExchColumnDef."Data Type" = DataExchColumnDef."Data Type"::Text then
            IsEmptyValue := ValueText = ''
        else
            IsEmptyValue := ValueText.Trim() = '';
        if IsEmptyValue and DataExchColumnDef."Export If Not Blank" then
            exit;
        if IsEmptyValue and (DataExchColumnDef."Data Type" <> DataExchColumnDef."Data Type"::Text) then begin
            NullValue.SetValueToNull();
            Target.Add(PropertyName, NullValue);
            exit;
        end;
        case DataExchColumnDef."Data Type" of
            DataExchColumnDef."Data Type"::Decimal:
                begin
                    if not Evaluate(DecimalValue, ValueText.Trim(), 9) then
                        RaiseUnreadable(DataExchColumnDef);
                    Target.Add(PropertyName, DecimalValue);
                end;
            DataExchColumnDef."Data Type"::Boolean:
                begin
                    if not Evaluate(BooleanValue, ValueText.Trim(), 9) then
                        RaiseUnreadable(DataExchColumnDef);
                    Target.Add(PropertyName, BooleanValue);
                end;
            else
                Target.Add(PropertyName, ValueText);
        end;
    end;

    // The value itself stays out of the error: it can be business data.
    local procedure RaiseUnreadable(DataExchColumnDef: Record "Data Exch. Column Def")
    var
        UnreadableErr: Label 'The value of column %2 (%3) of line definition %1 cannot be read as %4.', Comment = '%1 = line definition code, %2 = column no., %3 = column name, %4 = data type||is-IS=Ekki er hægt að lesa gildi dálks %2 (%3) í línuskilgreiningu %1 sem %4.';
    begin
        Error(UnreadableErr, DataExchColumnDef."Data Exch. Line Def Code", DataExchColumnDef."Column No.", DataExchColumnDef.Name, DataExchColumnDef."Data Type");
    end;
}
