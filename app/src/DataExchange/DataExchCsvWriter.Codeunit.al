namespace Origo.Bifrost.Attachments;

using System.IO;
using System.Text;
using System.Utilities;

/// <summary>
/// Writing codeunit for Generic Export definitions with File Type Variable Text: writes the mapped Data Exch.
/// fields as a CSV file in the File Encoding of the definition. Select it in "Reading/Writing Codeunit".
/// </summary>
/// <remarks>
/// The entry holds the mapped fields of the line definition that is run; the other line definitions are mapped
/// by codeunit 10035207. The rows come in this order: further Header lines, the line that is run, further
/// Detail lines and further Footer lines, by line definition code in each group. A further Header or Footer
/// line writes line 1 only.
/// </remarks>
codeunit 10035208 "DataExch Csv Writer ori"
{
    Access = Internal;
    TableNo = "Data Exch.";

    trigger OnRun()
    begin
        WriteFile(Rec);
    end;

    var
        FileBuilder: TextBuilder;
        CheckedLetters: Dictionary of [Char, Boolean];
        FileEncoding: TextEncoding;
        EncodingName: Text;
        ColumnSeparator: Text;
        RowSeparator: Text;
        ChecksLetters: Boolean;

    /// <summary>Finds everything in a definition that this writer cannot write as CSV. Reads only the definition.</summary>
    /// <param name="DataExchDef">The export definition.</param>
    /// <param name="RunLineCode">The line definition that is run; the others are written beside it.</param>
    /// <returns>One translated text per problem; empty when the definition can be written.</returns>
    procedure FindProblems(DataExchDef: Record "Data Exch. Def"; RunLineCode: Code[20]) Problems: List of [Text]
    var
        DataExchLineDef: Record "Data Exch. Line Def";
        JsonWriter: Codeunit "DataExch Json Writer ori";
        FileTypeErr: Label 'Data Exchange definition %1 has File Type %2, but writing codeunit 10035208 DataExch Csv Writer writes only File Type Variable Text.', Comment = '%1 = definition code, %2 = file type||is-IS=Skilgreining gagnaskipta %1 er með skráargerð (File Type) %2 en skriftarkóðaeining 10035208, DataExch Csv Writer, skrifar aðeins skráargerðina Variable Text.';
        NoSeparatorErr: Label 'Data Exchange definition %1 has no Column Separator.', Comment = '%1 = definition code||is-IS=Skilgreining gagnaskipta %1 hefur ekkert dálkaskiltákn (Column Separator).';
        NoCustomSeparatorErr: Label 'Data Exchange definition %1 has Column Separator Custom, but Custom Column Separator is blank.', Comment = '%1 = definition code||is-IS=Skilgreining gagnaskipta %1 er með dálkaskiltáknið (Column Separator) Custom en Custom Column Separator er autt.';
        BadSeparatorErr: Label 'The Custom Column Separator of Data Exchange definition %1 contains a double quote or a line break, so the CSV file could not be read.', Comment = '%1 = definition code||is-IS=Custom Column Separator í skilgreiningu gagnaskipta %1 inniheldur gæsalappir eða línuskil og því væri ekki hægt að lesa CSV-skrána.';
        NoLineMappingErr: Label 'Line definition %1 has no mapping to a table, so the CSV file cannot be written.', Comment = '%1 = line definition code||is-IS=Línuskilgreining %1 hefur enga vörpun á töflu og því er ekki hægt að skrifa CSV-skrána.';
    begin
        if DataExchDef."File Type" <> DataExchDef."File Type"::"Variable Text" then
            Problems.Add(StrSubstNo(FileTypeErr, DataExchDef.Code, DataExchDef."File Type"));
        case DataExchDef."Column Separator" of
            0: // the blank option has no name
                Problems.Add(StrSubstNo(NoSeparatorErr, DataExchDef.Code));
            DataExchDef."Column Separator"::Custom:
                if DataExchDef."Custom Column Separator" = '' then
                    Problems.Add(StrSubstNo(NoCustomSeparatorErr, DataExchDef.Code))
                else
                    if HasQuoteOrBreak(DataExchDef."Custom Column Separator") then
                        Problems.Add(StrSubstNo(BadSeparatorErr, DataExchDef.Code));
        end;
        DataExchLineDef.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchLineDef.SetLoadFields("Column Count");
        DataExchLineDef.SetRange("Data Exch. Def Code", DataExchDef.Code);
        if DataExchLineDef.FindSet() then
            repeat
                if DataExchLineDef.Code <> RunLineCode then
                    if not JsonWriter.HasMapping(DataExchLineDef) then
                        Problems.Add(StrSubstNo(NoLineMappingErr, DataExchLineDef.Code));
                CheckColumnCount(DataExchLineDef, Problems);
            until DataExchLineDef.Next() = 0;
    end;

    // The standard mapping makes fields for columns 1 to Column Count; another column would vanish or fail.
    local procedure CheckColumnCount(DataExchLineDef: Record "Data Exch. Line Def"; var Problems: List of [Text])
    var
        DataExchColumnDef: Record "Data Exch. Column Def";
        ColumnCountErr: Label 'Column %2 of line definition %1 is outside its Column Count %3, so it cannot be written to the CSV file.', Comment = '%1 = line definition code, %2 = column no., %3 = column count||is-IS=Dálkur %2 í línuskilgreiningu %1 er utan dálkafjöldans (Column Count) %3 og því er ekki hægt að skrifa hann í CSV-skrána.';
    begin
        DataExchColumnDef.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchColumnDef.SetLoadFields("Column No.");
        DataExchColumnDef.SetRange("Data Exch. Def Code", DataExchLineDef."Data Exch. Def Code");
        DataExchColumnDef.SetRange("Data Exch. Line Def Code", DataExchLineDef.Code);
        DataExchColumnDef.SetFilter("Column No.", '<%1|>%2', 1, DataExchLineDef."Column Count");
        if DataExchColumnDef.FindSet() then
            repeat
                Problems.Add(StrSubstNo(ColumnCountErr, DataExchLineDef.Code, DataExchColumnDef."Column No.", DataExchLineDef."Column Count"));
            until DataExchColumnDef.Next() = 0;
    end;

    local procedure HasQuoteOrBreak(Separator: Text): Boolean
    begin
        exit(Separator.Contains('"') or (DelChr(Separator, '=', LineBreak()) <> Separator));
    end;

    local procedure LineBreak() CrLf: Text[2]
    begin
        CrLf[1] := 13;
        CrLf[2] := 10;
    end;

    local procedure WriteFile(var DataExch: Record "Data Exch.")
    var
        DataExchDef: Record "Data Exch. Def";
        DataExchField: Record "Data Exch. Field";
        DataExchLineDef: Record "Data Exch. Line Def";
        Base64Convert: Codeunit "Base64 Convert";
        Problems: List of [Text];
        FileOutStream: OutStream;
    begin
        DataExchDef.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchDef.Get(DataExch."Data Exch. Def Code");
        Problems := FindProblems(DataExchDef, DataExch."Data Exch. Line Def Code");
        if Problems.Count() > 0 then
            Error(Problems.Get(1));
        ReadFormat(DataExchDef);

        WriteFurtherLines(DataExch, DataExchLineDef."Line Type"::Header);
        WriteRows(DataExch, false);
        WriteFurtherLines(DataExch, DataExchLineDef."Line Type"::Detail);
        WriteFurtherLines(DataExch, DataExchLineDef."Line Type"::Footer);

        if FileEncoding = TextEncoding::MSDos then begin
            DataExch."File Content".CreateOutStream(FileOutStream);
            Base64Convert.FromBase64(Base64Convert.ToBase64(FileBuilder.ToText(), TextEncoding::MSDos, 850), FileOutStream);
        end else begin
            DataExch."File Content".CreateOutStream(FileOutStream, FileEncoding);
            FileOutStream.WriteText(FileBuilder.ToText());
        end;
        DataExch.Modify(true);
        // As codeunit 1276 does: the mapped fields are working rows of the export.
        DataExchField.SetRange("Data Exch. No.", DataExch."Entry No.");
        DataExchField.DeleteAll(true);
    end;

    local procedure ReadFormat(DataExchDef: Record "Data Exch. Def")
    var
        SeparatorLetterErr: Label 'The Custom Column Separator of Data Exchange definition %1 contains a letter that File Encoding %2 cannot hold.', Comment = '%1 = definition code, %2 = file encoding||is-IS=Custom Column Separator í skilgreiningu gagnaskipta %1 inniheldur staf sem skráarkóðunin (File Encoding) %2 getur ekki geymt.';
    begin
        Clear(FileBuilder);
        Clear(CheckedLetters);
        ChecksLetters := false;
        case DataExchDef."File Encoding" of
            DataExchDef."File Encoding"::"UTF-8":
                FileEncoding := TextEncoding::UTF8;
            DataExchDef."File Encoding"::"UTF-16":
                FileEncoding := TextEncoding::UTF16;
            DataExchDef."File Encoding"::"MS-DOS":
                begin
                    FileEncoding := TextEncoding::MSDos;
                    ChecksLetters := true;
                end;
            else begin
                FileEncoding := TextEncoding::Windows;
                ChecksLetters := true;
            end;
        end;
        EncodingName := Format(DataExchDef."File Encoding");
        ColumnSeparator := DataExchDef.ColumnSeparatorChar();
        case DataExchDef."Line Separator" of
            DataExchDef."Line Separator"::CR:
                RowSeparator := CopyStr(LineBreak(), 1, 1);
            DataExchDef."Line Separator"::LF:
                RowSeparator := CopyStr(LineBreak(), 2, 1);
            else
                RowSeparator := LineBreak();
        end;
        if not EncodingHolds(ColumnSeparator) then
            Error(SeparatorLetterErr, DataExchDef.Code, EncodingName);
    end;

    local procedure WriteFurtherLines(var DataExch: Record "Data Exch."; LineType: Option)
    var
        DataExchLineDef: Record "Data Exch. Line Def";
        LineDataExch: Record "Data Exch.";
        JsonWriter: Codeunit "DataExch Json Writer ori";
    begin
        DataExchLineDef.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchLineDef.SetLoadFields("Line Type");
        DataExchLineDef.SetRange("Data Exch. Def Code", DataExch."Data Exch. Def Code");
        DataExchLineDef.SetFilter(Code, '<>%1', DataExch."Data Exch. Line Def Code");
        DataExchLineDef.SetRange("Line Type", LineType);
        if DataExchLineDef.FindSet() then
            repeat
                JsonWriter.MapFurtherLine(DataExch, DataExchLineDef, LineDataExch);
                WriteRows(LineDataExch, LineType <> DataExchLineDef."Line Type"::Detail);
                LineDataExch.Delete(true);
            until DataExchLineDef.Next() = 0;
    end;

    local procedure WriteRows(DataExch: Record "Data Exch."; FirstLineOnly: Boolean)
    var
        DataExchField: Record "Data Exch. Field";
        DataExchLineDef: Record "Data Exch. Line Def";
        Values: Dictionary of [Integer, Text];
        LineNo: Integer;
    begin
        DataExchLineDef.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchLineDef.SetLoadFields("Column Count");
        DataExchLineDef.Get(DataExch."Data Exch. Def Code", DataExch."Data Exch. Line Def Code");
        DataExchField.SetRange("Data Exch. No.", DataExch."Entry No.");
        if FirstLineOnly then
            DataExchField.SetRange("Line No.", 1);
        if not DataExchField.FindSet() then
            exit;
        LineNo := DataExchField."Line No.";
        repeat
            if DataExchField."Line No." <> LineNo then begin
                AddRow(DataExchLineDef, Values);
                Clear(Values);
                LineNo := DataExchField."Line No.";
            end;
            Values.Set(DataExchField."Column No.", DataExchField.GetValue());
        until DataExchField.Next() = 0;
        AddRow(DataExchLineDef, Values);
    end;

    // Every column keeps its place: a column without a value is an empty field.
    local procedure AddRow(DataExchLineDef: Record "Data Exch. Line Def"; Values: Dictionary of [Integer, Text])
    var
        ValueText: Text;
        ColumnNo: Integer;
    begin
        for ColumnNo := 1 to DataExchLineDef."Column Count" do begin
            ValueText := '';
            if Values.ContainsKey(ColumnNo) then
                ValueText := Values.Get(ColumnNo);
            if not EncodingHolds(ValueText) then
                RaiseLostLetter(DataExchLineDef, ColumnNo);
            if ColumnNo > 1 then
                FileBuilder.Append(ColumnSeparator);
            FileBuilder.Append('"');
            FileBuilder.Append(ValueText.Replace('"', '""'));
            FileBuilder.Append('"');
        end;
        FileBuilder.Append(RowSeparator);
    end;

    // MS-DOS and WINDOWS write a letter they do not have as another one, without an error.
    local procedure EncodingHolds(Content: Text): Boolean
    var
        Letter: Char;
        Index: Integer;
    begin
        if not ChecksLetters then
            exit(true);
        for Index := 1 to StrLen(Content) do begin
            Letter := Content[Index];
            if Letter > 127 then begin
                if not CheckedLetters.ContainsKey(Letter) then
                    CheckedLetters.Add(Letter, ReadsBack(Letter));
                if not CheckedLetters.Get(Letter) then
                    exit(false);
            end;
        end;
        exit(true);
    end;

    local procedure ReadsBack(Letter: Char): Boolean
    var
        TempBlob: Codeunit "Temp Blob";
        Base64Convert: Codeunit "Base64 Convert";
        LetterOutStream: OutStream;
        LetterInStream: InStream;
        Written: Text;
        Read: Text;
    begin
        Written := 'x' + Format(Letter) + 'x';
        if FileEncoding = TextEncoding::MSDos then
            exit(Base64Convert.FromBase64(Base64Convert.ToBase64(Written, TextEncoding::MSDos, 850), TextEncoding::MSDos, 850) = Written);
        TempBlob.CreateOutStream(LetterOutStream, FileEncoding);
        LetterOutStream.WriteText(Written);
        TempBlob.CreateInStream(LetterInStream, FileEncoding);
        LetterInStream.ReadText(Read);
        exit(Read = Written);
    end;

    // The value itself stays out of the error: it can be business data.
    local procedure RaiseLostLetter(DataExchLineDef: Record "Data Exch. Line Def"; ColumnNo: Integer)
    var
        DataExchColumnDef: Record "Data Exch. Column Def";
        LostLetterErr: Label 'The value of column %2 (%3) of line definition %1 contains a letter that File Encoding %4 cannot hold.', Comment = '%1 = line definition code, %2 = column no., %3 = column name, %4 = file encoding||is-IS=Gildi dálks %2 (%3) í línuskilgreiningu %1 inniheldur staf sem skráarkóðunin (File Encoding) %4 getur ekki geymt.';
    begin
        DataExchColumnDef.SetLoadFields(Name);
        if not DataExchColumnDef.Get(DataExchLineDef."Data Exch. Def Code", DataExchLineDef.Code, ColumnNo) then
            Clear(DataExchColumnDef);
        Error(LostLetterErr, DataExchLineDef.Code, ColumnNo, DataExchColumnDef.Name, EncodingName);
    end;
}
