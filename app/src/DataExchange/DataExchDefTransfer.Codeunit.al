namespace Origo.Bifrost.Attachments;

using Origo.Bifrost;
using System.ExternalFileStorage;
using System.IO;
using System.Utilities;

/// <summary>
/// Installs and dumps Data Exchange definitions as the standard definition XML, the file the base
/// application's Import and Export Data Exchange Definition actions read and write (XMLport
/// <c>Imp / Exp Data Exch Def &amp; Map</c>). Used by <c>DataExchange.Definition.Import</c> and
/// <c>DataExchange.Definition.Export</c>.
/// </summary>
codeunit 10035139 "DataExch Def Transfer ori"
{
    Access = Internal;

    var
        OneSourceErr: Label 'Send exactly one source: storageCode with path, contentBase64 or uploadId.', Comment = 'is-IS=Sendu nákvæmlega eina uppsprettu: storageCode með path, contentBase64 eða uploadId.';
        OneSourceExpectedLbl: Label 'exactly one of storageCode with path, contentBase64 or uploadId', Comment = 'is-IS=nákvæmlega eitt af storageCode með path, contentBase64 eða uploadId';
        OneSourceNextStepLbl: Label 'Send the XML inline as contentBase64 (at most 1 MB), name a stored file with storageCode and path, or send the uploadId of a complete chunked upload.', Comment = 'is-IS=Sendu XML-skjalið innfellt sem contentBase64 (mest 1 MB), tilgreindu skrá í geymslu með storageCode og path, eða sendu uploadId fullgerðrar upphleðslu í bútum.';
        XmlExpectedLbl: Label 'the XML that the Export Data Exchange Definition action writes, with a root element and DataExchDef elements', Comment = 'is-IS=XML-skjalið sem aðgerðin Flytja út skilgreiningu gagnaskipta skrifar, með rótarstaki og DataExchDef-stökum';
        ExportFirstLbl: Label 'Export a definition with DataExchange.Definition.Export to see the expected format.', Comment = 'is-IS=Fluttu skilgreiningu út með DataExchange.Definition.Export til að sjá væntanlegt snið.';
        NoDefinitionErr: Label 'The file contains no DataExchDef element.', Comment = 'is-IS=Skráin inniheldur ekkert DataExchDef-stak.';
        CodeInvalidErr: Label 'The file contains the definition code "%1", which is not a valid code of at most 20 characters.', Comment = '%1 = code||is-IS=Skráin inniheldur skilgreiningarkóðann „%1“, sem er ekki gildur kóði, mest 20 stafir.';
        CodeExpectedLbl: Label 'an uppercase code of at most 20 characters', Comment = 'is-IS=kóði með hástöfum, mest 20 stafir';
        ExistsErr: Label 'Data Exchange definition %1 already exists.', Comment = '%1 = code||is-IS=Skilgreining gagnaskipta %1 er þegar til.';
        ExistsExpectedLbl: Label 'a definition code that does not exist yet, or overwrite true', Comment = 'is-IS=skilgreiningarkóði sem er ekki til, eða overwrite true';
        ExistsNextStepLbl: Label 'Send overwrite true to replace the definition, or newCode to install it under another code.', Comment = 'is-IS=Sendu overwrite true til að skipta skilgreiningunni út, eða newCode til að setja hana upp undir öðrum kóða.';
        NewCodeManyErr: Label 'newCode can rename only a file with one definition; this file has %1.', Comment = '%1 = count||is-IS=newCode getur aðeins endurnefnt skrá með einni skilgreiningu; þessi skrá hefur %1.';
        NewCodeExpectedLbl: Label 'a file with exactly one DataExchDef element', Comment = 'is-IS=skrá með nákvæmlega einu DataExchDef-staki';
        NewCodeNextStepLbl: Label 'Omit newCode, or install the definitions one file at a time.', Comment = 'is-IS=Slepptu newCode eða settu skilgreiningarnar upp eina skrá í einu.';
        ColumnFieldErr: Label 'Column %1 of line definition %2 in definition %3 has no value for %4.', Comment = '%1 = column number, %2 = line definition code, %3 = definition code, %4 = field captions||is-IS=Dálkur %1 í línuskilgreiningu %2 í skilgreiningu %3 hefur ekkert gildi fyrir %4.';
        ColumnFieldNextStepLbl: Label 'Set %1 on that DataExchColumnDef element and send the file again.', Comment = '%1 = XML attribute names||is-IS=Settu %1 á það DataExchColumnDef-stak og sendu skrána aftur.';
        CultureExpectedLbl: Label 'a culture name such as en-US', Comment = 'is-IS=heiti menningarsvæðis, t.d. en-US';
        DataFormatExpectedLbl: Label 'a data format for the data type of the column, such as yyyy-MM-dd for a date', Comment = 'is-IS=gagnasnið fyrir gagnategund dálksins, t.d. yyyy-MM-dd fyrir dagsetningu';
        LengthExpectedLbl: Label 'a length greater than 0', Comment = 'is-IS=lengd stærri en 0';
        ColumnReferenceTok: Label '%1/%2/%3', Locked = true;

    /// <summary>
    /// Runs <c>DataExchange.Definition.Import</c>: reads the XML from storage, inline content or an upload,
    /// checks every definition code, and installs the definitions with the standard XMLport.
    /// </summary>
    /// <param name="Argument">The request; receives the response.</param>
    procedure ImportDefinitions(var Argument: Record "Message Argument ori")
    var
        StorageSetup: Record "Storage Setup ori";
        DataExchDef: Record "Data Exch. Def";
        ImportMgt: Codeunit "DataExch Import Mgt ori";
        Reader: Codeunit "Storage Request Reader ori";
        RequestMgt: Codeunit "Storage Request Mgt ori";
        UploadMgt: Codeunit "Storage Upload Mgt ori";
        TempBlob: Codeunit "Temp Blob";
        Connector: Interface "Storage Connector ori";
        RequestJson: JsonObject;
        DataObject: JsonObject;
        Codes: List of [Text];
        Overwritten: JsonArray;
        Installed: JsonArray;
        Code: Text;
        StorageCode: Code[20];
        NewCode: Code[20];
        Path: Text;
        UploadFileName: Text;
        Overwrite: Boolean;
        UploadId: Guid;
        SourceCount: Integer;
        LineDefCount: Integer;
        MappingCount: Integer;
        SourceParameter: Text;
        SourceFileName: Text;
    begin
        RequestJson := Argument.GetRequestJson();
        if RequestJson.Contains('contentBase64') then begin
            SourceCount += 1;
            if Reader.ReadBase64Content(Argument, RequestJson, 'contentBase64', true, TempBlob) then
                ImportMgt.CheckInlineSize(Argument, 'contentBase64', TempBlob.Length());
        end;
        if RequestJson.Contains('uploadId') then begin
            SourceCount += 1;
            Reader.ReadGuid(Argument, RequestJson, 'uploadId', true, UploadId);
        end;
        if RequestJson.Contains('storageCode') or RequestJson.Contains('path') or (SourceCount = 0) then begin
            SourceCount += 1;
            Reader.ReadMutationCode(Argument, RequestJson, 'storageCode', StorageCode);
            if Reader.ReadMutationText(Argument, RequestJson, 'path', true, 2048, Path) then
                Reader.CheckPath(Argument, 'path', Path);
        end;
        if SourceCount > 1 then
            Argument.AddError("Bifrost Error Code ori"::InvalidParameter, OneSourceErr, 'storageCode', '', OneSourceExpectedLbl, OneSourceNextStepLbl);
        Reader.ReadBoolean(Argument, RequestJson, 'overwrite', false, Overwrite);
        if RequestJson.Contains('newCode') then
            Reader.ReadMutationCode(Argument, RequestJson, 'newCode', NewCode);
        if Reader.RespondIfErrors(Argument) then
            exit;
        if Path <> '' then
            if RequestMgt.ResolveSetup(Argument, StorageCode, 'storageCode', StorageSetup, Connector) then
                Reader.CheckStoragePath(Argument, StorageSetup, 'path', Path, false);
        if Reader.RespondIfErrors(Argument) then
            exit;
        if RespondIfDefinitionWriteDenied(Argument) then
            exit;
        if Path <> '' then
            if not RequestMgt.TryReadStorageFile(StorageSetup, Connector, Path, TempBlob) then begin
                RequestMgt.RespondStorageFailure(Argument, StorageSetup, Connector, Path, 'path', Enum::"Ext. File Storage File Type"::File);
                exit;
            end;
        // Validate the file before consuming the upload or writing any definition.
        if not IsNullGuid(UploadId) then
            if not UploadMgt.ReadUpload(Argument, UploadId, TempBlob, UploadFileName) then
                exit;

        SourceParameter := 'contentBase64';
        if Path <> '' then begin
            SourceParameter := 'path';
            SourceFileName := RequestMgt.LeafName(Path);
        end;
        if not IsNullGuid(UploadId) then begin
            SourceParameter := 'uploadId';
            SourceFileName := UploadFileName;
        end;
        CheckDefinitionXml(Argument, TempBlob, NewCode, Overwrite, Codes, SourceParameter, SourceFileName);
        if Argument.HasCollectedErrors() then begin
            Reader.RespondIfErrors(Argument);
            exit;
        end;
        if not IsNullGuid(UploadId) then
            if not UploadMgt.ConsumeUpload(Argument, UploadId, TempBlob, UploadFileName) then
                exit;
        if NewCode <> '' then
            RenameDefinition(TempBlob, NewCode);
        foreach Code in Codes do
            if DataExchDef.Get(Code) then begin
                DataExchDef.Delete(true);
                Overwritten.Add(Code);
            end;
        InstallXml(TempBlob);
        foreach Code in Codes do begin
            Installed.Add(Code);
            LineDefCount += CountLineDefs(CopyStr(Code, 1, 20));
            MappingCount += CountMappings(CopyStr(Code, 1, 20));
        end;
        DataObject.Add('codes', Installed);
        DataObject.Add('lineDefs', LineDefCount);
        DataObject.Add('mappings', MappingCount);
        DataObject.Add('overwritten', Overwritten);
        RequestMgt.RespondSuccess(Argument, DataObject);
    end;

    /// <summary>Writes one definition with its lines, columns and mappings as the standard definition XML.</summary>
    /// <param name="DefCode">The definition code.</param>
    /// <param name="TempBlob">Returns the XML.</param>
    procedure ExportDefinitionXml(DefCode: Code[20]; var TempBlob: Codeunit "Temp Blob")
    var
        DataExchDef: Record "Data Exch. Def";
        XmlOutStream: OutStream;
    begin
        DataExchDef.SetRange(Code, DefCode);
        TempBlob.CreateOutStream(XmlOutStream);
        Xmlport.Export(Xmlport::"Imp / Exp Data Exch Def & Map", XmlOutStream, DataExchDef);
    end;

    local procedure RespondIfDefinitionWriteDenied(var Argument: Record "Message Argument ori"): Boolean
    var
        Reader: Codeunit "Storage Request Reader ori";
        TableIds: List of [Integer];
        TableId: Integer;
    begin
        TableIds.Add(Database::"Data Exch. Def");
        TableIds.Add(Database::"Data Exch. Line Def");
        TableIds.Add(Database::"Data Exch. Column Def");
        TableIds.Add(Database::"Data Exch. Mapping");
        TableIds.Add(Database::"Data Exch. Field Mapping");
        foreach TableId in TableIds do
            if Reader.RespondIfTablePermissionDenied(Argument, TableId, true) then
                exit(true);
        exit(false);
    end;

    local procedure CheckDefinitionXml(var Argument: Record "Message Argument ori"; var TempBlob: Codeunit "Temp Blob"; NewCode: Code[20]; Overwrite: Boolean; var Codes: List of [Text]; SourceParameter: Text; SourceFileName: Text)
    var
        DataExchDef: Record "Data Exch. Def";
        ImportMgt: Codeunit "DataExch Import Mgt ori";
        Document: XmlDocument;
        Definitions: XmlNodeList;
        Definition: XmlNode;
        CodeAttribute: XmlAttribute;
        Code: Text;
    begin
        Clear(Codes);
        if not TryReadXml(TempBlob, Document) then begin
            ImportMgt.AddFileFormatError(Argument, SourceParameter, SourceFileName, TempBlob.Length(), 'XML');
            exit;
        end;
        Document.SelectNodes('/root/DataExchDef', Definitions);
        if Definitions.Count() = 0 then begin
            Argument.AddError("Bifrost Error Code ori"::InvalidParameter, NoDefinitionErr, SourceParameter, SourceFileName, XmlExpectedLbl, ExportFirstLbl);
            exit;
        end;
        if (NewCode <> '') and (Definitions.Count() <> 1) then begin
            Argument.AddError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(NewCodeManyErr, Definitions.Count()), 'newCode', NewCode, NewCodeExpectedLbl, NewCodeNextStepLbl);
            exit;
        end;
        foreach Definition in Definitions do begin
            Code := '';
            if Definition.AsXmlElement().Attributes().Get('Code', CodeAttribute) then
                Code := CodeAttribute.Value();
            if NewCode <> '' then
                Code := NewCode;
            if (Code = '') or (StrLen(Code) > MaxStrLen(DataExchDef.Code)) or (Code <> UpperCase(Code)) then
                Argument.AddError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(CodeInvalidErr, Code), SourceParameter, Code, CodeExpectedLbl, ExportFirstLbl)
            else begin
                Codes.Add(Code);
                DataExchDef.ReadIsolation := IsolationLevel::ReadCommitted;
                DataExchDef.SetLoadFields(Code);
                if (not Overwrite) and DataExchDef.Get(Code) then
                    Argument.AddError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(ExistsErr, Code), 'overwrite', Code, ExistsExpectedLbl, ExistsNextStepLbl);
            end;
            CheckColumnFields(Argument, Definition, Code, SourceParameter);
        end;
    end;

    /// <summary>
    /// Refuses every column that lacks a value the insert of <c>Data Exch. Column Def</c> requires. The rule is the one of
    /// its <c>ValidateRec</c>, applied to the XML values because the base procedures need the definition to be written first.
    /// A value that cannot be read at all is left to the XMLport.
    /// </summary>
    local procedure CheckColumnFields(var Argument: Record "Message Argument ori"; Definition: XmlNode; DefCode: Text; SourceParameter: Text)
    var
        DataExchDef: Record "Data Exch. Def";
        LineDefs: XmlNodeList;
        Columns: XmlNodeList;
        LineDef: XmlNode;
        Column: XmlNode;
    begin
        if AttributeText(Definition, 'Type') <> '' then
            if not Evaluate(DataExchDef.Type, AttributeText(Definition, 'Type'), 9) then
                exit;
        if AttributeText(Definition, 'FileType') <> '' then
            if not Evaluate(DataExchDef."File Type", AttributeText(Definition, 'FileType'), 9) then
                exit;
        Definition.SelectNodes('DataExchLineDef', LineDefs);
        foreach LineDef in LineDefs do begin
            LineDef.SelectNodes('DataExchColumnDef', Columns);
            foreach Column in Columns do
                CheckColumn(Argument, DataExchDef, Column, DefCode, AttributeText(LineDef, 'Code'), SourceParameter);
        end;
    end;

    local procedure CheckColumn(var Argument: Record "Message Argument ori"; DataExchDef: Record "Data Exch. Def"; Column: XmlNode; DefCode: Text; LineDefCode: Text; SourceParameter: Text)
    var
        ColumnDef: Record "Data Exch. Column Def";
        Captions: Text;
        Attributes: Text;
        Expected: Text;
        ColumnLength: Integer;
        PaymentExport: Boolean;
        Structured: Boolean;
    begin
        if AttributeText(Column, 'DataType') <> '' then
            if not Evaluate(ColumnDef."Data Type", AttributeText(Column, 'DataType'), 9) then
                exit;
        if AttributeText(Column, 'Length') <> '' then
            if not Evaluate(ColumnLength, AttributeText(Column, 'Length'), 9) then
                exit;
        PaymentExport := DataExchDef.Type = DataExchDef.Type::"Payment Export";
        Structured := DataExchDef."File Type" in [DataExchDef."File Type"::Xml, DataExchDef."File Type"::Json];

        if (DataExchDef."File Type" = DataExchDef."File Type"::"Fixed Text") and (ColumnLength = 0) then
            AddMissingField(Captions, Attributes, Expected, ColumnDef.FieldCaption(Length), 'Length', LengthExpectedLbl);
        if not Structured and (AttributeText(Column, 'DataFormat') = '') then
            if ((ColumnDef."Data Type" = ColumnDef."Data Type"::Date) and not PaymentExport) or
               (not (ColumnDef."Data Type" in [ColumnDef."Data Type"::Text, ColumnDef."Data Type"::Date]) and PaymentExport)
            then
                AddMissingField(Captions, Attributes, Expected, ColumnDef.FieldCaption("Data Format"), 'DataFormat', DataFormatExpectedLbl);
        if not Structured and not PaymentExport and (ColumnDef."Data Type" <> ColumnDef."Data Type"::Text) and (AttributeText(Column, 'DataFormattingCulture') = '') then
            AddMissingField(Captions, Attributes, Expected, ColumnDef.FieldCaption("Data Formatting Culture"), 'DataFormattingCulture', CultureExpectedLbl);

        if Captions <> '' then
            Argument.AddError(
                "Bifrost Error Code ori"::InvalidParameter,
                StrSubstNo(ColumnFieldErr, AttributeText(Column, 'ColumnNo'), LineDefCode, DefCode, Captions),
                SourceParameter,
                StrSubstNo(ColumnReferenceTok, DefCode, LineDefCode, AttributeText(Column, 'ColumnNo')),
                Expected,
                StrSubstNo(ColumnFieldNextStepLbl, Attributes));
    end;

    local procedure AddMissingField(var Captions: Text; var Attributes: Text; var Expected: Text; Caption: Text; AttributeName: Text; ExpectedValue: Text)
    begin
        if Captions <> '' then begin
            Captions += ', ';
            Attributes += ', ';
            Expected += '; ';
        end;
        Captions += Caption;
        Attributes += AttributeName;
        Expected += ExpectedValue;
    end;

    local procedure AttributeText(Node: XmlNode; AttributeName: Text): Text
    var
        Attribute: XmlAttribute;
    begin
        if Node.AsXmlElement().Attributes().Get(AttributeName, Attribute) then
            exit(Attribute.Value());
    end;

    [TryFunction]
    local procedure TryReadXml(var TempBlob: Codeunit "Temp Blob"; var Document: XmlDocument)
    var
        XmlInStream: InStream;
    begin
        TempBlob.CreateInStream(XmlInStream);
        XmlDocument.ReadFrom(XmlInStream, Document);
    end;

    local procedure RenameDefinition(var TempBlob: Codeunit "Temp Blob"; NewCode: Code[20])
    var
        Document: XmlDocument;
        Definition: XmlNode;
        XmlOutStream: OutStream;
    begin
        TryReadXml(TempBlob, Document);
        Document.SelectSingleNode('/root/DataExchDef', Definition);
        Definition.AsXmlElement().SetAttribute('Code', NewCode);
        Clear(TempBlob);
        TempBlob.CreateOutStream(XmlOutStream, TextEncoding::UTF8);
        Document.WriteTo(XmlOutStream);
    end;

    local procedure InstallXml(var TempBlob: Codeunit "Temp Blob")
    var
        XmlInStream: InStream;
    begin
        TempBlob.CreateInStream(XmlInStream);
        Xmlport.Import(Xmlport::"Imp / Exp Data Exch Def & Map", XmlInStream);
    end;

    local procedure CountLineDefs(DefCode: Code[20]): Integer
    var
        DataExchLineDef: Record "Data Exch. Line Def";
    begin
        DataExchLineDef.SetRange("Data Exch. Def Code", DefCode);
        exit(DataExchLineDef.Count());
    end;

    local procedure CountMappings(DefCode: Code[20]): Integer
    var
        DataExchMapping: Record "Data Exch. Mapping";
    begin
        DataExchMapping.SetRange("Data Exch. Def Code", DefCode);
        exit(DataExchMapping.Count());
    end;
}
