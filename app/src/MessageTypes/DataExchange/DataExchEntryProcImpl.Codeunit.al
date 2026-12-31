namespace Origo.Bifrost.Attachments;

using Origo.Bifrost;
using System.IO;

/// <summary>
/// Implementation of <c>DataExchange.Entry.Process</c>. Applies the mappings of the definition to a
/// parsed Data Exch. entry and reports the records written to each target table.
/// </summary>
codeunit 10035163 "DataExch Entry Proc Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    Access = Internal;
    TableNo = "Message Argument ori";

    trigger OnRun()
    begin
        Clear(MappingStarted);
        ProcessEntry(Rec);
    end;

    /// <summary>Reports whether the caller holds the table permission this message type needs.</summary>
    /// <returns>True when the permission is held.</returns>
    procedure IsEnabled(): Boolean
    var
        DataExch: Record "Data Exch.";
    begin
        exit(DataExch.ReadPermission());
    end;

    /// <summary>Identifies the table used by the message filter contract.</summary>
    /// <returns>The table ID.</returns>
    procedure GetFilterTableNo(): Integer
    begin
        exit(Database::"Data Exch.");
    end;

    /// <summary>Describes this message type for callers selecting an operation.</summary>
    /// <returns>The description in the current language.</returns>
    procedure GetDescription(): Text[250]
    var
        DescriptionLbl: Label 'Applies the mappings of the definition to a parsed Bifröst Data Exch. entry created by you and reports the records written.', Comment = 'is-IS=Beitir vörpunum skilgreiningarinnar á þáttaða Bifröst-gagnaskiptafærslu sem þú stofnaðir og greinir frá færslunum sem voru skrifaðar.';
    begin
        exit(DescriptionLbl);
    end;

    /// <summary>Search terms users say for this type, English with the Icelandic translation.</summary>
    /// <returns>Comma-separated keywords in the current language.</returns>
    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'process data exchange entry, apply mapping, write imported lines, run import mapping, process imported file', Comment = 'is-IS=vinna gagnaskiptafærslu, beita vörpun, skrifa innfluttar línur, keyra innflutningsvörpun, vinna innflutta skrá';
    begin
        exit(KeywordsLbl);
    end;

    /// <summary>What separates this type from its siblings when a caller is choosing one.</summary>
    /// <returns>One sentence.</returns>
    procedure GetSelectionDescription(): Text
    var
        SelectionDescriptionLbl: Label 'Writes the parsed fields of an imported entry to the business tables of the definition mappings, as the second step after DataExchange.Import.Run or Storage.Upload.CommitToDataExchange.', Comment = 'is-IS=Skrifar þáttaða reiti innfluttrar færslu í viðskiptatöflur samkvæmt vörpunum skilgreiningarinnar, sem annað skref á eftir DataExchange.Import.Run eða Storage.Upload.CommitToDataExchange.';
    begin
        exit(SelectionDescriptionLbl);
    end;

    /// <summary>Supplies the envelope chapter for this message type.</summary>
    /// <param name="Envelope">Out: the chapter built by Storage Contract Parts ori.</param>
    /// <returns>True; the chapter was supplied.</returns>
    procedure GetEnvelope(var Envelope: JsonObject): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Envelope := ContractParts.GetDataExchangeEnvelope(true);
        Envelope.Add('messageType', 'DataExchange.Entry.Process');
        exit(true);
    end;

    /// <summary>Supplies the target chapter for this message type.</summary>
    /// <param name="Target">Out: the record the request addresses.</param>
    /// <returns>True; the chapter was supplied.</returns>
    procedure GetTarget(var Target: JsonArray): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Target := ContractParts.GetDataExchangeTarget('DataExchange.Entry.Process');
        exit(true);
    end;

    /// <summary>Supplies the parameters chapter for this message type.</summary>
    /// <param name="Parameters">Out: the chapter built by Storage Contract Parts ori.</param>
    /// <returns>True; the chapter was supplied.</returns>
    procedure GetParameters(var Parameters: JsonArray): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Parameters := ContractParts.GetParameters('DataExchange.Entry.Process');
        exit(true);
    end;

    /// <summary>Supplies the response chapter for this message type.</summary>
    /// <param name="Response">Out: the chapter built by Storage Contract Parts ori.</param>
    /// <returns>True; the chapter was supplied.</returns>
    procedure GetResponse(var Response: JsonObject): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Response := ContractParts.GetResponse('DataExchange.Entry.Process');
        exit(true);
    end;

    /// <summary>Supplies the errors chapter for this message type.</summary>
    /// <param name="Errors">Out: the chapter built by Storage Contract Parts ori.</param>
    /// <returns>True; the chapter was supplied.</returns>
    procedure GetErrors(var Errors: JsonArray): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Errors := ContractParts.GetErrors('DataExchange.Entry.Process');
        exit(true);
    end;

    /// <summary>Supplies the effect chapter for this message type.</summary>
    /// <param name="Effect">Out: the chapter built by Storage Contract Parts ori.</param>
    /// <returns>True; the chapter was supplied.</returns>
    procedure GetEffect(var Effect: JsonObject): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Effect := ContractParts.GetEffect('DataExchange.Entry.Process');
        exit(true);
    end;

    /// <summary>Declares that this implementation supplies no metering chapter.</summary>
    /// <param name="Metering">Unchanged; callers must ignore this value when the procedure returns false.</param>
    /// <returns>False; this chapter is not supplied.</returns>
    procedure GetMetering(var Metering: JsonObject): Boolean
    begin
        exit(false);
    end;

    /// <summary>Supplies the related chapter for this message type.</summary>
    /// <param name="Related">Out: the chapter built by Storage Contract Parts ori.</param>
    /// <returns>True; the chapter was supplied.</returns>
    procedure GetRelated(var Related: JsonArray): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Related := ContractParts.GetRelated('DataExchange.Entry.Process');
        exit(true);
    end;

    /// <summary>Declares that this implementation supplies no workflow chapter.</summary>
    /// <param name="Workflow">Unchanged; callers must ignore this value when the procedure returns false.</param>
    /// <returns>False; this chapter is not supplied.</returns>
    procedure GetWorkflow(var Workflow: JsonObject): Boolean
    var
        Guide: Codeunit "Storage Contract Guide ori";
    begin
        exit(Guide.GetWorkflow('DataExchange.Entry.Process', Workflow));
    end;

    /// <summary>Returns the recorded English examples for this message type.</summary>
    /// <param name="Examples">Out: recorded request and answer pairs.</param>
    /// <returns>True when recorded examples are available.</returns>
    procedure GetExamples(var Examples: JsonArray): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
        Guide: Codeunit "Storage Contract Guide ori";
    begin
        Examples := ContractParts.GetExamples('DataExchange.Entry.Process');
        Guide.PrependSuccessExample('DataExchange.Entry.Process', Examples);
        exit(Examples.Count() > 0);
    end;

    /// <summary>Summarizes the operation.</summary>
    /// <param name="Overview">Out: the overview in the current language.</param>
    /// <returns>True; the chapter was supplied.</returns>
    procedure GetOverview(var Overview: Text): Boolean
    var
        OverviewLbl: Label 'Runs the mapping codeunits of the entry definition (Process Data Exch.) and returns targets with the inserted and modified record counts and up to 100 record SystemIds per table.', Locked = true;
    begin
        Overview := OverviewLbl;
        exit(true);
    end;

    /// <summary>Explains the rules and limits of the operation.</summary>
    /// <param name="Notes">Out: the notes in the current language.</param>
    /// <returns>True; the chapter was supplied.</returns>
    procedure GetNotes(var Notes: Text): Boolean
    var
        NotesLbl: Label 'Processing accepts only codeunits with no table requirement or Data Exch. (table 1220). Table-typed journal mappings, including payroll mappings, must be run from their Business Central page. A mapping error rolls back the whole processing and is answered as an error; the entry stays for another attempt. Outside Omit Commit and an open write transaction, a failure after mapping starts reports a Failed event after rollback. Refusals before mapping report no event. A completed line with other mapped lines remaining reports PartlyProcessed; Processed means no mapped line remains. Each line definition with mappings is processed once. A run with mappingLineDef records that line as completed; a completed line is refused and nextStep names the lines that remain. After a line has completed, a call without mappingLineDef is refused as well. When no mapped line remains, the entry is marked as processed and every call is refused; import the file again to process it again. On an entry with no completed line, a call without mappingLineDef (or with a blank one) runs every mapping and marks the entry. mappingLineDef is refused while another mapped line definition has no code. The Data Handling Codeunit of the definition runs on every accepted call, so it runs again for each line. A mapping codeunit that calls Commit itself is outside the rollback. Mappings to the intermediate table belong to the incoming document path (Storage.Upload.CommitToRecord with dataExchangeType). The counts compare the target tables before and after the run, so writes by other sessions at the same time can be counted too. Only a Bifröst entry created by you is accepted: an entry without the Bifröst marker (for example one Business Central created itself) or one another user created is answered RecordNotFound exactly like an unknown entry number.', Locked = true;
    begin
        Notes := NotesLbl;
        exit(true);
    end;

    /// <summary>Classifies the message direction for Foundation.</summary>
    /// <returns>The direction of the operation.</returns>
    procedure GetMessageDirection(): Enum "Msg Direction ori"
    begin
        exit(Enum::"Msg Direction ori"::Inbound);
    end;

    /// <summary>Validates the request and the entry, then applies the mappings; a mapping error propagates and rolls back the processing.</summary>
    /// <param name="Argument">The licensed request; receives the response.</param>
    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    var
        Reader: Codeunit "Storage Request Reader ori";
        Worker: Codeunit "DataExch Entry Proc Impl ori";
        LastErrorCode: Text;
        LastErrorText: Text;
        LastErrorCallStack: Text;
        UnknownOutcomeNextStepTxt: Label 'The call may have saved changes before this error. Read the record state before you repeat the call.', Comment = 'is-IS=Kallið gæti hafa vistað breytingar á undan þessari villu. Lestu stöðu færslunnar áður en þú endurtekur kallið.';
    begin
        Argument.AssertVersion1();
        Argument.AssertIsLicensed();
        // A non-object request is refused here, before the worker reads it with GetRequestJson.
        if not Reader.ReadMutationRequest(Argument) then begin
            Reader.RespondIfErrors(Argument);
            exit;
        end;
        // Transaction ownership stays with a playbook group or another caller with open writes.
        if Argument."Omit Commit" or Database.IsInWriteTransaction() then begin
            Codeunit.Run(Codeunit::"DataExch Entry Proc Impl ori", Argument);
            exit;
        end;
        if not Worker.Run(Argument) then begin
            LastErrorCode := GetLastErrorCode();
            LastErrorText := GetLastErrorText();
            LastErrorCallStack := GetLastErrorCallStack();
            Worker.ReportFailure(LastErrorCode, LastErrorCallStack);
            if LastErrorCode = 'DB:RecordChanged' then
                Argument.SetErrorContext('', '', UnknownOutcomeNextStepTxt);
            Error('%1', LastErrorText);
        end;
    end;

    /// <summary>Reports a started mapping after its isolated work has rolled back, without exposing file values.</summary>
    /// <param name="LastErrorCode">The original platform error code.</param>
    /// <param name="LastErrorCallStack">The original call stack, used only in telemetry.</param>
    procedure ReportFailure(LastErrorCode: Text; LastErrorCallStack: Text)
    var
        DataExch: Record "Data Exch.";
        MappingFailedLbl: Label 'The mapping of definition %1 failed for entry %2. Error code: %3', Comment = '%1 = definition, %2 = entry number, %3 = error code||is-IS=Vörpun skilgreiningar %1 mistókst fyrir færslu %2. Villukóði: %3';
        MappingFailedTelemetryLbl: Label 'Data Exchange entry processing failed.', Locked = true;
    begin
        if not MappingStarted then
            exit;
        Session.LogMessage('ATT342', MappingFailedTelemetryLbl, Verbosity::Error, DataClassification::SystemMetadata, TelemetryScope::ExtensionPublisher, 'ErrorCode', LastErrorCode, 'CallStack', LastErrorCallStack);
        if DataExch.Get(MappingEntryNo) then
            EventReporter.ImportFinished(DataExch, 'Failed', StrSubstNo(MappingFailedLbl, MappingDefinition, MappingEntryNo, LastErrorCode));
    end;

    local procedure ProcessEntry(var Argument: Record "Message Argument ori")
    var
        DataExch: Record "Data Exch.";
        EntryLink: Record "DataExch Entry Link ori";
        ImportMgt: Codeunit "DataExch Import Mgt ori";
        Reader: Codeunit "Storage Request Reader ori";
        RequestMgt: Codeunit "Storage Request Mgt ori";
        RequestJson: JsonObject;
        DataObject: JsonObject;
        Counts: Dictionary of [Integer, Integer];
        Remaining: List of [Code[20]];
        LineDefCode: Code[20];
        AnyCompleted: Boolean;
        ErrorCode: Enum "Bifrost Error Code ori";
        LineDefText: Text;
        ErrorText: Text;
        Expected: Text;
        NextStep: Text;
        ParameterName: Text;
        ReceivedValue: Text;
        StartTime: DateTime;
        EntryNo: Integer;
        EntryNotFoundErr: Label 'Data Exch. entry %1 was not found.', Comment = '%1 = entry number||is-IS=Gagnaskiptafærsla %1 fannst ekki.';
        EntryExpectedLbl: Label 'an existing entry number', Comment = 'is-IS=númer fyrirliggjandi færslu';
        ChooseEntryLbl: Label 'Use an entryNo returned by DataExchange.Import.Run or DataExchange.Entry.List.', Comment = 'is-IS=Notaðu entryNo sem DataExchange.Import.Run eða DataExchange.Entry.List skilar.';
        PositiveErr: Label 'Parameter "entryNo" must be greater than 0.', Comment = 'is-IS=Færibreytan "entryNo" verður að vera stærri en 0.';
        AlreadyProcessedErr: Label 'Data Exch. entry %1 has already been processed.', Comment = '%1 = entry number||is-IS=Gagnaskiptafærsla %1 hefur þegar verið unnin.';
        UnprocessedExpectedLbl: Label 'an entry that has not been processed', Comment = 'is-IS=færsla sem hefur ekki verið unnin';
        ImportAgainLbl: Label 'Import the file again with DataExchange.Import.Run to process it again.', Comment = 'is-IS=Flyttu skrána inn aftur með DataExchange.Import.Run til að vinna hana aftur.';
        IncomingErr: Label 'Data Exch. entry %1 belongs to incoming document %2.', Comment = '%1 = entry number, %2 = incoming document entry number||is-IS=Gagnaskiptafærsla %1 tilheyrir skjali í innleið %2.';
        IncomingExpectedLbl: Label 'an entry that is not part of an incoming document', Comment = 'is-IS=færsla sem er ekki hluti af skjali í innleið';
        IncomingNextStepLbl: Label 'Process the incoming document with Incoming.Document.Process.', Comment = 'is-IS=Vinndu skjalið í innleið með Incoming.Document.Process.';
        LineProcessedErr: Label 'Line definition %1 of Data Exch. entry %2 has already been processed.', Comment = '%1 = line definition code, %2 = entry number||is-IS=Línuskilgreining %1 í gagnaskiptafærslu %2 hefur þegar verið unnin.';
        PartlyProcessedErr: Label 'Data Exch. entry %1 has processed line definitions, so every mapping cannot be run again.', Comment = '%1 = entry number||is-IS=Línuskilgreiningar hafa verið unnar í gagnaskiptafærslu %1, svo ekki er hægt að keyra allar varpanir aftur.';
        UnprocessedLineExpectedLbl: Label 'a line definition that has not been processed', Comment = 'is-IS=línuskilgreining sem hefur ekki verið unnin';
        RemainingLinesLbl: Label 'Send mappingLineDef with a line definition that is still to be processed: %1.', Comment = '%1 = comma-separated line definition codes||is-IS=Sendu mappingLineDef með línuskilgreiningu sem á eftir að vinna: %1.';
        BlankLineErr: Label 'Data Exchange definition %1 has a mapped line definition without a code, so line definitions cannot be processed one at a time.', Comment = '%1 = definition code||is-IS=Skilgreining gagnaskipta %1 hefur varpaða línuskilgreiningu án kóða og því er ekki hægt að vinna eina línuskilgreiningu í einu.';
        BlankLineExpectedLbl: Label 'a code on every mapped line definition', Comment = 'is-IS=kóði á hverri varpaðri línuskilgreiningu';
        BlankLineCodeLbl: Label 'Give that line definition a code in Business Central.', Comment = 'is-IS=Gefðu þeirri línuskilgreiningu kóða í Business Central.';
        BlankLineCodeOrOmitLbl: Label 'Give that line definition a code in Business Central, or omit mappingLineDef and run every mapping on the fresh entry.', Comment = 'is-IS=Gefðu þeirri línuskilgreiningu kóða í Business Central eða slepptu mappingLineDef og keyrðu allar varpanir á óunnu færslunni.';
    begin
        RequestJson := Argument.GetRequestJson();
        if Reader.ReadInteger(Argument, RequestJson, 'entryNo', true, EntryNo) then
            if EntryNo < 1 then
                Argument.AddError("Bifrost Error Code ori"::InvalidParameter, PositiveErr, 'entryNo', Format(EntryNo, 0, 9), EntryExpectedLbl, ChooseEntryLbl);
        Reader.ReadMutationText(Argument, RequestJson, 'mappingLineDef', false, 20, LineDefText);
        if Reader.RespondIfErrors(Argument) then
            exit;
        if Reader.RespondIfTablePermissionDenied(Argument, Database::"Data Exch.", false) then
            exit;
        DataExch.ReadIsolation := IsolationLevel::UpdLock;
        // Another user's entry and an entry without the Bifröst marker are answered as unknown (#276).
        if not (DataExch.Get(EntryNo) and ImportMgt.IsCallerEntry(DataExch)) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(EntryNotFoundErr, EntryNo), 'entryNo', Format(EntryNo, 0, 9), EntryExpectedLbl, ChooseEntryLbl);
            exit;
        end;
        ImportMgt.CheckSelectedImportDefinition(Argument, DataExch."Data Exch. Def Code", 'entryNo', Format(EntryNo, 0, 9));
        if Reader.RespondIfErrors(Argument) then
            exit;
        if DataExch."Incoming Entry No." <> 0 then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(IncomingErr, EntryNo, DataExch."Incoming Entry No."), 'entryNo', Format(EntryNo, 0, 9), IncomingExpectedLbl, IncomingNextStepLbl);
            exit;
        end;
        EntryLink.SetLoadFields(Processed);
        if EntryLink.Get(EntryNo) then
            if EntryLink.Processed then begin
                Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(AlreadyProcessedErr, EntryNo), 'entryNo', Format(EntryNo, 0, 9), UnprocessedExpectedLbl, ImportAgainLbl);
                exit;
            end;
        // A blank value converts to an empty code, which means omitted.
        LineDefCode := CopyStr(LineDefText, 1, MaxStrLen(LineDefCode));
        AnyCompleted := ImportMgt.FindRemainingLines(EntryNo, DataExch."Data Exch. Def Code", Remaining);
        if AnyCompleted and (Remaining.Count() = 0) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(AlreadyProcessedErr, EntryNo), 'entryNo', Format(EntryNo, 0, 9), UnprocessedExpectedLbl, ImportAgainLbl);
            exit;
        end;
        // A mapped line without a code cannot be named, so no line may run alone beside it.
        if Remaining.Contains('') and (AnyCompleted or ((LineDefCode <> '') and (Remaining.Count() > 1))) then begin
            NextStep := BlankLineCodeOrOmitLbl;
            if AnyCompleted then
                NextStep := BlankLineCodeLbl;
            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(BlankLineErr, DataExch."Data Exch. Def Code"), 'mappingLineDef', LineDefText, BlankLineExpectedLbl, NextStep);
            exit;
        end;
        if AnyCompleted then begin
            if LineDefCode = '' then begin
                Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(PartlyProcessedErr, EntryNo), 'mappingLineDef', LineDefText, UnprocessedLineExpectedLbl, StrSubstNo(RemainingLinesLbl, JoinCodes(Remaining)));
                exit;
            end;
            if ImportMgt.IsLineCompleted(EntryNo, LineDefCode) then begin
                Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(LineProcessedErr, LineDefCode, EntryNo), 'mappingLineDef', LineDefText, UnprocessedLineExpectedLbl, StrSubstNo(RemainingLinesLbl, JoinCodes(Remaining)));
                exit;
            end;
        end;
        if ImportMgt.FindProcessBlocker(DataExch, LineDefCode, ErrorCode, ErrorText, Expected, NextStep) then begin
            ParameterName := 'entryNo';
            ReceivedValue := Format(EntryNo, 0, 9);
            if LineDefCode <> '' then begin
                ParameterName := 'mappingLineDef';
                ReceivedValue := LineDefText;
            end;
            Argument.RespondWithError(ErrorCode, ErrorText, ParameterName, ReceivedValue, Expected, NextStep);
            exit;
        end;
        ImportMgt.SnapshotTargets(DataExch, LineDefCode, Counts, StartTime);
        // These globals survive an isolated Run rollback; refusals above never start mapping.
        MappingEntryNo := EntryNo;
        MappingDefinition := DataExch."Data Exch. Def Code";
        MappingStarted := true;
        ImportMgt.RunMappings(DataExch, LineDefCode);
        if LineDefCode <> '' then begin
            ImportMgt.RecordCompletedLine(EntryNo, LineDefCode);
            ImportMgt.FindRemainingLines(EntryNo, DataExch."Data Exch. Def Code", Remaining);
        end else
            Clear(Remaining);
        if Remaining.Count() = 0 then
            ImportMgt.MarkProcessed(EntryNo);
        DataObject.Add('entryNo', EntryNo);
        DataObject.Add('dataExchDefCode', DataExch."Data Exch. Def Code");
        if LineDefCode <> '' then
            DataObject.Add('mappingLineDef', LineDefText);
        ImportMgt.BuildProcessResult(DataExch, LineDefCode, Counts, StartTime, true, DataObject);
        if Remaining.Count() = 0 then
            EventReporter.ImportFinished(DataExch, 'Processed', '')
        else
            EventReporter.ImportFinished(DataExch, 'PartlyProcessed', '');
        RequestMgt.RespondSuccess(Argument, DataObject);
    end;

    local procedure JoinCodes(Codes: List of [Code[20]]) Joined: Text
    var
        LineDefCode: Code[20];
    begin
        foreach LineDefCode in Codes do begin
            if Joined <> '' then
                Joined += ', ';
            Joined += LineDefCode;
        end;
    end;

    var
        EventReporter: Codeunit "Storage Event Reporter ori";
        MappingStarted: Boolean;
        MappingEntryNo: Integer;
        MappingDefinition: Code[20];
}
