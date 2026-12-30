namespace Origo.Bifrost.Attachments;

using Microsoft.EServices.EDocument;
using Origo.Bifrost;
using System.IO;
using System.Reflection;
using System.Utilities;

/// <summary>
/// The import engine behind <c>DataExchange.Import.Run</c>, <c>Storage.Upload.CommitToDataExchange</c>
/// and <c>DataExchange.Entry.Process</c>. It checks import definitions, inserts a <c>Data Exch.</c>
/// entry with the file content, runs the definition's reader so the <c>Data Exch. Field</c> rows are
/// parsed, and applies the definition's mappings. The import and the processing are separate steps,
/// so a caller can inspect the parsed fields before anything is written to business tables.
/// </summary>
/// <remarks>
/// The reader and the mapping codeunits run in the caller's transaction: an error from them rolls
/// back everything this engine wrote in that call, so a malformed file never leaves a half-parsed
/// entry behind. Only <see cref="ProcessIsolated"/> commits first, because a failed processing must
/// keep the imported entry for inspection.
/// </remarks>
codeunit 10035141 "DataExch Import Mgt ori"
{
    Access = Internal;

    var
        DefinitionNotFoundErr: Label 'Data Exchange definition %1 was not found.', Comment = '%1 = definition code||is-IS=Skilgreining gagnaskipta %1 fannst ekki.';
        ImportTypeErr: Label 'Data Exchange definition %1 is not an import definition. Only Generic Import and Payroll Import definitions can be imported.', Comment = '%1 = definition code||is-IS=Skilgreining gagnaskipta %1 er ekki innflutningsskilgreining. Aðeins er hægt að flytja inn með skilgreiningum fyrir almennan innflutning (Generic Import) og launainnflutning (Payroll Import).';
        BankStatementErr: Label 'Data Exchange definition %1 is a Bank Statement Import definition. Bank statements are imported into a bank account reconciliation, not into a generic entry.', Comment = '%1 = definition code||is-IS=Skilgreining gagnaskipta %1 er skilgreining fyrir innflutning bankayfirlita (Bank Statement Import). Bankayfirlit eru flutt inn í afstemmingu bankareiknings, ekki í almenna færslu.';
        BankStatementNextStepLbl: Label 'Load the bank statement file on the bank account reconciliation in the Web Client, or through a bank connection.', Comment = 'is-IS=Lestu bankayfirlitsskrána inn í afstemmingu bankareiknings í vefbiðlaranum eða í gegnum bankatengingu.';
        ImportDefinitionExpectedLbl: Label 'an existing Generic Import or Payroll Import definition', Comment = 'is-IS=fyrirliggjandi skilgreining fyrir almennan innflutning (Generic Import) eða launainnflutning (Payroll Import)';
        SelectImportDefinitionLbl: Label 'Call DataExchange.Definition.List with direction Import and use the exact code of a Generic Import or Payroll Import definition.', Comment = 'is-IS=Kallaðu á DataExchange.Definition.List með direction Import og notaðu nákvæman kóða skilgreiningar fyrir almennan innflutning (Generic Import) eða launainnflutning (Payroll Import).';
        NoReaderErr: Label 'Data Exchange definition %1 has neither a reading XMLport nor a reading codeunit, so a file cannot be read with it.', Comment = '%1 = definition code||is-IS=Skilgreining gagnaskipta %1 hefur hvorki XMLport né kóðaeiningu til lestrar og því er ekki hægt að lesa skrá með henni.';
        ReaderExpectedLbl: Label 'a definition with a Reading/Writing XMLport or Reading/Writing Codeunit', Comment = 'is-IS=skilgreining með XMLport eða kóðaeiningu til lestrar og skriftar';
        CompleteDefinitionLbl: Label 'Complete the definition, for example by installing it with DataExchange.Definition.Import, and retry.', Comment = 'is-IS=Ljúktu við skilgreininguna, til dæmis með því að setja hana upp með DataExchange.Definition.Import, og reyndu aftur.';
        InlineTooLargeErr: Label 'Parameter "%1" carries %2 bytes; inline content may be at most %3 bytes (1 MB).', Comment = '%1 = parameter, %2 = size in bytes, %3 = limit in bytes||is-IS=Færibreytan "%1" ber %2 bæti; innfellt innihald má mest vera %3 bæti (1 MB).';
        InlineLimitExpectedLbl: Label 'at most 1048576 bytes', Comment = 'is-IS=í mesta lagi 1048576 bæti';
        UseStorageSourceLbl: Label 'Put the file in storage with Storage.File.Create or a chunked upload, then send storageCode and path, or use Storage.Upload.CommitToDataExchange.', Comment = 'is-IS=Settu skrána í geymslu með Storage.File.Create eða upphleðslu í bútum og sendu svo storageCode og path, eða notaðu Storage.Upload.CommitToDataExchange.';
        NoMappingErr: Label 'Data Exchange definition %1 has no mapping for line definition %2.', Comment = '%1 = definition code, %2 = line definition code||is-IS=Skilgreining gagnaskipta %1 hefur enga vörpun fyrir línuskilgreiningu %2.';
        NoMappingsErr: Label 'Data Exchange definition %1 has no mappings, so the entry cannot be processed.', Comment = '%1 = definition code||is-IS=Skilgreining gagnaskipta %1 hefur engar varpanir og því er ekki hægt að vinna færsluna.';
        MappingExpectedLbl: Label 'a definition with a Data Exch. Mapping to a target table', Comment = 'is-IS=skilgreining með gagnaskiptavörpun í marktöflu';
        AddMappingLbl: Label 'Add a mapping to the definition, or call DataExchange.Definition.Get to see the line definitions that have one.', Comment = 'is-IS=Bættu vörpun við skilgreininguna eða kallaðu á DataExchange.Definition.Get til að sjá hvaða línuskilgreiningar hafa vörpun.';
        IntermediateErr: Label 'Data Exchange definition %1 maps to the intermediate table. Intermediate data is turned into documents only through an incoming document.', Comment = '%1 = definition code||is-IS=Skilgreining gagnaskipta %1 varpar í millitöfluna. Gögnum í millitöflu er aðeins breytt í skjöl í gegnum skjal í innleið.';
        IntermediateNextStepLbl: Label 'Wire the definition to a Data Exchange Type with DataExchange.Type.Set, then send the file with Storage.Upload.CommitToRecord (target IncomingDocument, dataExchangeType, process true).', Comment = 'is-IS=Tengdu skilgreininguna við gerð gagnaskipta með DataExchange.Type.Set og sendu svo skrána með Storage.Upload.CommitToRecord (target IncomingDocument, dataExchangeType, process true).';
        DirectMappingExpectedLbl: Label 'a definition that maps directly to a business table', Comment = 'is-IS=skilgreining sem varpar beint í viðskiptatöflu';
        TargetPermissionErr: Label 'You do not have permission to write table %1 (%2), which the mapping of definition %3 writes to.', Comment = '%1 = table id, %2 = table name, %3 = definition code||is-IS=Þú hefur ekki heimild til að skrifa í töflu %1 (%2) sem vörpun skilgreiningar %3 skrifar í.';
        TargetPermissionExpectedLbl: Label 'read and write permission on the target table', Comment = 'is-IS=les- og skrifheimild á marktöflunni';
        TargetPermissionNextStepLbl: Label 'Ask an administrator for permission on the target table, then process the entry again.', Comment = 'is-IS=Biddu kerfisstjóra um heimild á marktöflunni og vinndu svo færsluna aftur.';
        NoMappingCodeunitWarningLbl: Label 'The mapping of line definition %1 to table %2 has no mapping codeunit, so nothing is written for it.', Comment = '%1 = line definition code, %2 = table id||is-IS=Vörpun línuskilgreiningar %1 í töflu %2 hefur enga vörpunarkóðaeiningu og því er ekkert skrifað fyrir hana.';
        RecordIdsCappedWarningLbl: Label 'Table %1 received %2 new records; recordIds lists the first %3.', Comment = '%1 = table id, %2 = record count, %3 = cap||is-IS=Tafla %1 fékk %2 nýjar færslur; recordIds sýnir fyrstu %3.';
        ProcessFailedNextStepLbl: Label 'Read the parsed fields with DataExchange.Entry.Get, correct the file or the definition, and process the entry again with DataExchange.Entry.Process.', Comment = 'is-IS=Lestu þáttuðu reitina með DataExchange.Entry.Get, leiðréttu skrána eða skilgreininguna og vinndu færsluna aftur með DataExchange.Entry.Process.';

    /// <summary>Refuses isolated processing while the caller owns an uncommitted transaction, before import writes.</summary>
    /// <param name="Argument">The argument receiving an actionable refusal.</param>
    /// <param name="Process">Whether the caller requested processing.</param>
    /// <returns>True if processing would commit inside the caller transaction.</returns>
    procedure RefuseProcessWithOmitCommit(var Argument: Record "Message Argument ori"; Process: Boolean): Boolean
    var
        OmitCommitErr: Label 'Processing cannot run with Omit Commit because it commits the import transaction.', Comment = 'is-IS=Ekki er hægt að vinna gögn með Omit Commit því vinnslan staðfestir innflutningsfærsluna.';
        OmitCommitNextStepLbl: Label 'call Orchestrator.CopyMapping.Run or run without Omit Commit', Comment = 'is-IS=kallaðu á Orchestrator.CopyMapping.Run eða keyrðu án Omit Commit';
    begin
        if not (Process and Argument."Omit Commit") then
            exit(false);
        Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, OmitCommitErr, 'process', 'true', 'false', OmitCommitNextStepLbl);
        exit(true);
    end;

    /// <summary>Checks that a definition exists and can import a file, and collects every problem on the argument.</summary>
    /// <param name="Argument">The message argument that collects the problems.</param>
    /// <param name="DefCode">The definition code.</param>
    /// <param name="ParameterName">The request parameter that carried the code.</param>
    /// <returns>True when the definition is a usable import definition.</returns>
    procedure CheckImportDefinition(var Argument: Record "Message Argument ori"; DefCode: Code[20]; ParameterName: Text): Boolean
    begin
        exit(CheckSelectedImportDefinition(Argument, DefCode, ParameterName, DefCode));
    end;

    /// <summary>Checks the definition while retaining the actual value of the request parameter that selected it.</summary>
    /// <param name="Argument">The message argument that collects the refusal.</param>
    /// <param name="DefCode">The referenced definition code.</param>
    /// <param name="ParameterName">The request parameter, such as entryNo.</param>
    /// <param name="ReceivedValue">The value the caller supplied for that parameter.</param>
    /// <returns>True when the definition can import.</returns>
    internal procedure CheckSelectedImportDefinition(var Argument: Record "Message Argument ori"; DefCode: Code[20]; ParameterName: Text; ReceivedValue: Text): Boolean
    var
        DataExchDef: Record "Data Exch. Def";
    begin
        DataExchDef.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchDef.SetLoadFields(Code, Type);
        if not DataExchDef.Get(DefCode) then begin
            Argument.AddError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(DefinitionNotFoundErr, DefCode), ParameterName, ReceivedValue, ImportDefinitionExpectedLbl, SelectImportDefinitionLbl);
            exit(false);
        end;
        if DataExchDef.Type = DataExchDef.Type::"Bank Statement Import" then begin
            Argument.AddError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(BankStatementErr, DefCode), ParameterName, ReceivedValue, ImportDefinitionExpectedLbl, BankStatementNextStepLbl);
            exit(false);
        end;
        if not (DataExchDef.Type in [DataExchDef.Type::"Generic Import", DataExchDef.Type::"Payroll Import"]) then begin
            Argument.AddError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(ImportTypeErr, DefCode), ParameterName, ReceivedValue, ImportDefinitionExpectedLbl, SelectImportDefinitionLbl);
            exit(false);
        end;
        exit(true);
    end;

    /// <summary>Checks that an import definition has a reader; call it after the permission checks.</summary>
    /// <param name="Argument">The message argument that collects the problem.</param>
    /// <param name="DefCode">The definition code, already checked with <see cref="CheckImportDefinition"/>.</param>
    /// <param name="ParameterName">The request parameter that carried the code.</param>
    /// <returns>True when the definition can read a file.</returns>
    procedure CheckReader(var Argument: Record "Message Argument ori"; DefCode: Code[20]; ParameterName: Text): Boolean
    var
        DataExchDef: Record "Data Exch. Def";
    begin
        DataExchDef.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchDef.SetLoadFields(Code, "Reading/Writing XMLport", "Reading/Writing Codeunit");
        DataExchDef.Get(DefCode);
        if (DataExchDef."Reading/Writing XMLport" <> 0) or (DataExchDef."Reading/Writing Codeunit" <> 0) then
            exit(true);
        Argument.AddError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(NoReaderErr, DefCode), ParameterName, DefCode, ReaderExpectedLbl, CompleteDefinitionLbl);
        exit(false);
    end;

    /// <summary>The most bytes a request may carry inline or receive inline: 1 MB (decision D4).</summary>
    /// <returns>1,048,576.</returns>
    procedure MaxInlineBytes(): Integer
    begin
        exit(1048576);
    end;

    /// <summary>Adds <c>LimitExceeded</c> when inline content is larger than 1 MB.</summary>
    /// <param name="Argument">The message argument that collects the problem.</param>
    /// <param name="ParameterName">The parameter that carried the content.</param>
    /// <param name="ContentLength">The decoded content size in bytes.</param>
    /// <returns>True when the content fits.</returns>
    procedure CheckInlineSize(var Argument: Record "Message Argument ori"; ParameterName: Text; ContentLength: BigInteger): Boolean
    begin
        if ContentLength <= MaxInlineBytes() then
            exit(true);
        Argument.AddError("Bifrost Error Code ori"::LimitExceeded, StrSubstNo(InlineTooLargeErr, ParameterName, Format(ContentLength, 0, 9), Format(MaxInlineBytes(), 0, 9)),
            ParameterName, Format(ContentLength, 0, 9), InlineLimitExpectedLbl, UseStorageSourceLbl);
        exit(false);
    end;

    /// <summary>
    /// Inserts a <c>Data Exch.</c> entry with the file content, marks it as created by Bifröst and runs
    /// the definition's reader. A reader error is raised and rolls back the entry and every parsed field.
    /// </summary>
    /// <param name="DefCode">The import definition, already checked with <see cref="CheckImportDefinition"/>.</param>
    /// <param name="FileName">The file name stored on the entry.</param>
    /// <param name="TempBlob">The file content.</param>
    /// <param name="UploadId">The upload session the file came from, or a null GUID.</param>
    /// <param name="MessageTypeName">The message type that creates the entry.</param>
    /// <param name="StorageCode">The storage connection the file came from, or empty.</param>
    /// <param name="Path">The storage path the file came from, or empty.</param>
    /// <param name="DataExch">Returns the new entry.</param>
    procedure ImportFile(DefCode: Code[20]; FileName: Text; var TempBlob: Codeunit "Temp Blob"; UploadId: Guid; MessageTypeName: Text; StorageCode: Code[20]; Path: Text; var DataExch: Record "Data Exch.")
    var
        DataExchDef: Record "Data Exch. Def";
        DataExchLineDef: Record "Data Exch. Line Def";
        Content: InStream;
        EntryNo: Integer;
    begin
        DataExchDef.Get(DefCode);
        DataExchLineDef.SetLoadFields("Data Exch. Def Code", Code);
        DataExchLineDef.SetRange("Data Exch. Def Code", DefCode);
        if DataExchLineDef.FindFirst() then;

        DataExch.Init();
        DataExch."File Name" := CopyStr(FileName, 1, MaxStrLen(DataExch."File Name"));
        DataExch."Data Exch. Def Code" := DefCode;
        DataExch."Data Exch. Line Def Code" := DataExchLineDef.Code;
        DataExch.SetFileContentFromBlob(TempBlob);
        DataExch.Insert(true);
        EntryNo := DataExch."Entry No.";
        InsertLink(EntryNo, UploadId, MessageTypeName, StorageCode, Path);

        if GuiAllowed() then
            DataExch.ImportToDataExch(DataExchDef)
        else begin
            // The base wrapper opens a progress dialog unconditionally. Run the same reader without that UI.
            DataExch.SetRange("Entry No.", EntryNo);
            if DataExchDef."Reading/Writing Codeunit" <> 0 then
                Codeunit.Run(DataExchDef."Reading/Writing Codeunit", DataExch)
            else begin
                DataExch."File Content".CreateInStream(Content);
                Xmlport.Import(DataExchDef."Reading/Writing XMLport", Content, DataExch);
            end;
        end;
        DataExch.Reset();
        DataExch.Get(EntryNo);
    end;

    /// <summary>Checks the file format without writing an entry or running a definition codeunit.</summary>
    /// <param name="Argument">The request that receives a structured refusal.</param>
    /// <param name="DefCode">The checked import definition.</param>
    /// <param name="TempBlob">The decoded file, never included in a refusal.</param>
    /// <param name="ParameterName">contentBase64, stagingId, path or uploadId.</param>
    /// <param name="FileName">A file name, or empty to report only the byte count.</param>
    /// <returns>True when the file can have the definition's format.</returns>
    internal procedure CheckFileFormat(var Argument: Record "Message Argument ori"; DefCode: Code[20]; var TempBlob: Codeunit "Temp Blob"; ParameterName: Text; FileName: Text): Boolean
    var
        DataExchDef: Record "Data Exch. Def";
        Valid: Boolean;
        Expected: Text;
        FixedWidthLbl: Label 'fixed width text', Comment = 'is-IS=texti með fastri breidd';
    begin
        DataExchDef.Get(DefCode);
        case DataExchDef."File Type" of
            DataExchDef."File Type"::Xml:
                begin
                    Expected := 'XML';
                    Valid := TryReadXmlFile(TempBlob);
                end;
            DataExchDef."File Type"::Json:
                begin
                    Expected := 'JSON';
                    Valid := TryReadJsonFile(TempBlob);
                end;
            DataExchDef."File Type"::"Variable Text", DataExchDef."File Type"::"Fixed Text":
                begin
                    if DataExchDef."File Type" = DataExchDef."File Type"::"Variable Text" then
                        Expected := 'CSV'
                    else
                        Expected := FixedWidthLbl;
                    Valid := IsTextFile(TempBlob, DataExchDef."File Encoding" = DataExchDef."File Encoding"::"UTF-16");
                end;
            else
                exit(true);
        end;
        if Valid then
            exit(true);
        AddFileFormatError(Argument, ParameterName, FileName, TempBlob.Length(), Expected);
        exit(false);
    end;

    /// <summary>Refuses standard CSV uploads with no data rows before creating an entry.</summary>
    /// <param name="Argument">The request collecting a typed file refusal.</param>
    /// <param name="DefCode">The checked definition code.</param>
    /// <param name="TempBlob">Uploaded bytes, never written by this check.</param>
    /// <param name="FileName">Safe file metadata for the refusal.</param>
    internal procedure CheckUploadReadability(var Argument: Record "Message Argument ori"; DefCode: Code[20]; var TempBlob: Codeunit "Temp Blob"; FileName: Text)
    var
        Definition: Record "Data Exch. Def";
        HasDataLine: Boolean;
    begin
        Definition.ReadIsolation := IsolationLevel::ReadCommitted;
        Definition.Get(DefCode);
        if (Definition."Reading/Writing Codeunit" <> 0) or
           (Definition."Reading/Writing XMLport" <> Xmlport::"Data Exch. Import - CSV")
        then
            exit;
        if TryFindUploadDataLine(Definition, TempBlob, HasDataLine) then
            if HasDataLine then
                exit;
        AddFileFormatError(Argument, 'uploadId', FileName, TempBlob.Length(), 'CSV');
    end;

    [TryFunction]
    local procedure TryFindUploadDataLine(Definition: Record "Data Exch. Def"; var TempBlob: Codeunit "Temp Blob"; var HasDataLine: Boolean)
    var
        Content: InStream;
        Line: Text;
        LineNo: Integer;
        Encoding: TextEncoding;
    begin
        case Definition."File Encoding" of
            Definition."File Encoding"::"UTF-8":
                Encoding := TextEncoding::UTF8;
            Definition."File Encoding"::"UTF-16":
                Encoding := TextEncoding::UTF16;
            Definition."File Encoding"::"MS-DOS":
                Encoding := TextEncoding::MSDos;
            else
                Encoding := TextEncoding::Windows;
        end;
        TempBlob.CreateInStream(Content, Encoding);
        while not Content.EOS() do begin
            Content.ReadText(Line);
            LineNo += 1;
            if (LineNo > Definition."Header Lines") and (Line.Trim() <> '') then
                if not (((Definition."Header Tag" <> '') and Line.StartsWith(Definition."Header Tag")) or
                        ((Definition."Footer Tag" <> '') and Line.StartsWith(Definition."Footer Tag")))
                then begin
                    HasDataLine := true;
                    exit;
                end;
        end;
    end;

    /// <summary>Adds a localized format refusal with file metadata only.</summary>
    /// <param name="Argument">The request that collects the error.</param>
    /// <param name="ParameterName">The source parameter.</param>
    /// <param name="FileName">A file name, or empty.</param>
    /// <param name="Length">The file size in bytes.</param>
    /// <param name="Expected">The definition file type.</param>
    internal procedure AddFileFormatError(var Argument: Record "Message Argument ori"; ParameterName: Text; FileName: Text; Length: Integer; Expected: Text)
    var
        Received: Text;
        InvalidFileErr: Label 'The file cannot be read as %1.', Comment = '%1 = expected file type||is-IS=Ekki er hægt að lesa skrána sem %1.';
        FileSizeLbl: Label '%1 bytes', Comment = '%1 = file size||is-IS=%1 bæti';
        CorrectFileLbl: Label 'Supply a file in the format required by the definition and retry. Use DataExchange.Definition.Get to inspect the definition.', Comment = 'is-IS=Sendu skrá á því sniði sem skilgreiningin krefst og reyndu aftur. Notaðu DataExchange.Definition.Get til að skoða skilgreininguna.';
    begin
        Received := FileName;
        if Received = '' then
            Received := StrSubstNo(FileSizeLbl, Format(Length, 0, 9));
        Argument.AddError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(InvalidFileErr, Expected), ParameterName, Received, Expected, CorrectFileLbl);
    end;

    /// <summary>Answers a non-format storage read failure without misclassifying it as invalid content.</summary>
    /// <param name="Argument">The request that receives the refusal.</param>
    /// <param name="Path">The requested storage path.</param>
    internal procedure RespondFileReadError(var Argument: Record "Message Argument ori"; Path: Text)
    var
        ReadFailedErr: Label 'Business Central could not read the file from storage.', Comment = 'is-IS=Business Central gat ekki lesið skrána úr geymslu.';
        ReadExpectedLbl: Label 'a readable file at the storage path', Comment = 'is-IS=lesanleg skrá á geymsluslóðinni';
        ReadNextStepLbl: Label 'Check the path, storage connection and read permissions, then retry.', Comment = 'is-IS=Athugaðu slóðina, geymslutenginguna og lesheimildir og reyndu aftur.';
    begin
        Argument.RespondWithError("Bifrost Error Code ori"::BusinessCentralError, ReadFailedErr, 'path', Path, ReadExpectedLbl, ReadNextStepLbl);
    end;

    [TryFunction]
    local procedure TryReadXmlFile(var TempBlob: Codeunit "Temp Blob")
    var
        Content: InStream;
        Document: XmlDocument;
    begin
        TempBlob.CreateInStream(Content);
        XmlDocument.ReadFrom(Content, Document);
    end;

    [TryFunction]
    local procedure TryReadJsonFile(var TempBlob: Codeunit "Temp Blob")
    var
        Content: InStream;
        Document: JsonToken;
    begin
        TempBlob.CreateInStream(Content, TextEncoding::UTF8);
        Document.ReadFrom(Content);
    end;

    local procedure IsTextFile(var TempBlob: Codeunit "Temp Blob"; Unicode: Boolean): Boolean
    var
        Content: InStream;
        FirstByte: Byte;
        SecondByte: Byte;
        Character: Integer;
        BigEndian: Boolean;
        FirstCharacter: Boolean;
    begin
        if not TempBlob.HasValue() then
            exit(false);
        TempBlob.CreateInStream(Content);
        FirstCharacter := true;
        while not Content.EOS() do begin
            Content.Read(FirstByte);
            Character := FirstByte;
            if Unicode then begin
                if Content.EOS() then
                    exit(false);
                Content.Read(SecondByte);
                if FirstCharacter then
                    BigEndian := (FirstByte = 254) and (SecondByte = 255);
                if BigEndian then
                    Character := FirstByte * 256 + SecondByte
                else
                    Character := FirstByte + SecondByte * 256;
            end;
            // NUL and binary control bytes are not text. Preserve tabs, line endings and UTF-16.
            if (Character < 32) and not (Character in [9, 10, 13]) then
                exit(false);
            FirstCharacter := false;
        end;
        exit(true);
    end;

    /// <summary>Marks an entry as created by a Bifröst message type, so the retention policy covers it.</summary>
    /// <param name="EntryNo">The Data Exch. entry number.</param>
    /// <param name="UploadId">The upload session the file came from, or a null GUID.</param>
    /// <param name="MessageTypeName">The message type that created the entry.</param>
    /// <param name="StorageCode">The storage connection of the file, or empty.</param>
    /// <param name="Path">The storage path of the file, or empty.</param>
    procedure InsertLink(EntryNo: Integer; UploadId: Guid; MessageTypeName: Text; StorageCode: Code[20]; Path: Text)
    var
        EntryLink: Record "DataExch Entry Link ori";
    begin
        EntryLink.Init();
        EntryLink."Entry No." := EntryNo;
        EntryLink."Upload Id" := UploadId;
        EntryLink."Message Type" := CopyStr(MessageTypeName, 1, MaxStrLen(EntryLink."Message Type"));
        EntryLink."Storage Code" := StorageCode;
        EntryLink.Path := CopyStr(Path, 1, MaxStrLen(EntryLink.Path));
        EntryLink.Insert(true);
    end;

    /// <summary>Adds the import result of an entry to a response object.</summary>
    /// <param name="DataExch">The imported entry.</param>
    /// <param name="Result">The response object that receives entryNo, dataExchDefCode, fileName, lineCount and fieldCount.</param>
    procedure AddImportResult(DataExch: Record "Data Exch."; var Result: JsonObject)
    begin
        Result.Add('entryNo', DataExch."Entry No.");
        Result.Add('dataExchDefCode', DataExch."Data Exch. Def Code");
        Result.Add('fileName', DataExch."File Name");
        Result.Add('lineCount', LineCount(DataExch."Entry No."));
        Result.Add('fieldCount', FieldCount(DataExch."Entry No."));
    end;

    /// <summary>Counts the distinct parsed lines of an entry.</summary>
    /// <param name="EntryNo">The entry number.</param>
    /// <returns>The number of distinct line numbers.</returns>
    procedure LineCount(EntryNo: Integer) Lines: Integer
    var
        DataExchField: Record "Data Exch. Field";
        LastLineDef: Code[20];
        LastLineNo: Integer;
    begin
        DataExchField.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchField.SetLoadFields("Data Exch. No.", "Line No.", "Data Exch. Line Def Code");
        DataExchField.SetRange("Data Exch. No.", EntryNo);
        LastLineNo := -1;
        LastLineDef := '';
        if DataExchField.FindSet() then
            repeat
                if (DataExchField."Line No." <> LastLineNo) or (DataExchField."Data Exch. Line Def Code" <> LastLineDef) then begin
                    Lines += 1;
                    LastLineNo := DataExchField."Line No.";
                    LastLineDef := DataExchField."Data Exch. Line Def Code";
                end;
            until DataExchField.Next() = 0;
    end;

    /// <summary>Counts the parsed fields of an entry.</summary>
    /// <param name="EntryNo">The entry number.</param>
    /// <returns>The number of Data Exch. Field rows.</returns>
    procedure FieldCount(EntryNo: Integer): Integer
    var
        DataExchField: Record "Data Exch. Field";
    begin
        DataExchField.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchField.SetRange("Data Exch. No.", EntryNo);
        exit(DataExchField.Count());
    end;

    /// <summary>
    /// Finds why an entry cannot be processed: no mapping, an intermediate-table mapping (the incoming
    /// document path) or a target table the caller cannot write. Nothing is changed.
    /// </summary>
    /// <param name="DataExch">The entry.</param>
    /// <param name="LineDefCode">An optional line definition to process alone.</param>
    /// <param name="ErrorCode">Returns the error code of the blocker.</param>
    /// <param name="ErrorText">Returns the error text.</param>
    /// <param name="Expected">Returns what was expected.</param>
    /// <param name="NextStep">Returns the next step.</param>
    /// <returns>True when a blocker was found.</returns>
    procedure FindProcessBlocker(DataExch: Record "Data Exch."; LineDefCode: Code[20]; var ErrorCode: Enum "Bifrost Error Code ori"; var ErrorText: Text; var Expected: Text; var NextStep: Text): Boolean
    var
        DataExchMapping: Record "Data Exch. Mapping";
        DataExchDef: Record "Data Exch. Def";
        TargetMetadata: Record AllObjWithCaption;
        TargetRef: RecordRef;
        RelatedRecordId: RecordId;
        RelatedContextErr: Label 'This mapping requires the related Usage Data Import record; the entry has no related record.', Comment = 'is-IS=Þessi vörpun krefst tengdrar færslu fyrir innflutning notkunargagna; færslan hefur enga tengda færslu.';
        RelatedContextExpectedLbl: Label 'a Data Exchange entry created by the Usage Data Import page with its related import record', Comment = 'is-IS=gagnaskiptafærsla búin til á síðu fyrir innflutning notkunargagna með tengdri innflutningsfærslu';
        RelatedContextNextLbl: Label 'Run this definition from the Usage Data Import page in Subscription Billing, which supplies the related import record.', Comment = 'is-IS=Keyrðu þessa skilgreiningu á síðu fyrir innflutning notkunargagna í áskriftarinnheimtu, sem gefur tengda innflutningsfærslu.';
        BadMappingErr: Label 'Definition %1, line %2, mapping to table %3 with codeunit %4 cannot be processed: %5', Comment = '%1 = definition, %2 = line, %3 = table id, %4 = codeunit id, %5 = reason||is-IS=Ekki er hægt að vinna skilgreiningu %1, línu %2, vörpun í töflu %3 með kóðaeiningu %4: %5';
    begin
        DataExchDef.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchDef.SetLoadFields(Code, "Data Handling Codeunit");
        if not DataExchDef.Get(DataExch."Data Exch. Def Code") then begin
            ErrorCode := "Bifrost Error Code ori"::RecordNotFound;
            ErrorText := StrSubstNo(DefinitionNotFoundErr, DataExch."Data Exch. Def Code");
            Expected := ImportDefinitionExpectedLbl;
            NextStep := SelectImportDefinitionLbl;
            exit(true);
        end;
        if FindCodeunitBlocker(DataExchDef."Data Handling Codeunit", ErrorCode, ErrorText, Expected, NextStep) then
            exit(true);
        DataExchMapping.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchMapping.SetLoadFields("Data Exch. Def Code", "Data Exch. Line Def Code", "Table ID", "Use as Intermediate Table", "Pre-Mapping Codeunit", "Mapping Codeunit", "Post-Mapping Codeunit");
        DataExchMapping.SetRange("Data Exch. Def Code", DataExch."Data Exch. Def Code");
        if LineDefCode <> '' then
            DataExchMapping.SetRange("Data Exch. Line Def Code", LineDefCode);
        if DataExchMapping.IsEmpty() then begin
            ErrorCode := "Bifrost Error Code ori"::PreconditionFailed;
            if LineDefCode <> '' then
                ErrorText := StrSubstNo(NoMappingErr, DataExch."Data Exch. Def Code", LineDefCode)
            else
                ErrorText := StrSubstNo(NoMappingsErr, DataExch."Data Exch. Def Code");
            Expected := MappingExpectedLbl;
            NextStep := AddMappingLbl;
            exit(true);
        end;
        DataExchMapping.FindSet();
        repeat
            // BC's Generic Import Mappings (8030) opens Related Record as Usage Data Import before mapping table8018.
            // Generic inline entries have no such page-owned context; refuse before its RecordRef.Get opens table0.
            RelatedRecordId := DataExch."Related Record";
            if (DataExchMapping."Table ID" = 8018) and (DataExchMapping."Mapping Codeunit" = 8030) and (RelatedRecordId.TableNo() = 0) then begin
                ErrorCode := "Bifrost Error Code ori"::PreconditionFailed;
                ErrorText := StrSubstNo(BadMappingErr, DataExchMapping."Data Exch. Def Code", DataExchMapping."Data Exch. Line Def Code", DataExchMapping."Table ID", DataExchMapping."Mapping Codeunit", RelatedContextErr);
                Expected := RelatedContextExpectedLbl;
                NextStep := RelatedContextNextLbl;
                exit(true);
            end;
            if DataExchMapping."Use as Intermediate Table" then begin
                ErrorCode := "Bifrost Error Code ori"::PreconditionFailed;
                ErrorText := StrSubstNo(IntermediateErr, DataExch."Data Exch. Def Code");
                Expected := DirectMappingExpectedLbl;
                NextStep := IntermediateNextStepLbl;
                exit(true);
            end;
            if FindCodeunitBlocker(DataExchMapping."Pre-Mapping Codeunit", ErrorCode, ErrorText, Expected, NextStep) or
               FindCodeunitBlocker(DataExchMapping."Mapping Codeunit", ErrorCode, ErrorText, Expected, NextStep) or
               FindCodeunitBlocker(DataExchMapping."Post-Mapping Codeunit", ErrorCode, ErrorText, Expected, NextStep)
            then begin
                ErrorText := StrSubstNo(BadMappingErr, DataExchMapping."Data Exch. Def Code", DataExchMapping."Data Exch. Line Def Code", DataExchMapping."Table ID", DataExchMapping."Mapping Codeunit", ErrorText);
                exit(true);
            end;
            if not TargetMetadata.Get(TargetMetadata."Object Type"::Table, DataExchMapping."Table ID") then begin
                ErrorCode := "Bifrost Error Code ori"::PreconditionFailed;
                ErrorText := StrSubstNo(BadMappingErr, DataExchMapping."Data Exch. Def Code", DataExchMapping."Data Exch. Line Def Code", DataExchMapping."Table ID", DataExchMapping."Mapping Codeunit", MappingExpectedLbl);
                Expected := MappingExpectedLbl;
                NextStep := AddMappingLbl;
                exit(true);
            end;
            TargetRef.Open(DataExchMapping."Table ID");
            if not (TargetRef.ReadPermission() and TargetRef.WritePermission()) then begin
                ErrorCode := "Bifrost Error Code ori"::PermissionDenied;
                ErrorText := StrSubstNo(TargetPermissionErr, DataExchMapping."Table ID", TargetRef.Name(), DataExch."Data Exch. Def Code");
                Expected := TargetPermissionExpectedLbl;
                NextStep := TargetPermissionNextStepLbl;
                TargetRef.Close();
                exit(true);
            end;
            TargetRef.Close();
        until DataExchMapping.Next() = 0;
        exit(false);
    end;

    local procedure FindCodeunitBlocker(CodeunitId: Integer; var ErrorCode: Enum "Bifrost Error Code ori"; var ErrorText: Text; var Expected: Text; var NextStep: Text): Boolean
    var
        CodeunitMetadata: Record "CodeUnit Metadata";
        IncompatibleErr: Label 'Codeunit %1 cannot process a Data Exchange entry. Nothing was changed.', Comment = '%1 = codeunit id||is-IS=Kóðaeining %1 getur ekki unnið gagnaskiptafærslu. Engu var breytt.';
        ExpectedLbl: Label 'a codeunit that accepts Data Exch. (table 1220) or has no table requirement', Comment = 'is-IS=kóðaeining sem tekur við Data Exch. (tafla 1220) eða krefst engrar töflu';
        NextStepLbl: Label 'Use the Business Central page for this import, such as the payroll journal, or choose a mapping that accepts Data Exchange entries.', Comment = 'is-IS=Notaðu Business Central síðuna fyrir þennan innflutning, svo sem launabókina, eða veldu vörpun sem tekur við gagnaskiptafærslum.';
    begin
        if CodeunitId = 0 then
            exit(false);
        if CodeunitMetadata.Get(CodeunitId) then
            if CodeunitMetadata.TableNo in [0, Database::"Data Exch."] then
                exit(false);
        ErrorCode := "Bifrost Error Code ori"::PreconditionFailed;
        ErrorText := StrSubstNo(IncompatibleErr, CodeunitId);
        Expected := ExpectedLbl;
        NextStep := NextStepLbl;
        exit(true);
    end;

    /// <summary>
    /// Applies the mappings of the entry's definition, as the base application's Process Data Exch.
    /// step does. Each mapping receives its declared line definition; an optional line limits the mappings.
    /// Errors are raised.
    /// </summary>
    /// <param name="DataExch">The entry.</param>
    /// <param name="LineDefCode">An optional line definition to process alone.</param>
    procedure RunMappings(var DataExch: Record "Data Exch."; LineDefCode: Code[20])
    var
        DataExchDef: Record "Data Exch. Def";
        DataExchMapping: Record "Data Exch. Mapping";
    begin
        DataExchDef.Get(DataExch."Data Exch. Def Code");
        if DataExchDef."Data Handling Codeunit" <> 0 then
            Codeunit.Run(DataExchDef."Data Handling Codeunit", DataExch);
        DataExchMapping.SetRange("Data Exch. Def Code", DataExch."Data Exch. Def Code");
        if LineDefCode <> '' then
            DataExchMapping.SetRange("Data Exch. Line Def Code", LineDefCode);
        if not DataExchMapping.FindSet() then
            exit;
        repeat
            DataExch."Data Exch. Line Def Code" := DataExchMapping."Data Exch. Line Def Code";
            if DataExchMapping."Pre-Mapping Codeunit" <> 0 then
                Codeunit.Run(DataExchMapping."Pre-Mapping Codeunit", DataExch);
            if DataExchMapping."Mapping Codeunit" <> 0 then
                Codeunit.Run(DataExchMapping."Mapping Codeunit", DataExch);
            if DataExchMapping."Post-Mapping Codeunit" <> 0 then
                Codeunit.Run(DataExchMapping."Post-Mapping Codeunit", DataExch);
        until DataExchMapping.Next() = 0;
    end;

    /// <summary>Records the row count of every target table of the definition before processing.</summary>
    /// <param name="DataExch">The entry.</param>
    /// <param name="LineDefCode">An optional line definition to process alone.</param>
    /// <param name="Counts">Returns table id to row count.</param>
    /// <param name="StartTime">Returns the moment the snapshot was taken.</param>
    procedure SnapshotTargets(DataExch: Record "Data Exch."; LineDefCode: Code[20]; var Counts: Dictionary of [Integer, Integer]; var StartTime: DateTime)
    var
        DataExchMapping: Record "Data Exch. Mapping";
        TargetRef: RecordRef;
    begin
        Clear(Counts);
        DataExchMapping.SetLoadFields("Data Exch. Def Code", "Data Exch. Line Def Code", "Table ID");
        DataExchMapping.SetRange("Data Exch. Def Code", DataExch."Data Exch. Def Code");
        if LineDefCode <> '' then
            DataExchMapping.SetRange("Data Exch. Line Def Code", LineDefCode);
        if DataExchMapping.FindSet() then
            repeat
                if not Counts.ContainsKey(DataExchMapping."Table ID") then begin
                    TargetRef.Open(DataExchMapping."Table ID");
                    TargetRef.ReadIsolation := IsolationLevel::ReadCommitted;
                    Counts.Add(DataExchMapping."Table ID", TargetRef.Count());
                    TargetRef.Close();
                end;
            until DataExchMapping.Next() = 0;
        StartTime := CurrentDateTime();
    end;

    /// <summary>Builds the processing result from the snapshot taken before the mappings ran.</summary>
    /// <param name="DataExch">The processed entry.</param>
    /// <param name="LineDefCode">The line definition that was processed alone, or empty.</param>
    /// <param name="Counts">The row counts taken before processing.</param>
    /// <param name="StartTime">The moment the snapshot was taken.</param>
    /// <param name="Processed">Whether the mappings ran without an error.</param>
    /// <param name="Result">Returns processed, targets and warnings.</param>
    procedure BuildProcessResult(DataExch: Record "Data Exch."; LineDefCode: Code[20]; Counts: Dictionary of [Integer, Integer]; StartTime: DateTime; Processed: Boolean; var Result: JsonObject)
    var
        DataExchMapping: Record "Data Exch. Mapping";
        Targets: JsonArray;
        Warnings: JsonArray;
        TableId: Integer;
    begin
        DataExchMapping.SetLoadFields("Data Exch. Def Code", "Data Exch. Line Def Code", "Table ID", "Mapping Codeunit", "Pre-Mapping Codeunit", "Post-Mapping Codeunit");
        DataExchMapping.SetRange("Data Exch. Def Code", DataExch."Data Exch. Def Code");
        if LineDefCode <> '' then
            DataExchMapping.SetRange("Data Exch. Line Def Code", LineDefCode);
        if DataExchMapping.FindSet() then
            repeat
                if (DataExchMapping."Mapping Codeunit" = 0) and (DataExchMapping."Pre-Mapping Codeunit" = 0) and (DataExchMapping."Post-Mapping Codeunit" = 0) then
                    Warnings.Add(ProcessWarning('NoMappingCodeunit', StrSubstNo(NoMappingCodeunitWarningLbl, DataExchMapping."Data Exch. Line Def Code", DataExchMapping."Table ID")));
            until DataExchMapping.Next() = 0;
        if Processed then
            foreach TableId in Counts.Keys() do
                Targets.Add(TargetToJson(TableId, Counts.Get(TableId), StartTime, Warnings));
        Result.Add('processed', Processed);
        Result.Add('targets', Targets);
        Result.Add('warnings', Warnings);
    end;

    /// <summary>
    /// Commits the imported entry, then applies the mappings in an isolated codeunit run. A failure
    /// rolls back only the processing and is reported in <c>errors[]</c>; the entry stays for inspection.
    /// </summary>
    /// <param name="EntryNo">The imported entry.</param>
    /// <param name="Result">Returns processed, targets, warnings and errors.</param>
    /// <returns>True when the mappings ran without an error.</returns>
    procedure ProcessIsolated(EntryNo: Integer; var Result: JsonObject): Boolean
    var
        DataExch: Record "Data Exch.";
        Worker: Codeunit "DataExch Process Worker ori";
        Counts: Dictionary of [Integer, Integer];
        Errors: JsonArray;
        ErrorEntry: JsonObject;
        ErrorCode: Enum "Bifrost Error Code ori";
        ErrorText: Text;
        SafeError: Text;
        MappingFailedLbl: Label 'The mapping of definition %1 failed for entry %2. Error code: %3', Comment = '%1 = definition, %2 = entry number, %3 = error code||is-IS=Vörpun skilgreiningar %1 mistókst fyrir færslu %2. Villukóði: %3';
        Expected: Text;
        NextStep: Text;
        StartTime: DateTime;
        Processed: Boolean;
    begin
        DataExch.Get(EntryNo);
        if FindProcessBlocker(DataExch, '', ErrorCode, ErrorText, Expected, NextStep) then begin
            AddErrorEntry(Errors, ErrorCode, ErrorText, NextStep);
            BuildProcessResult(DataExch, '', Counts, 0DT, false, Result);
            Result.Add('errors', Errors);
            EventReporter.ImportFinished(DataExch, 'Failed', ErrorText);
            exit(false);
        end;
        // The import is kept when the processing fails (D3/D5), so it is committed before the isolated run.
        Commit();
        SnapshotTargets(DataExch, '', Counts, StartTime);
        Worker.SetLineDef('');
        ClearLastError();
        Processed := Worker.Run(DataExch);
        if not Processed then
            // The error text can hold values from the file, so the event gets only the code. Read it before any other call.
            SafeError := StrSubstNo(MappingFailedLbl, DataExch."Data Exch. Def Code", EntryNo, GetLastErrorCode());
        if Processed then
            MarkProcessed(EntryNo)
        else begin
            ErrorEntry.Add('code', 'BusinessCentralError');
            ErrorEntry.Add('error', GetLastErrorText());
            ErrorEntry.Add('nextStep', ProcessFailedNextStepLbl);
            Errors.Add(ErrorEntry);
        end;
        DataExch.Get(EntryNo);
        BuildProcessResult(DataExch, '', Counts, StartTime, Processed, Result);
        Result.Add('errors', Errors);
        if Processed then
            EventReporter.ImportFinished(DataExch, 'Processed', '')
        else
            EventReporter.ImportFinished(DataExch, 'Failed', SafeError);
        exit(Processed);
    end;

    /// <summary>Marks a Bifröst entry as processed.</summary>
    /// <param name="EntryNo">The entry number.</param>
    procedure MarkProcessed(EntryNo: Integer)
    var
        EntryLink: Record "DataExch Entry Link ori";
    begin
        if not EntryLink.Get(EntryNo) then
            exit;
        EntryLink.Processed := true;
        EntryLink.Modify(true);
    end;

    /// <summary>
    /// Lists the mapped line definitions (at least one Data Exch. Mapping) that are not recorded as
    /// completed for the entry. The mappings are read as they are now.
    /// </summary>
    /// <param name="EntryNo">The entry number.</param>
    /// <param name="DefCode">The definition of the entry.</param>
    /// <param name="Remaining">Returns the line definition codes still to process, each once.</param>
    /// <returns>True when at least one line definition is recorded as completed.</returns>
    procedure FindRemainingLines(EntryNo: Integer; DefCode: Code[20]; var Remaining: List of [Code[20]]) AnyCompleted: Boolean
    var
        EntryLine: Record "DataExch Entry Line ori";
        DataExchMapping: Record "Data Exch. Mapping";
    begin
        Clear(Remaining);
        EntryLine.ReadIsolation := IsolationLevel::ReadCommitted;
        EntryLine.SetRange("Entry No.", EntryNo);
        AnyCompleted := not EntryLine.IsEmpty();
        DataExchMapping.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchMapping.SetLoadFields("Data Exch. Line Def Code");
        DataExchMapping.SetRange("Data Exch. Def Code", DefCode);
        if DataExchMapping.FindSet() then
            repeat
                if not Remaining.Contains(DataExchMapping."Data Exch. Line Def Code") then
                    if not IsLineCompleted(EntryNo, DataExchMapping."Data Exch. Line Def Code") then
                        Remaining.Add(DataExchMapping."Data Exch. Line Def Code");
            until DataExchMapping.Next() = 0;
    end;

    /// <summary>Tells whether a line definition is recorded as completed for the entry.</summary>
    /// <param name="EntryNo">The entry number.</param>
    /// <param name="LineDefCode">The line definition code.</param>
    /// <returns>True when the line was completed.</returns>
    procedure IsLineCompleted(EntryNo: Integer; LineDefCode: Code[20]): Boolean
    var
        EntryLine: Record "DataExch Entry Line ori";
    begin
        EntryLine.ReadIsolation := IsolationLevel::ReadCommitted;
        EntryLine.SetRange("Entry No.", EntryNo);
        EntryLine.SetRange("Line Def Code", LineDefCode);
        exit(not EntryLine.IsEmpty());
    end;

    /// <summary>Records a line definition as completed; an error later in the transaction rolls it back.</summary>
    /// <param name="EntryNo">The entry number.</param>
    /// <param name="LineDefCode">The line definition code.</param>
    procedure RecordCompletedLine(EntryNo: Integer; LineDefCode: Code[20])
    var
        EntryLine: Record "DataExch Entry Line ori";
    begin
        EntryLine.Init();
        EntryLine."Entry No." := EntryNo;
        EntryLine."Line Def Code" := LineDefCode;
        EntryLine.Insert(true);
    end;

    /// <summary>
    /// Owner rule of the DataExchange.Entry.* message types (#276): the caller may act on an entry only when it
    /// carries the Bifröst marker and the calling user created it. System paths (retention, the marker cascade,
    /// the import itself) never call this.
    /// </summary>
    /// <param name="DataExch">The entry; SystemCreatedBy and Entry No. must be loaded.</param>
    /// <returns>True when the entry is a Bifröst entry created by the caller.</returns>
    procedure IsCallerEntry(DataExch: Record "Data Exch."): Boolean
    var
        EntryLink: Record "DataExch Entry Link ori";
    begin
        if DataExch.SystemCreatedBy <> CallerUserSecurityId() then
            exit(false);
        EntryLink.ReadIsolation := IsolationLevel::ReadCommitted;
        EntryLink.SetRange("Entry No.", DataExch."Entry No.");
        exit(not EntryLink.IsEmpty());
    end;

    /// <summary>Limits the entries to those the caller created; List then keeps only the marked ones with IsCallerEntry.</summary>
    /// <param name="DataExch">The record whose filter is narrowed.</param>
    procedure FilterCallerEntries(var DataExch: Record "Data Exch.")
    begin
        DataExch.SetRange(SystemCreatedBy, CallerUserSecurityId());
    end;

    local procedure CallerUserSecurityId(): Guid
    var
        CallerId: Guid;
        Handled: Boolean;
    begin
        OnBeforeGetCallerUserSecurityId(CallerId, Handled);
        if Handled then
            exit(CallerId);
        exit(UserSecurityId());
    end;

    /// <summary>Test seam: an AL test runs as one user, so the test app reports another caller here.</summary>
    [InternalEvent(false)]
    internal procedure OnBeforeGetCallerUserSecurityId(var CallerId: Guid; var Handled: Boolean)
    begin
    end;

    /// <summary>Tells whether an incoming document uses the entry.</summary>
    /// <param name="DataExch">The entry.</param>
    /// <returns>True when the entry carries an incoming document that still exists.</returns>
    procedure IsUsedByIncomingDocument(DataExch: Record "Data Exch."): Boolean
    var
        IncomingDocument: Record "Incoming Document";
    begin
        if DataExch."Incoming Entry No." = 0 then
            exit(false);
        IncomingDocument.ReadIsolation := IsolationLevel::ReadCommitted;
        IncomingDocument.SetRange("Entry No.", DataExch."Incoming Entry No.");
        exit(not IncomingDocument.IsEmpty());
    end;

    local procedure AddErrorEntry(var Errors: JsonArray; ErrorCode: Enum "Bifrost Error Code ori"; ErrorText: Text; NextStep: Text)
    var
        ErrorEntry: JsonObject;
    begin
        ErrorEntry.Add('code', ErrorCodeName(ErrorCode));
        ErrorEntry.Add('error', ErrorText);
        ErrorEntry.Add('nextStep', NextStep);
        Errors.Add(ErrorEntry);
    end;

    local procedure ErrorCodeName(ErrorCode: Enum "Bifrost Error Code ori"): Text
    var
        Ordinals: List of [Integer];
        Names: List of [Text];
        Index: Integer;
    begin
        Ordinals := ErrorCode.Ordinals();
        Names := ErrorCode.Names();
        Index := Ordinals.IndexOf(ErrorCode.AsInteger());
        if Index = 0 then
            exit('');
        exit(Names.Get(Index));
    end;

    local procedure TargetToJson(TableId: Integer; CountBefore: Integer; StartTime: DateTime; var Warnings: JsonArray) Target: JsonObject
    var
        TargetRef: RecordRef;
        CreatedAtRef: FieldRef;
        ModifiedAtRef: FieldRef;
        SystemIdRef: FieldRef;
        RecordIds: JsonArray;
        Inserted: Integer;
        Modified: Integer;
        NewRecords: Integer;
        MaxRecordIds: Integer;
        RecordSystemId: Guid;
    begin
        MaxRecordIds := 100;
        TargetRef.Open(TableId);
        TargetRef.ReadIsolation := IsolationLevel::ReadCommitted;
        Inserted := TargetRef.Count() - CountBefore;
        if Inserted < 0 then
            Inserted := 0;
        CreatedAtRef := TargetRef.Field(TargetRef.SystemCreatedAtNo());
        ModifiedAtRef := TargetRef.Field(TargetRef.SystemModifiedAtNo());
        CreatedAtRef.SetFilter('>=%1', StartTime);
        NewRecords := TargetRef.Count();
        if TargetRef.FindSet() then
            repeat
                SystemIdRef := TargetRef.Field(TargetRef.SystemIdNo());
                RecordSystemId := SystemIdRef.Value();
                RecordIds.Add(Format(RecordSystemId, 0, 4));
            until (TargetRef.Next() = 0) or (RecordIds.Count() >= MaxRecordIds);
        if NewRecords > MaxRecordIds then
            Warnings.Add(ProcessWarning('RecordIdsCapped', StrSubstNo(RecordIdsCappedWarningLbl, TableId, NewRecords, MaxRecordIds)));
        CreatedAtRef.SetFilter('<%1', StartTime);
        ModifiedAtRef.SetFilter('>=%1', StartTime);
        Modified := TargetRef.Count();
        Target.Add('tableId', TableId);
        Target.Add('tableName', TargetRef.Name());
        Target.Add('recordsInserted', Inserted);
        Target.Add('recordsModified', Modified);
        Target.Add('recordIds', RecordIds);
        TargetRef.Close();
    end;
    local procedure ProcessWarning(Code: Text; Message: Text) Warning: JsonObject
    begin
        Warning.Add('code', Code);
        Warning.Add('message', Message);
    end;

    var
        EventReporter: Codeunit "Storage Event Reporter ori";
}
