namespace Origo.Bifrost.Attachments;

using Origo.Bifrost;
using System.IO;
using System.Utilities;

/// <summary>Imports a file into a Data Exch. entry with an import definition and parses its fields; optionally applies the mappings.</summary>
codeunit 10035166 "DataExch Import Run Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    Access = Internal;
    TableNo = "Message Argument ori";

    trigger OnRun()
    begin
        ImportFile(Rec);
    end;

    /// <summary>Reports whether the caller can write the affected table.</summary>
    procedure IsEnabled(): Boolean
    var
        DataExch: Record "Data Exch.";
    begin
        exit(DataExch.WritePermission());
    end;

    /// <summary>Returns the table associated with this message type.</summary>
    procedure GetFilterTableNo(): Integer
    begin
        exit(Database::"Data Exch.");
    end;

    /// <summary>Describes the current operation.</summary>
    procedure GetDescription(): Text[250]
    var
        DescriptionLbl: Label 'Imports a file from storage, stagingId or inline content into a Data Exch. entry and parses its fields with a Generic Import or Payroll Import definition.', Comment = 'is-IS=Flytur skrá úr geymslu, stagingId eða innfellt innihald inn í gagnaskiptafærslu og þáttar reiti hennar með skilgreiningu fyrir almennan innflutning eða launainnflutning.';
    begin
        exit(DescriptionLbl);
    end;

    /// <summary>Returns localized discovery terms.</summary>
    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'data exchange import, import file, parse file, generic import, staging blob', Comment = 'is-IS=innflutningur gagnaskipta, flytja inn skrá, þátta skrá, almennur innflutningur, bráðabirgðaskrá';
    begin
        exit(KeywordsLbl);
    end;

    /// <summary>Explains when to select this message type.</summary>
    procedure GetSelectionDescription(): Text
    var
        SelectionLbl: Label 'Imports a file that is already in storage, a stagingId blob, or small inline content, with a Generic Import or Payroll Import definition. Use Storage.Upload.CommitToDataExchange for a chunked upload.', Comment = 'is-IS=Flytur inn skrá sem er þegar í geymslu, bráðabirgðaskrá með stagingId eða lítið innfellt innihald, með skilgreiningu fyrir almennan innflutning eða launainnflutning. Notaðu Storage.Upload.CommitToDataExchange fyrir upphleðslu í bútum.';
    begin
        exit(SelectionLbl);
    end;

    /// <summary>Describes the supported wire envelope.</summary>
    procedure GetEnvelope(var Envelope: JsonObject): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Envelope := ContractParts.GetDataExchangeEnvelope(true);
        Envelope.Add('messageType', 'DataExchange.Import.Run');
        exit(true);
    end;

    /// <summary>Reports that this operation has no envelope target.</summary>
    procedure GetTarget(var Target: JsonArray): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Target := ContractParts.GetDataExchangeTarget('DataExchange.Import.Run');
        exit(true);
    end;

    /// <summary>Describes the accepted request keys.</summary>
    procedure GetParameters(var Parameters: JsonArray): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Parameters := ContractParts.GetParameters('DataExchange.Import.Run');
        exit(true);
    end;

    /// <summary>Describes the successful response.</summary>
    procedure GetResponse(var Response: JsonObject): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Response := ContractParts.GetResponse('DataExchange.Import.Run');
        exit(true);
    end;

    /// <summary>Describes operation refusals.</summary>
    procedure GetErrors(var Errors: JsonArray): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Errors := ContractParts.GetErrors('DataExchange.Import.Run');
        exit(true);
    end;

    /// <summary>Describes the database effect.</summary>
    procedure GetEffect(var Effect: JsonObject): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Effect := ContractParts.GetEffect('DataExchange.Import.Run');
        exit(true);
    end;

    /// <summary>Reports that this operation adds no custom metering chapter.</summary>
    procedure GetMetering(var Metering: JsonObject): Boolean
    begin
        exit(false);
    end;

    /// <summary>Lists related message types.</summary>
    procedure GetRelated(var Related: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Related.Add(ContractMgt.RelatedEntry('DataExchange.Entry.Get', 'Inspect the parsed fields of the entry.'));
        Related.Add(ContractMgt.RelatedEntry('DataExchange.Entry.Process', 'Apply the mappings after inspecting the fields.'));
        Related.Add(ContractMgt.RelatedEntry('Storage.Upload.CommitToDataExchange', 'Import a file sent as a chunked upload.'));
        exit(true);
    end;

    /// <summary>Reports that no custom workflow chapter is supplied.</summary>
    procedure GetWorkflow(var Workflow: JsonObject): Boolean
    var
        Guide: Codeunit "Storage Contract Guide ori";
    begin
        exit(Guide.GetWorkflow('DataExchange.Import.Run', Workflow));
    end;

    /// <summary>Reports that no example chapter is supplied.</summary>
    procedure GetExamples(var Examples: JsonArray): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
        Guide: Codeunit "Storage Contract Guide ori";
    begin
        Examples := ContractParts.GetExamples('DataExchange.Import.Run');
        Guide.PrependSuccessExample('DataExchange.Import.Run', Examples);
        exit(Examples.Count() > 0);
    end;

    /// <summary>Summarizes the operation.</summary>
    procedure GetOverview(var Overview: Text): Boolean
    var
        OverviewLbl: Label 'Reads the file from storage (the file stays there), contentBase64 (at most 1 MB), or stagingId (consumed after a successful import), inserts a Data Exch. entry with the file content and runs the definition reader, so the parsed Data Exch. Field rows can be inspected with DataExchange.Entry.Get. With process true the mappings run as well.', Comment = 'is-IS=Les skrána úr geymslu (skráin helst þar), contentBase64 (að hámarki 1 MB) eða stagingId (eytt eftir innflutning sem tekst), stofnar Data Exch. færslu með skráarefninu og keyrir lesara skilgreiningarinnar svo hægt sé að skoða lesnar Data Exch. Field færslur með DataExchange.Entry.Get. Með process true eru varpanir einnig keyrðar.';
    begin
        Overview := OverviewLbl;
        exit(true);
    end;

    /// <summary>Explains operation restrictions.</summary>
    procedure GetNotes(var Notes: Text): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
        NotesLbl: Label 'Processing accepts only codeunits with no table requirement or Data Exch. (table 1220). Table-typed journal mappings, including payroll mappings, must be run from their Business Central page. Bank Statement Import definitions are refused. Load a bank statement file on the bank account reconciliation in the Web Client, or through a bank connection. Export definitions are refused. A file the reader cannot read answers an error and leaves no entry. With process true the import is committed first, so a processing error is reported in processResult.errors and the entry stays for DataExchange.Entry.Process. A staging source belongs to the caller and company. Its content type does not choose the parser: the definition file type does. Every failed import keeps the staging row for retry; processing errors after a successful import consume it. A successful call answers status Success with the import result in data.', Locked = true;
    begin
        Notes := NotesLbl + ' ' + ContractParts.GetTransactionNotes('DataExchange.Import.Run');
        exit(true);
    end;

    /// <summary>Returns the inbound message direction.</summary>
    procedure GetMessageDirection(): Enum "Msg Direction ori"
    begin
        exit(Enum::"Msg Direction ori"::Inbound);
    end;

    /// <summary>Validates all input before creating a header; execution errors propagate in the caller transaction.</summary>
    /// <param name="Argument">The licensed request and response.</param>
    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    var
        Reader: Codeunit "Storage Request Reader ori";
    begin
        Argument.AssertVersion1();
        Argument.AssertIsLicensed();
        // A non-object request is refused here, before the worker reads it with GetRequestJson.
        if not Reader.ReadMutationRequest(Argument) then begin
            Reader.RespondIfErrors(Argument);
            exit;
        end;
        // No Boolean return: a reader error rolls back the whole import. Only process true commits, after the import.
        Codeunit.Run(Codeunit::"DataExch Import Run Impl ori", Argument);
    end;

    local procedure ImportFile(var Argument: Record "Message Argument ori")
    var
        DataExch: Record "Data Exch.";
        StorageSetup: Record "Storage Setup ori";
        ImportMgt: Codeunit "DataExch Import Mgt ori";
        Reader: Codeunit "Storage Request Reader ori";
        RequestMgt: Codeunit "Storage Request Mgt ori";
        TempBlob: Codeunit "Temp Blob";
        Connector: Interface "Storage Connector ori";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        ProcessResult: JsonObject;
        DefCode: Code[20];
        StorageCode: Code[20];
        Path: Text;
        FileName: Text;
        InlineSource: Boolean;
        StorageSource: Boolean;
        StagingSource: Boolean;
        StagingId: Guid;
        StagingFileName: Text;
        SourceCount: Integer;
        Process: Boolean;
        EmptyGuid: Guid;
        OneSourceErr: Label 'Send exactly one file source: contentBase64, stagingId, or storageCode with path.', Comment = 'is-IS=Sendu nákvæmlega eina skráaruppsprettu: contentBase64, stagingId eða storageCode með path.';
        OneSourceExpectedLbl: Label 'exactly one source: contentBase64, stagingId, or storageCode with path', Comment = 'is-IS=nákvæmlega ein uppspretta: contentBase64, stagingId eða storageCode með path';
        StagingFormatErr: Label 'The staged file does not match the definition file type.', Comment = 'is-IS=Bráðabirgðaskráin samsvarar ekki skráargerð skilgreiningarinnar.';
        MissingValueLbl: Label '(missing)', Comment = 'is-IS=(vantar)';
        MissingSourceErr: Label 'Send contentBase64, stagingId, or storageCode with path to select the file to import.', Comment = 'is-IS=Sendu contentBase64, stagingId eða storageCode með path til að velja skrána sem á að flytja inn.';
        OneSourceNextStepLbl: Label 'Keep only contentBase64, only stagingId, or only storageCode with path, then retry.', Comment = 'is-IS=Haltu aðeins contentBase64, aðeins stagingId eða aðeins storageCode með path og reyndu aftur.';
    begin
        RequestJson := Argument.GetRequestJson();
        Reader.ReadMutationCode(Argument, RequestJson, 'dataExchDefCode', DefCode);
        InlineSource := RequestJson.Contains('contentBase64');
        StagingSource := RequestJson.Contains('stagingId');
        StorageSource := RequestJson.Contains('storageCode') or RequestJson.Contains('path');
        if InlineSource then
            SourceCount += 1;
        if StagingSource then
            SourceCount += 1;
        if StorageSource then
            SourceCount += 1;
        if SourceCount > 1 then
            Argument.AddError("Bifrost Error Code ori"::InvalidParameter, OneSourceErr, 'contentBase64', '', OneSourceExpectedLbl, OneSourceNextStepLbl)
        else
            if SourceCount = 0 then
                Argument.AddError("Bifrost Error Code ori"::MissingParameter, MissingSourceErr, 'contentBase64', MissingValueLbl, OneSourceExpectedLbl, MissingSourceErr)
            else
                if InlineSource then begin
                    if Reader.ReadBase64Content(Argument, RequestJson, 'contentBase64', true, TempBlob) then
                        ImportMgt.CheckInlineSize(Argument, 'contentBase64', TempBlob.Length());
                end else
                    if StagingSource then
                        Reader.ReadGuid(Argument, RequestJson, 'stagingId', true, StagingId)
                    else begin
                        Reader.ReadMutationCode(Argument, RequestJson, 'storageCode', StorageCode);
                        if Reader.ReadMutationText(Argument, RequestJson, 'path', true, 2048, Path) then
                            Reader.CheckPath(Argument, 'path', Path);
                    end;
        if Reader.ReadMutationText(Argument, RequestJson, 'fileName', false, MaxStrLen(DataExch."File Name"), FileName) then
            if FileName <> '' then
                Reader.CheckFileName(Argument, FileName);
        Reader.ReadBoolean(Argument, RequestJson, 'process', false, Process);
        if Reader.RespondIfErrors(Argument) then
            exit;
        if ImportMgt.RefuseProcessWithOmitCommit(Argument, Process) then
            exit;
        ImportMgt.CheckImportDefinition(Argument, DefCode, 'dataExchDefCode');
        if Reader.RespondIfErrors(Argument) then
            exit;
        if StorageSource then
            if RequestMgt.ResolveSetup(Argument, StorageCode, 'storageCode', StorageSetup, Connector) then
                Reader.CheckStoragePath(Argument, StorageSetup, 'path', Path, false);
        if Reader.RespondIfErrors(Argument) then
            exit;
        if Reader.RespondIfTablePermissionDenied(Argument, Database::"Data Exch.", true) then
            exit;
        if Reader.RespondIfTablePermissionDenied(Argument, Database::"Data Exch. Field", true) then
            exit;
        ImportMgt.CheckReader(Argument, DefCode, 'dataExchDefCode');
        if Reader.RespondIfErrors(Argument) then
            exit;
        // The stored file is only read; it stays in storage unchanged.
        if StorageSource then
            if not RequestMgt.TryReadStorageFile(StorageSetup, Connector, Path, TempBlob) then begin
                ImportMgt.RespondFileReadError(Argument, Path);
                exit;
            end;
        // Take is part of the import transaction, before ProcessIsolated can commit.
        if StagingSource then
            if not RequestMgt.TakeStaging(Argument, StagingId, TempBlob, StagingFileName) then
                exit;
        if (FileName = '') and StagingSource then
            FileName := StagingFileName;
        if FileName = '' then
            if not StorageSource then
                FileName := DefaultFileName(DefCode)
            else
                FileName := RequestMgt.LeafName(Path);

        if StagingSource then begin
            if not ImportMgt.CheckFileFormat(Argument, DefCode, TempBlob, 'stagingId', FileName) then
                Argument.RaiseCollectedErrors("Bifrost Error Code ori"::InvalidParameterFormat, StagingFormatErr);
        end else
            if InlineSource then
                ImportMgt.CheckFileFormat(Argument, DefCode, TempBlob, 'contentBase64', FileName)
            else
                ImportMgt.CheckFileFormat(Argument, DefCode, TempBlob, 'path', FileName);
        if Reader.RespondIfErrors(Argument) then
            exit;

        // A reader error is raised and rolls back the entry and every parsed field with it.
        ImportMgt.ImportFile(DefCode, FileName, TempBlob, EmptyGuid, 'DataExchange.Import.Run', StorageCode, Path, DataExch);

        // All successful operations return their payload in the common Success/data envelope.
        ImportMgt.AddImportResult(DataExch, ResponseJson);
        if StorageSource then begin
            ResponseJson.Add('storageCode', StorageCode);
            ResponseJson.Add('path', Path);
        end;
        if StagingSource then begin
            ResponseJson.Add('stagingId', Format(StagingId, 0, 4));
            ResponseJson.Add('stagingConsumed', true);
        end;
        if Process then begin
            ResponseJson.Add('processed', ImportMgt.ProcessIsolated(DataExch."Entry No.", ProcessResult));
            ResponseJson.Add('processResult', ProcessResult);
        end else begin
            ResponseJson.Add('processed', false);
            EventReporter.ImportFinished(DataExch, 'Imported', '');
        end;
        RequestMgt.RespondSuccess(Argument, ResponseJson);
    end;

    local procedure DefaultFileName(DefCode: Code[20]): Text
    var
        DataExch: Record "Data Exch.";
    begin
        DataExch."Data Exch. Def Code" := DefCode;
        exit(DefCode + DataExch.GetFileExtension());
    end;

    var
        EventReporter: Codeunit "Storage Event Reporter ori";
}
