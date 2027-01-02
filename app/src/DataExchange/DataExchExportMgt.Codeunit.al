namespace Origo.Bifrost.Attachments;

using Microsoft.Bank.BankAccount;
using Microsoft.Bank.Payment;
using Microsoft.Finance.GeneralLedger.Journal;
using Origo.Bifrost;
using System.IO;
using System.Reflection;
using System.Text;
using System.Utilities;

/// <summary>
/// The export engine behind <c>DataExchange.Export.Run</c> (Generic Export definitions) and
/// <c>DataExchange.PaymentExport.Run</c> (the base application's payment export of a journal batch),
/// plus the delivery of a produced file to storage or inline, which <c>DataExchange.Definition.Export</c>
/// shares.
/// </summary>
/// <remarks>
/// A generic export runs the standard steps of the definition (data handling, validation, pre-mapping,
/// mapping, post-mapping and the writer) in the caller's transaction. The definition's external data
/// handling step, which would download the file to a browser, is replaced by the storage or inline
/// delivery. Every check runs before the first write; a problem that shows only after a write (inline
/// size, storage write failure) is raised with the collected errors so all writes roll back.
/// </remarks>
codeunit 10035140 "DataExch Export Mgt ori"
{
    Access = Internal;

    var
        MissingValueLbl: Label '(missing)', Comment = 'is-IS=(vantar)';
        DefinitionNotFoundErr: Label 'Data Exchange definition %1 was not found.', Comment = '%1 = definition code||is-IS=Skilgreining gagnaskipta %1 fannst ekki.';
        ExportDefinitionExpectedLbl: Label 'an existing Generic Export definition', Comment = 'is-IS=fyrirliggjandi skilgreining fyrir almennan útflutning (Generic Export)';
        SelectExportDefinitionLbl: Label 'Call DataExchange.Definition.List with direction Export and use the exact code of a Generic Export definition.', Comment = 'is-IS=Kallaðu á DataExchange.Definition.List með direction Export og notaðu nákvæman kóða skilgreiningar fyrir almennan útflutning (Generic Export).';
        ImportDefinitionErr: Label 'Data Exchange definition %1 is an import definition and cannot export records.', Comment = '%1 = definition code||is-IS=Skilgreining gagnaskipta %1 er innflutningsskilgreining og getur ekki flutt út færslur.';
        PaymentDefinitionErr: Label 'Data Exchange definition %1 is a payment export definition. Payment files are exported from a payment journal batch.', Comment = '%1 = definition code||is-IS=Skilgreining gagnaskipta %1 er skilgreining fyrir útflutning greiðslna. Greiðsluskrár eru fluttar út úr greiðslubók.';
        PaymentDefinitionNextStepLbl: Label 'Export the payment journal batch with DataExchange.PaymentExport.Run.', Comment = 'is-IS=Fluttu greiðslubókina út með DataExchange.PaymentExport.Run.';
        NoExportMappingErr: Label 'Data Exchange definition %1 has no mapping that names a source table.', Comment = '%1 = definition code||is-IS=Skilgreining gagnaskipta %1 hefur enga vörpun sem tilgreinir upprunatöflu.';
        NoExportMappingLineErr: Label 'Data Exchange definition %1 has no mapping for line definition %2.', Comment = '%1 = definition code, %2 = line definition code||is-IS=Skilgreining gagnaskipta %1 hefur enga vörpun fyrir línuskilgreiningu %2.';
        ExportMappingExpectedLbl: Label 'a definition with a Data Exch. Mapping to the source table', Comment = 'is-IS=skilgreining með gagnaskiptavörpun á upprunatöfluna';
        AddExportMappingLbl: Label 'Add a mapping to the definition, or call DataExchange.Definition.Get to see its line definitions and mappings.', Comment = 'is-IS=Bættu vörpun við skilgreininguna eða kallaðu á DataExchange.Definition.Get til að sjá línuskilgreiningar hennar og varpanir.';
        NoWriterErr: Label 'Data Exchange definition %1 has neither a writing codeunit nor a writing XMLport, so no file can be written with it.', Comment = '%1 = definition code||is-IS=Skilgreining gagnaskipta %1 hefur hvorki kóðaeiningu né XMLport til skriftar og því er ekki hægt að skrifa skrá með henni.';
        WriterExpectedLbl: Label 'a definition with a Reading/Writing Codeunit or Reading/Writing XMLport', Comment = 'is-IS=skilgreining með kóðaeiningu eða XMLport til lestrar og skriftar';
        CompleteDefinitionLbl: Label 'Complete the definition, for example by installing it with DataExchange.Definition.Import, and retry.', Comment = 'is-IS=Ljúktu við skilgreininguna, til dæmis með því að setja hana upp með DataExchange.Definition.Import, og reyndu aftur.';
        TableMismatchErr: Label 'Table %1 is not the source table of definition %2, which exports table %3.', Comment = '%1 = requested table id, %2 = definition code, %3 = mapping table id||is-IS=Tafla %1 er ekki upprunatafla skilgreiningar %2, sem flytur út töflu %3.';
        TableMismatchExpectedLbl: Label 'table %1', Comment = '%1 = table id||is-IS=tafla %1';
        TableMismatchNextStepLbl: Label 'Send the table of the definition mapping, or omit tableId and tableName to use it.', Comment = 'is-IS=Sendu töflu skilgreiningarvörpunarinnar, eða slepptu tableId og tableName til að nota hana.';
        UnknownTableErr: Label 'Table %1 does not exist.', Comment = '%1 = table id or name||is-IS=Tafla %1 er ekki til.';
        SourceRequiredErr: Label 'Name the records to export with tableId or tableName (and an optional tableView), or with recordIds.', Comment = 'is-IS=Tilgreindu færslurnar sem á að flytja út með tableId eða tableName (og valfrjálsu tableView), eða með recordIds.';
        SourceExpectedLbl: Label 'tableId or tableName, or recordIds', Comment = 'is-IS=tableId eða tableName, eða recordIds';
        SourceNextStepLbl: Label 'Send tableId 18 with tableView WHERE(No.=FILTER(10000..30000)), for example, or a recordIds array of SystemIds.', Comment = 'is-IS=Sendu til dæmis tableId 18 með tableView WHERE(No.=FILTER(10000..30000)) eða fylkið recordIds með SystemId-gildum.';
        ViewAndIdsErr: Label 'Send either tableView or recordIds, not both.', Comment = 'is-IS=Sendu annaðhvort tableView eða recordIds, ekki hvort tveggja.';
        ViewAndIdsExpectedLbl: Label 'one record selection', Comment = 'is-IS=eitt val á færslum';
        ViewAndIdsNextStepLbl: Label 'Remove tableView to export the listed records, or remove recordIds to export the filtered records.', Comment = 'is-IS=Fjarlægðu tableView til að flytja út skráðar færslur, eða fjarlægðu recordIds til að flytja út síaðar færslur.';
        RecordIdsFormatErr: Label 'Parameter "recordIds" must be an array of 1 to 1000 SystemId strings.', Comment = 'is-IS=Færibreytan "recordIds" verður að vera fylki með 1 til 1000 SystemId-strengjum.';
        RecordIdsExpectedLbl: Label 'an array of SystemId GUID strings', Comment = 'is-IS=fylki með SystemId GUID-strengjum';
        RecordIdsNextStepLbl: Label 'Send the SystemIds returned by Data.Records.Get, at most 1000 per call.', Comment = 'is-IS=Sendu SystemId-gildin sem Data.Records.Get skilar, mest 1000 í hverju kalli.';
        LineFiltersExpectedLbl: Label 'an array of {"lineDef": "...", "tableView": "..."}', Comment = 'is-IS=fylki af {"lineDef": "...", "tableView": "..."}';
        LineFiltersNextStepLbl: Label 'Send for example [{"lineDef":"HEADER","tableView":"WHERE(No.=FILTER(103035))"}], or leave lineFilters out.', Comment = 'is-IS=Sendu til dæmis [{"lineDef":"HEADER","tableView":"WHERE(No.=FILTER(103035))"}], eða slepptu lineFilters.';
        NoRecordsErr: Label 'No records of table %1 match the selection, so there is nothing to export.', Comment = '%1 = table id||is-IS=Engar færslur í töflu %1 passa við valið og því er ekkert að flytja út.';
        NoRecordsExpectedLbl: Label 'at least one matching record', Comment = 'is-IS=að minnsta kosti ein færsla sem passar';
        NoRecordsNextStepLbl: Label 'Widen the tableView, then retry.', Comment = 'is-IS=Víkkaðu tableView og reyndu svo aftur.';
        NoRecordIdsNextStepLbl: Label 'Check the recordIds: send SystemIds of existing records in the table, then retry.', Comment = 'is-IS=Athugaðu recordIds: sendu SystemId-gildi færslna sem eru til í töflunni og reyndu svo aftur.';
        DeliveryRequiredErr: Label 'Choose where the file goes: storageCode with path or folderPath, or inline true.', Comment = 'is-IS=Veldu hvert skráin fer: storageCode með path eða folderPath, eða inline true.';
        DeliveryExpectedLbl: Label 'storageCode, or inline true', Comment = 'is-IS=storageCode, eða inline true';
        DeliveryNextStepLbl: Label 'Send storageCode (find it with Storage.Account.List), or inline true for a file of at most 1 MB.', Comment = 'is-IS=Sendu storageCode (finndu hann með Storage.Account.List), eða inline true fyrir skrá sem er mest 1 MB.';
        PathAndFolderErr: Label 'Send either path or folderPath, not both.', Comment = 'is-IS=Sendu annaðhvort path eða folderPath, ekki hvort tveggja.';
        PathAndFolderExpectedLbl: Label 'path or folderPath', Comment = 'is-IS=path eða folderPath';
        PathAndFolderNextStepLbl: Label 'Send path for an exact file path, or folderPath to let the file name be chosen.', Comment = 'is-IS=Sendu path fyrir nákvæma skráarslóð, eða folderPath til að láta velja skráarheitið.';
        PathWithoutStorageErr: Label 'Parameter "%1" needs storageCode.', Comment = '%1 = parameter||is-IS=Færibreytan "%1" þarf storageCode.';
        InlineTooLargeErr: Label 'The file is %1 bytes; inline delivery is limited to %2 bytes (1 MB). Nothing was changed.', Comment = '%1 = size, %2 = limit||is-IS=Skráin er %1 bæti; innfelld afhending er takmörkuð við %2 bæti (1 MB). Engu var breytt.';
        InlineLimitExpectedLbl: Label 'at most 1048576 bytes', Comment = 'is-IS=í mesta lagi 1048576 bæti';
        UseStorageDeliveryLbl: Label 'Send storageCode with path or folderPath and read the file with Storage.File.Get, or omit inline.', Comment = 'is-IS=Sendu storageCode með path eða folderPath og lestu skrána með Storage.File.Get, eða slepptu inline.';
        StorageWriteFailedErr: Label 'The file could not be written to storage, so the export was rolled back: %1', Comment = '%1 = connector error||is-IS=Ekki tókst að skrifa skrána í geymslu og því var útflutningurinn afturkallaður: %1';
        StorageWriteNextStepLbl: Label 'Check the storage connection and the path, then retry.', Comment = 'is-IS=Athugaðu geymslutenginguna og slóðina og reyndu svo aftur.';
        EmptyFileErr: Label 'The writer of definition %1 produced no file content.', Comment = '%1 = definition code||is-IS=Ritari skilgreiningar %1 bjó ekki til neitt skráarinnihald.';
        StepExpectedLbl: Label 'a definition whose mapping and writer steps run without a client', Comment = 'is-IS=skilgreining þar sem varpanir og skriftaraðgerðir keyra án biðlara';
        StepNextStepLbl: Label 'A step of the export (mapping or writer) failed. Check the line definitions, the Data Line Tag of the header line and the mappings with DataExchange.Definition.Get, or export this definition from the Business Central page.', Comment = 'is-IS=Skref útflutnings (varpanir eða skriftaraðgerð) mistókst. Athugaðu línuskilgreiningar, Data Line Tag í haus og varpanir með DataExchange.Definition.Get eða flyttu skilgreininguna út af Business Central síðu.';
        EmptyFileNextStepLbl: Label 'Check the column definitions and field mappings with DataExchange.Definition.Get.', Comment = 'is-IS=Athugaðu dálkaskilgreiningar og reitavarpanir með DataExchange.Definition.Get.';
        TemplateNotFoundErr: Label 'Journal template %1 was not found.', Comment = '%1 = template name||is-IS=Bókarsniðmát %1 fannst ekki.';
        TemplateExpectedLbl: Label 'an existing payment journal template', Comment = 'is-IS=fyrirliggjandi sniðmát greiðslubókar';
        TemplateNextStepLbl: Label 'Read the journal templates with Data.Records.Get on Gen. Journal Template and send the exact template name.', Comment = 'is-IS=Lestu bókarsniðmátin með Data.Records.Get á Gen. Journal Template og sendu nákvæmt heiti sniðmátsins.';
        BatchNotFoundErr: Label 'Journal batch %1 %2 was not found.', Comment = '%1 = template name, %2 = batch name||is-IS=Bókarkeyrsla %1 %2 fannst ekki.';
        BatchExpectedLbl: Label 'an existing payment journal template and batch', Comment = 'is-IS=fyrirliggjandi sniðmát og keyrsla greiðslubókar';
        BatchNextStepLbl: Label 'Read the journal batches with Data.Records.Get on Gen. Journal Batch and send the exact template and batch names.', Comment = 'is-IS=Lestu bókarkeyrslurnar með Data.Records.Get á Gen. Journal Batch og sendu nákvæm heiti sniðmáts og keyrslu.';
        NothingToExportErr: Label 'Journal batch %1 %2 has no lines to export.', Comment = '%1 = template name, %2 = batch name||is-IS=Bókarkeyrsla %1 %2 hefur engar línur til að flytja út.';
        LinesExpectedLbl: Label 'a batch with payment lines', Comment = 'is-IS=keyrsla með greiðslulínum';
        LinesNextStepLbl: Label 'Create the payment lines, for example with Suggest Vendor Payments, then retry.', Comment = 'is-IS=Búðu til greiðslulínurnar, til dæmis með Leggja til greiðslur lánardrottna, og reyndu svo aftur.';
        BankRequiredErr: Label 'The lines of journal batch %1 %2 must have a bank account as balancing account with a payment export format.', Comment = '%1 = template name, %2 = batch name||is-IS=Línur bókarkeyrslu %1 %2 verða að hafa bankareikning sem mótreikning með sniði fyrir útflutning greiðslna.';
        AlreadyExportedErr: Label 'Journal batch %1 %2 is already exported to a payment file: line no. %3. Nothing was exported.', Comment = '%1 = template name, %2 = batch name, %3 = journal line numbers||is-IS=Bókarkeyrsla %1 %2 hefur þegar verið flutt út í greiðsluskrá: línunr. %3. Ekkert var flutt út.';
        AlreadyExportedExpectedLbl: Label 'reExport true to export lines that are already exported', Comment = 'is-IS=reExport true til að flytja út línur sem þegar hafa verið fluttar út';
        AlreadyExportedNextStepLbl: Label 'Set reExport=true to export again; a new payment file is created. Check first that the bank has not received the earlier file.', Comment = 'is-IS=Stilltu reExport=true til að flytja út aftur; ný greiðsluskrá verður til. Gakktu fyrst úr skugga um að bankinn hafi ekki fengið fyrri skrána.';
        MoreLinesTok: Label ', +%1', Comment = '%1 = number of further lines', Locked = true;
        BankExpectedLbl: Label 'a balancing bank account with Payment Export Format', Comment = 'is-IS=mótbankareikningur með sniði fyrir útflutning greiðslna (Payment Export Format)';
        BankNextStepLbl: Label 'Set Bal. Account Type Bank Account on the lines and a Payment Export Format on the bank account, then retry.', Comment = 'is-IS=Settu mótreikningsgerðina Bankareikningur á línurnar og snið fyrir útflutning greiðslna á bankareikninginn og reyndu svo aftur.';
        NoPaymentFileErr: Label 'The payment export of bank account %1 did not hand a file over. Its export codeunit writes the file in a way Bifröst cannot capture.', Comment = '%1 = bank account no.||is-IS=Útflutningur greiðslna bankareiknings %1 skilaði engri skrá. Útflutningskóðaeining hans skrifar skrána á hátt sem Bifröst getur ekki gripið.';
        NoPaymentFileExpectedLbl: Label 'the SEPA credit transfer export or a Data Exchange payment export', Comment = 'is-IS=SEPA-útflutningur millifærslna eða útflutningur greiðslna með gagnaskiptum';
        NoPaymentFileNextStepLbl: Label 'Use a payment export format whose processing codeunit is SEPA CT-Export File or empty, or export the batch in the Payment Journal page.', Comment = 'is-IS=Notaðu útflutningssnið þar sem vinnslukóðaeiningin er SEPA CT-Export File eða tóm, eða fluttu keyrsluna út á síðunni Greiðslubók.';
        JournalNameErr: Label 'Parameter "%1" must be a journal name of at most 10 characters in its canonical uppercase spelling.', Comment = '%1 = parameter||is-IS=Færibreytan "%1" verður að vera heiti bókar, mest 10 stafir, í stöðluðum hástöfum.';
        JournalNameExpectedLbl: Label 'an uppercase name of at most 10 characters', Comment = 'is-IS=heiti með hástöfum, mest 10 stafir';
        JournalNameNextStepLbl: Label 'Send the name exactly as Data.Records.Get returns it.', Comment = 'is-IS=Sendu heitið nákvæmlega eins og Data.Records.Get skilar því.';

    /// <summary>Runs <c>DataExchange.Export.Run</c>: exports the selected records with a Generic Export definition and delivers the file.</summary>
    /// <param name="Argument">The request; receives the response.</param>
    procedure RunGenericExport(var Argument: Record "Message Argument ori")
    var
        DataExchDef: Record "Data Exch. Def";
        DataExchMapping: Record "Data Exch. Mapping";
        DataExch: Record "Data Exch.";
        StorageSetup: Record "Storage Setup ori";
        ImportMgt: Codeunit "DataExch Import Mgt ori";
        RequestMgt: Codeunit "Storage Request Mgt ori";
        Reader: Codeunit "Storage Request Reader ori";
        TempBlob: Codeunit "Temp Blob";
        SourceRef: RecordRef;
        Connector: Interface "Storage Connector ori";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        RecordIdsToken: JsonToken;
        RecordIds: List of [Guid];
        FilterLines: List of [Code[20]];
        FilterViews: List of [Text];
        TableFilters: Dictionary of [Integer, Text];
        DefCode: Code[20];
        LineDefText: Text;
        FileName: Text;
        Path: Text;
        TableView: Text;
        TableId: Integer;
        TableParameter: Text;
        FolderPath: Text;
        RecordCount: Integer;
        HasStorage: Boolean;
        Inline: Boolean;
        Staged: Boolean;
        HasLineFilters: Boolean;
        HasRecordIds: Boolean;
        ContentType: Text;
        EmptyGuid: Guid;
        InteractiveWriterErr: Label 'Definition %1 uses XMLport %2, which requires an interactive Business Central client.', Comment = '%1 = definition code, %2 = writer id||is-IS=Skilgreining %1 notar XMLport %2 sem krefst gagnvirks Business Central biðlara.';
        HeadlessWriterLbl: Label 'a writer that supports background execution', Comment = 'is-IS=skriftaraðgerð sem styður keyrslu í bakgrunni';
        HeadlessWriterNextLbl: Label 'Export this definition from the Business Central page, or configure a writer that does not open client dialogs.', Comment = 'is-IS=Flyttu skilgreininguna út af Business Central síðu eða stilltu skriftaraðgerð sem opnar ekki glugga í biðlara.';
    begin
        RequestJson := Argument.GetRequestJson();
        // Phase 1: the definition and the file name.
        Reader.ReadMutationCode(Argument, RequestJson, 'dataExchDefCode', DefCode);
        if Reader.ReadMutationText(Argument, RequestJson, 'fileName', false, MaxStrLen(DataExch."File Name"), FileName) then
            if FileName <> '' then
                Reader.CheckFileName(Argument, FileName);
        // Read all independent request fields before returning collected problems.
        Reader.ReadMutationText(Argument, RequestJson, 'lineDef', false, 20, LineDefText);
        ReadSourceTable(Argument, RequestJson, TableId, TableParameter);
        HasRecordIds := ReadRecordIds(Argument, RequestJson, RecordIds);
        HasLineFilters := ReadLineFilters(Argument, RequestJson, FilterLines, FilterViews);
        Reader.ReadText(Argument, RequestJson, 'tableView', false, TableView);
        if RequestJson.Contains('tableView') and RequestJson.Contains('recordIds') then
            Argument.AddError("Bifrost Error Code ori"::InvalidParameter, ViewAndIdsErr, 'tableView', TableView, ViewAndIdsExpectedLbl, ViewAndIdsNextStepLbl);
        if (TableId = 0) and (TableParameter = '') and (RecordIds.Count() = 0) and not HasRecordIds then
            Argument.AddError("Bifrost Error Code ori"::MissingParameter, SourceRequiredErr, 'tableId', MissingValueLbl, SourceExpectedLbl, SourceNextStepLbl);
        if DefCode <> '' then
            CheckExportDefinition(Argument, DefCode, DataExchDef);
        if (FileName = '') and (DataExchDef.Code <> '') then
            FileName := DefaultExportFileName(DataExchDef);
        Staged := RequestJson.Contains('output');
        if Staged then begin
            // An interface must be initialized before it is passed on, even when no storage is used.
            Connector := StorageSetup."Storage Type";
            ReadStagedDelivery(Argument, RequestJson, ContentType);
        end else
            ReadDelivery(Argument, RequestJson, FileName, StorageSetup, Connector, Path, HasStorage, Inline, FolderPath);
        if Reader.RespondIfErrors(Argument) then
            exit;
        if Reader.RespondIfTablePermissionDenied(Argument, Database::"Data Exch.", true) then
            exit;
        if Reader.RespondIfTablePermissionDenied(Argument, Database::"Data Exch. Field", true) then
            exit;
        if FileName = '' then
            FileName := DefaultExportFileName(DataExchDef);
        if HasStorage and (Path = '') then begin
            Path := RequestMgt.CombinedPath(FolderPath, FileName);
            Reader.CheckStoragePath(Argument, StorageSetup, 'path', Path, false);
        end;
        FindExportMapping(Argument, DataExchDef, CopyStr(LineDefText, 1, 20), DataExchMapping);
        if (TableId <> 0) and (DataExchMapping."Table ID" <> 0) and (TableId <> DataExchMapping."Table ID") then
            Argument.AddError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(TableMismatchErr, TableId, DefCode, DataExchMapping."Table ID"), TableParameter, Format(TableId, 0, 9),
                StrSubstNo(TableMismatchExpectedLbl, DataExchMapping."Table ID"), TableMismatchNextStepLbl);
        if (DataExchDef."Reading/Writing Codeunit" = 0) and (DataExchDef."Reading/Writing XMLport" = 0) then
            Argument.AddError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(NoWriterErr, DefCode), 'dataExchDefCode', DefCode, WriterExpectedLbl, WriterNextStep(DataExchDef, CompleteDefinitionLbl));
        CheckWriterDefinition(Argument, DataExchDef, DataExchMapping);
        // With lineFilters the writer check of CheckLineFilters answers for every unsupported writer.
        if (not HasLineFilters) and (not GuiAllowed()) and (DataExchDef."Reading/Writing Codeunit" = 0) and
           (DataExchDef."Reading/Writing XMLport" in [Xmlport::"Export Generic CSV", Xmlport::"Export Generic Fixed Width"])
        then
            Argument.AddError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(InteractiveWriterErr, DefCode, DataExchDef."Reading/Writing XMLport"),
                'dataExchDefCode', DefCode, HeadlessWriterLbl, WriterNextStep(DataExchDef, HeadlessWriterNextLbl));
        if Reader.RespondIfErrors(Argument) then
            exit;
        if Reader.RespondIfTablePermissionDenied(Argument, DataExchMapping."Table ID", false) then
            exit;
        if not CheckLineFilters(Argument, DataExchDef, DataExchMapping, HasLineFilters, FilterLines, FilterViews, TableFilters) then
            exit;
        SourceRef.Open(DataExchMapping."Table ID");
        if RecordIds.Count() > 0 then
            ApplyRecordIds(SourceRef, RecordIds)
        else
            if not ApplyValidatedView(Argument, TableView, SourceRef) then
                exit;
        RecordCount := SourceRef.Count();
        if RecordCount = 0 then begin
            if RecordIds.Count() > 0 then begin
                RequestJson.Get('recordIds', RecordIdsToken);
                Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(NoRecordsErr, SourceRef.Number()), 'recordIds', Reader.TokenText(RecordIdsToken), NoRecordsExpectedLbl, NoRecordIdsNextStepLbl);
            end else
                Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(NoRecordsErr, SourceRef.Number()), 'tableView', TableView, NoRecordsExpectedLbl, NoRecordsNextStepLbl);
            exit;
        end;
        if not CheckLinkedRecords(Argument, DataExchDef, DataExchMapping, SourceRef.GetView(), TableFilters) then
            exit;
        if HasStorage then
            if not CheckDestination(Argument, StorageSetup, Path) then
                exit;

        // Writes start here; a later problem is raised so that every write rolls back.
        CreateExportEntry(DataExch, DataExchMapping, FileName, SourceRef.GetView());
        ImportMgt.InsertLink(DataExch."Entry No.", EmptyGuid, 'DataExchange.Export.Run', StorageSetup.Code, Path);
        InsertTableFilters(DataExch."Entry No.", TableFilters);
        // A step exception is raised with the definition as context and rolls back every write.
        Argument.SetErrorContext('dataExchDefCode', StepExpectedLbl, StepNextStepLbl);
        RunExportSteps(DataExch, DataExchDef, DataExchMapping, TempBlob);
        Argument.ClearErrorContext();
        DeleteTableFilters(DataExch."Entry No.", TableFilters);
        CheckFileContent(Argument, DataExch, TempBlob);

        ResponseJson.Add('entryNo', DataExch."Entry No.");
        ResponseJson.Add('fileName', FileName);
        ResponseJson.Add('dataExchDefCode', DefCode);
        ResponseJson.Add('recordCount', RecordCount);
        if Staged then
            // The staged file is created last, without a commit: a later error rolls it back with the entry.
            StageFile(TempBlob, FileName, ContentType, DataExchDef, ResponseJson)
        else
            Deliver(Argument, TempBlob, StorageSetup, Connector, Path, HasStorage, Inline, true, ResponseJson);
        RequestMgt.RespondSuccess(Argument, ResponseJson);
    end;

    // Every problem of the definition is collected, so the caller can correct them in one round.
    local procedure CheckWriterDefinition(var Argument: Record "Message Argument ori"; DataExchDef: Record "Data Exch. Def"; MainMapping: Record "Data Exch. Mapping")
    var
        CsvWriter: Codeunit "DataExch Csv Writer ori";
        JsonWriter: Codeunit "DataExch Json Writer ori";
        XmlWriter: Codeunit "DataExch Xml Writer ori";
        Problem: Text;
        CsvExpectedLbl: Label 'a definition with File Type Variable Text and a Column Separator, where every line definition has a mapping and a Column Count that covers its columns', Comment = 'is-IS=skilgreining með skráargerðinni (File Type) Variable Text og dálkaskiltákni (Column Separator) þar sem hver línuskilgreining hefur vörpun og dálkafjölda (Column Count) sem nær yfir dálka hennar';
        CsvNextStepLbl: Label 'Correct what the error names in the Data Exchange definition (File Type, Column Separator, mapping or Column Count), then retry. DataExchange.Definition.Get shows the definition.', Comment = 'is-IS=Leiðréttu það sem villan tilgreinir í skilgreiningu gagnaskipta (File Type, Column Separator, vörpun eða Column Count) og reyndu svo aftur. DataExchange.Definition.Get sýnir skilgreininguna.';
        JsonExpectedLbl: Label 'a definition with File Type Json where every line definition has a mapping and every column its own place in the file', Comment = 'is-IS=skilgreining með skráargerðinni (File Type) Json þar sem hver línuskilgreining hefur vörpun og hver dálkur sinn stað í skránni';
        JsonNextStepLbl: Label 'Correct what the error names in the Data Exchange definition (File Type, mapping, or Path and Name of the column), then retry. DataExchange.Definition.Get shows the definition.', Comment = 'is-IS=Leiðréttu það sem villan tilgreinir í skilgreiningu gagnaskipta (File Type, vörpun, eða Path og Name dálksins) og reyndu svo aftur. DataExchange.Definition.Get sýnir skilgreininguna.';
        XmlExpectedLbl: Label 'a definition with File Type Xml, one root line definition, a mapping on every line definition, and Parent Code with a key mapping on the lines of a header', Comment = 'is-IS=skilgreining með skráargerðinni (File Type) Xml, einni rótarlínuskilgreiningu, vörpun á hverri línuskilgreiningu og Parent Code með lykilvörpun á línum hauss';
        XmlNextStepLbl: Label 'Correct what the error names in the Data Exchange definition, then retry. DataExchange.Definition.Get shows the definition; Target Table ID and Target Field ID are set by importing it with DataExchange.Definition.Import.', Comment = 'is-IS=Leiðréttu það sem villan tilgreinir í skilgreiningu gagnaskipta og reyndu svo aftur. DataExchange.Definition.Get sýnir skilgreininguna; Target Table ID og Target Field ID eru stillt með því að flytja hana inn með DataExchange.Definition.Import.';
    begin
        // Without a mapping the line that is run is unknown; FindExportMapping has refused the call.
        if MainMapping."Table ID" = 0 then
            exit;
        case DataExchDef."Reading/Writing Codeunit" of
            Codeunit::"DataExch Json Writer ori":
                foreach Problem in JsonWriter.FindProblems(DataExchDef, MainMapping."Data Exch. Line Def Code") do
                    Argument.AddError("Bifrost Error Code ori"::PreconditionFailed, Problem, 'dataExchDefCode', DataExchDef.Code, JsonExpectedLbl, JsonNextStepLbl);
            Codeunit::"DataExch Csv Writer ori":
                foreach Problem in CsvWriter.FindProblems(DataExchDef, MainMapping."Data Exch. Line Def Code") do
                    Argument.AddError("Bifrost Error Code ori"::PreconditionFailed, Problem, 'dataExchDefCode', DataExchDef.Code, CsvExpectedLbl, CsvNextStepLbl);
            Codeunit::"DataExch Xml Writer ori":
                foreach Problem in XmlWriter.FindProblems(DataExchDef, MainMapping."Data Exch. Line Def Code") do
                    Argument.AddError("Bifrost Error Code ori"::PreconditionFailed, Problem, 'dataExchDefCode', DataExchDef.Code, XmlExpectedLbl, XmlNextStepLbl);
        end;
    end;

    // The key fields of linked headers and lines are compared before any write, so the answer names lineFilters.
    local procedure CheckLinkedRecords(var Argument: Record "Message Argument ori"; DataExchDef: Record "Data Exch. Def"; MainMapping: Record "Data Exch. Mapping"; MainView: Text; TableFilters: Dictionary of [Integer, Text]): Boolean
    var
        Reader: Codeunit "Storage Request Reader ori";
        XmlWriter: Codeunit "DataExch Xml Writer ori";
        ProblemLines: List of [Code[20]];
        Problems: List of [Text];
        Index: Integer;
        LinkedExpectedLbl: Label 'exactly one selected header for every selected line, and a key of its own for every header', Comment = 'is-IS=nákvæmlega einn valinn haus fyrir hverja valda línu og eigin lykill fyrir hvern haus';
        LinkedNextStepLbl: Label 'Select the same documents for the headers and for their lines with lineFilters and tableView, then retry.', Comment = 'is-IS=Veldu sömu skjöl fyrir hausana og línur þeirra með lineFilters og tableView og reyndu svo aftur.';
    begin
        if DataExchDef."Reading/Writing Codeunit" <> Codeunit::"DataExch Xml Writer ori" then
            exit(true);
        Problems := XmlWriter.FindSelectionProblems(MainMapping, MainView, TableFilters, ProblemLines);
        for Index := 1 to Problems.Count() do
            Argument.AddError("Bifrost Error Code ori"::PreconditionFailed, Problems.Get(Index), 'lineFilters', ProblemLines.Get(Index), LinkedExpectedLbl, LinkedNextStepLbl);
        exit(not Reader.RespondIfErrors(Argument));
    end;

    // Names the writer of this app for the file type, or gives the other text when there is none.
    local procedure WriterNextStep(DataExchDef: Record "Data Exch. Def"; OtherNextStep: Text): Text
    var
        CsvWriterNextStepLbl: Label 'Set Reading/Writing Codeunit of the definition to 10035208 DataExch Csv Writer, then retry.', Comment = 'is-IS=Stilltu Reading/Writing Codeunit í skilgreiningunni á 10035208, DataExch Csv Writer, og reyndu svo aftur.';
        JsonWriterNextStepLbl: Label 'Set Reading/Writing Codeunit of the definition to 10035207 DataExch Json Writer, then retry.', Comment = 'is-IS=Stilltu Reading/Writing Codeunit í skilgreiningunni á 10035207, DataExch Json Writer, og reyndu svo aftur.';
    begin
        case DataExchDef."File Type" of
            DataExchDef."File Type"::Json:
                exit(JsonWriterNextStepLbl);
            DataExchDef."File Type"::"Variable Text":
                exit(CsvWriterNextStepLbl);
        end;
        exit(OtherNextStep);
    end;

    // Reads the shape of lineFilters. JSON null counts as omitted; every problem names lineFilters.
    local procedure ReadLineFilters(var Argument: Record "Message Argument ori"; RequestJson: JsonObject; var FilterLines: List of [Code[20]]; var FilterViews: List of [Text]): Boolean
    var
        Reader: Codeunit "Storage Request Reader ori";
        Token: JsonToken;
        ItemToken: JsonToken;
        LineDefText: Text;
        LineView: Text;
        LineRead: Boolean;
        ViewRead: Boolean;
        LineFiltersFormatErr: Label 'Parameter "lineFilters" must be an array of at least one object with lineDef and tableView.', Comment = 'is-IS=Færibreytan "lineFilters" verður að vera fylki með að minnsta kosti einum hlut með lineDef og tableView.';
    begin
        Clear(FilterLines);
        Clear(FilterViews);
        if not RequestJson.Get('lineFilters', Token) then
            exit(false);
        if Token.IsValue() then
            if Token.AsValue().IsNull() then
                exit(false);
        if not Token.IsArray() then begin
            Argument.AddError("Bifrost Error Code ori"::InvalidParameterFormat, LineFiltersFormatErr, 'lineFilters', CopyStr(Reader.TokenText(Token), 1, 250), LineFiltersExpectedLbl, LineFiltersNextStepLbl);
            exit(true);
        end;
        if Token.AsArray().Count() = 0 then begin
            Argument.AddError("Bifrost Error Code ori"::InvalidParameterFormat, LineFiltersFormatErr, 'lineFilters', '[]', LineFiltersExpectedLbl, LineFiltersNextStepLbl);
            exit(true);
        end;
        foreach ItemToken in Token.AsArray() do
            if ItemToken.IsObject() then begin
                LineRead := ReadLineFilterText(Argument, ItemToken.AsObject(), 'lineDef', 20, LineDefText);
                ViewRead := ReadLineFilterText(Argument, ItemToken.AsObject(), 'tableView', 0, LineView);
                if LineRead and ViewRead then begin
                    FilterLines.Add(CopyStr(LineDefText, 1, 20));
                    FilterViews.Add(LineView);
                end;
            end else
                Argument.AddError("Bifrost Error Code ori"::InvalidParameterFormat, LineFiltersFormatErr, 'lineFilters', CopyStr(Reader.TokenText(ItemToken), 1, 250), LineFiltersExpectedLbl, LineFiltersNextStepLbl);
        exit(true);
    end;

    // Missing, null and empty are MissingParameter; any other JSON type is refused without coercion.
    local procedure ReadLineFilterText(var Argument: Record "Message Argument ori"; Item: JsonObject; PropertyName: Text; MaxLength: Integer; var Value: Text): Boolean
    var
        Token: JsonToken;
        Written: Text;
        MissingItemValueErr: Label 'An item of "lineFilters" has no %1.', Comment = '%1 = lineDef or tableView||is-IS=Í lið í "lineFilters" vantar %1.';
        ItemValueFormatErr: Label '%1 in an item of "lineFilters" must be a JSON string.', Comment = '%1 = lineDef or tableView||is-IS=%1 í lið í "lineFilters" verður að vera JSON-strengur.';
        ItemValueLengthErr: Label '%1 in an item of "lineFilters" is longer than %2 characters.', Comment = '%1 = lineDef or tableView, %2 = maximum length||is-IS=%1 í lið í "lineFilters" er lengra en %2 stafir.';
    begin
        Value := '';
        if Item.Get(PropertyName, Token) then
            Token.WriteTo(Written);
        if Written in ['', 'null'] then begin
            Argument.AddError("Bifrost Error Code ori"::MissingParameter, StrSubstNo(MissingItemValueErr, PropertyName), 'lineFilters', MissingValueLbl, LineFiltersExpectedLbl, LineFiltersNextStepLbl);
            exit(false);
        end;
        if not Written.StartsWith('"') then begin
            Argument.AddError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(ItemValueFormatErr, PropertyName), 'lineFilters', CopyStr(Written, 1, 250), LineFiltersExpectedLbl, LineFiltersNextStepLbl);
            exit(false);
        end;
        Value := Token.AsValue().AsText();
        if Value.Trim() = '' then begin
            Argument.AddError("Bifrost Error Code ori"::MissingParameter, StrSubstNo(MissingItemValueErr, PropertyName), 'lineFilters', MissingValueLbl, LineFiltersExpectedLbl, LineFiltersNextStepLbl);
            exit(false);
        end;
        if (MaxLength > 0) and (StrLen(Value) > MaxLength) then begin
            Argument.AddError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(ItemValueLengthErr, PropertyName, MaxLength), 'lineFilters', CopyStr(Value, 1, 250), LineFiltersExpectedLbl, LineFiltersNextStepLbl);
            exit(false);
        end;
        exit(true);
    end;

    /// <summary>
    /// Checks the line definitions that Export Generic XML and the writers of this app write besides the one that is run ("further
    /// lines"): the writer, the lineFilters items, the permissions, the views and the records. It runs
    /// before any write.
    /// </summary>
    /// <param name="Argument">The message argument; receives the refusal.</param>
    /// <param name="DataExchDef">The export definition.</param>
    /// <param name="MainMapping">The mapping that is run.</param>
    /// <param name="HasLineFilters">Whether the request sends lineFilters.</param>
    /// <param name="FilterLines">The line definition of each item.</param>
    /// <param name="FilterViews">The table view of each item.</param>
    /// <param name="TableFilters">Returns the applied view per filtered table.</param>
    /// <returns>True when the export may go on; false when an error response was written.</returns>
    local procedure CheckLineFilters(var Argument: Record "Message Argument ori"; DataExchDef: Record "Data Exch. Def"; MainMapping: Record "Data Exch. Mapping"; HasLineFilters: Boolean; FilterLines: List of [Code[20]]; FilterViews: List of [Text]; var TableFilters: Dictionary of [Integer, Text]): Boolean
    var
        Reader: Codeunit "Storage Request Reader ori";
        FurtherLines: Dictionary of [Code[20], Integer];
        LineCode: Code[20];
        AppliedView: Text;
        Index: Integer;
        WriterFiltersErr: Label 'The writer of definition %1 does not support lineFilters. Only writing codeunits 1283 Export Generic XML, 10035207 DataExch Json Writer, 10035208 DataExch Csv Writer and 10035209 DataExch Xml Writer do.', Comment = '%1 = definition code||is-IS=Ritari skilgreiningar %1 styður ekki lineFilters. Aðeins skriftarkóðaeiningar 1283 (Export Generic XML), 10035207 (DataExch Json Writer), 10035208 (DataExch Csv Writer) og 10035209 (DataExch Xml Writer) gera það.';
        WriterFiltersExpectedLbl: Label 'a definition with Reading/Writing Codeunit 1283, 10035207, 10035208 or 10035209', Comment = 'is-IS=skilgreining með Reading/Writing Codeunit 1283, 10035207, 10035208 eða 10035209';
        WriterFiltersNextStepLbl: Label 'Remove lineFilters, or use a definition written by codeunit 1283, 10035207, 10035208 or 10035209.', Comment = 'is-IS=Fjarlægðu lineFilters eða notaðu skilgreiningu sem kóðaeining 1283, 10035207, 10035208 eða 10035209 skrifar.';
    begin
        Clear(TableFilters);
        if not (DataExchDef."Reading/Writing Codeunit" in [Codeunit::"Export Generic XML", Codeunit::"DataExch Json Writer ori", Codeunit::"DataExch Csv Writer ori", Codeunit::"DataExch Xml Writer ori"]) then begin
            if not HasLineFilters then
                exit(true);
            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(WriterFiltersErr, DataExchDef.Code), 'lineFilters', Format(DataExchDef."Reading/Writing Codeunit", 0, 9), WriterFiltersExpectedLbl, WriterFiltersNextStepLbl);
            exit(false);
        end;
        FindFurtherLines(MainMapping, FurtherLines);
        if HasLineFilters then
            if not CheckFilteredLines(Argument, MainMapping, FurtherLines, FilterLines, FilterViews) then
                exit(false);
        // Every permission is checked before a further table is read or counted.
        foreach LineCode in FurtherLines.Keys() do
            if Reader.RespondIfTablePermissionDenied(Argument, FurtherLines.Get(LineCode), false) then
                exit(false);
        // The writers of this app look up the filter of every further line in table 1233.
        if (DataExchDef."Reading/Writing Codeunit" in [Codeunit::"DataExch Json Writer ori", Codeunit::"DataExch Csv Writer ori", Codeunit::"DataExch Xml Writer ori"]) and (FurtherLines.Count() > 0) then
            if Reader.RespondIfTablePermissionDenied(Argument, Database::"Data Exch. Table Filter", false) then
                exit(false);
        if HasLineFilters then
            if Reader.RespondIfTablePermissionDenied(Argument, Database::"Data Exch. Table Filter", true) then
                exit(false);
        for Index := 1 to FilterLines.Count() do begin
            if not ValidateLineView(Argument, FurtherLines.Get(FilterLines.Get(Index)), FilterViews.Get(Index), AppliedView) then
                exit(false);
            TableFilters.Set(FurtherLines.Get(FilterLines.Get(Index)), AppliedView);
        end;
        foreach LineCode in FurtherLines.Keys() do
            if not CheckLineRecords(Argument, DataExchDef, MainMapping, LineCode, FurtherLines.Get(LineCode), FilterLines.Contains(LineCode), TableFilters) then
                exit(false);
        exit(true);
    end;

    // The writer uses the first mapping of each line; table 0 counts as no mapping, as in FindExportMapping.
    local procedure FindFurtherLines(MainMapping: Record "Data Exch. Mapping"; var FurtherLines: Dictionary of [Code[20], Integer])
    var
        DataExchLineDef: Record "Data Exch. Line Def";
        DataExchMapping: Record "Data Exch. Mapping";
    begin
        DataExchLineDef.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchMapping.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchLineDef.SetLoadFields(Code);
        DataExchMapping.SetLoadFields("Table ID");
        DataExchLineDef.SetRange("Data Exch. Def Code", MainMapping."Data Exch. Def Code");
        DataExchLineDef.SetFilter(Code, '<>%1', MainMapping."Data Exch. Line Def Code");
        if DataExchLineDef.FindSet() then
            repeat
                DataExchMapping.SetRange("Data Exch. Def Code", MainMapping."Data Exch. Def Code");
                DataExchMapping.SetRange("Data Exch. Line Def Code", DataExchLineDef.Code);
                if DataExchMapping.FindFirst() then
                    if DataExchMapping."Table ID" <> 0 then
                        FurtherLines.Add(DataExchLineDef.Code, DataExchMapping."Table ID");
            until DataExchLineDef.Next() = 0;
    end;

    local procedure CheckFilteredLines(var Argument: Record "Message Argument ori"; MainMapping: Record "Data Exch. Mapping"; FurtherLines: Dictionary of [Code[20], Integer]; FilterLines: List of [Code[20]]; FilterViews: List of [Text]): Boolean
    var
        Reader: Codeunit "Storage Request Reader ori";
        CheckedLines: List of [Code[20]];
        CheckedTables: List of [Integer];
        LineCode: Code[20];
        TableId: Integer;
        Index: Integer;
        FilteredMainLineErr: Label 'Line definition %1 is the one that is run, so it takes tableView or recordIds of the request, not an item of lineFilters.', Comment = '%1 = line definition code||is-IS=Línuskilgreining %1 er sú sem er keyrð og notar því tableView eða recordIds beiðninnar, ekki lið í lineFilters.';
        FilteredMainLineNextStepLbl: Label 'Send the filter of this line definition in tableView and remove the item from lineFilters.', Comment = 'is-IS=Sendu síu þessarar línuskilgreiningar í tableView og fjarlægðu liðinn úr lineFilters.';
        UnknownFilterLineErr: Label 'Definition %1 has no line definition %2 with a mapping to a table.', Comment = '%1 = definition code, %2 = line definition code||is-IS=Skilgreining %1 hefur enga línuskilgreiningu %2 með vörpun á töflu.';
        FilterLineExpectedLbl: Label 'the code of another line definition with a mapping', Comment = 'is-IS=kóði annarrar línuskilgreiningar með vörpun';
        FilterLineNextStepLbl: Label 'Call DataExchange.Definition.Get to see the line definitions and their mappings.', Comment = 'is-IS=Kallaðu á DataExchange.Definition.Get til að sjá línuskilgreiningarnar og varpanir þeirra.';
        DuplicateLineErr: Label 'Line definition %1 is named by more than one item of lineFilters.', Comment = '%1 = line definition code||is-IS=Fleiri en einn liður í lineFilters tilgreinir línuskilgreiningu %1.';
        DuplicateLineExpectedLbl: Label 'one item per line definition', Comment = 'is-IS=einn liður fyrir hverja línuskilgreiningu';
        DuplicateLineNextStepLbl: Label 'Combine the filters of the line definition in one tableView.', Comment = 'is-IS=Sameinaðu síur línuskilgreiningarinnar í einu tableView.';
        SharedTableErr: Label 'Several line definitions export table %1, and the writer uses one filter per table. lineFilters must name all of them with the same tableView, or none.', Comment = '%1 = table id||is-IS=Fleiri en ein línuskilgreining flytur út töflu %1 og ritarinn notar eina síu fyrir hverja töflu. lineFilters verður að tilgreina þær allar með sama tableView, eða enga þeirra.';
        SharedTableExpectedLbl: Label 'the same tableView for every line definition on the table', Comment = 'is-IS=sama tableView fyrir allar línuskilgreiningar á töflunni';
        SharedTableNextStepLbl: Label 'Add an item with the same tableView for each line definition on the table, or remove their items.', Comment = 'is-IS=Bættu við lið með sama tableView fyrir hverja línuskilgreiningu á töflunni, eða fjarlægðu liði þeirra.';
    begin
        foreach LineCode in FilterLines do begin
            case true of
                CheckedLines.Contains(LineCode):
                    Argument.AddError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(DuplicateLineErr, LineCode), 'lineFilters', LineCode, DuplicateLineExpectedLbl, DuplicateLineNextStepLbl);
                LineCode = MainMapping."Data Exch. Line Def Code":
                    Argument.AddError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(FilteredMainLineErr, LineCode), 'lineFilters', LineCode, FilterLineExpectedLbl, FilteredMainLineNextStepLbl);
                not FurtherLines.ContainsKey(LineCode):
                    Argument.AddError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(UnknownFilterLineErr, MainMapping."Data Exch. Def Code", LineCode), 'lineFilters', LineCode, FilterLineExpectedLbl, FilterLineNextStepLbl);
            end;
            CheckedLines.Add(LineCode);
        end;
        if Reader.RespondIfErrors(Argument) then
            exit(false);
        for Index := 1 to FilterLines.Count() do begin
            TableId := FurtherLines.Get(FilterLines.Get(Index));
            if not CheckedTables.Contains(TableId) then begin
                CheckedTables.Add(TableId);
                if not SharesOneView(FurtherLines, FilterLines, FilterViews, TableId, FilterViews.Get(Index)) then
                    Argument.AddError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(SharedTableErr, TableId), 'lineFilters', FilterLines.Get(Index), SharedTableExpectedLbl, SharedTableNextStepLbl);
            end;
        end;
        exit(not Reader.RespondIfErrors(Argument));
    end;

    local procedure SharesOneView(FurtherLines: Dictionary of [Code[20], Integer]; FilterLines: List of [Code[20]]; FilterViews: List of [Text]; TableId: Integer; TableView: Text): Boolean
    var
        LineCode: Code[20];
        Index: Integer;
    begin
        foreach LineCode in FurtherLines.Keys() do
            if FurtherLines.Get(LineCode) = TableId then begin
                Index := FilterLines.IndexOf(LineCode);
                if Index = 0 then
                    exit(false);
                if FilterViews.Get(Index) <> TableView then
                    exit(false);
            end;
        exit(true);
    end;

    local procedure ValidateLineView(var Argument: Record "Message Argument ori"; TableId: Integer; TableView: Text; var AppliedView: Text): Boolean
    var
        ViewFilter: Codeunit "DataExch View Filter ori";
        Refusal: JsonObject;
        ErrorsToken: JsonToken;
        ErrorToken: JsonToken;
    begin
        ViewFilter.SetSource(Argument."Type", TableId, TableView);
        ViewFilter.Run();
        if ViewFilter.IsValid() then begin
            AppliedView := ViewFilter.GetAppliedView();
            exit(true);
        end;
        // Foundation names tableView; the caller sent this view in lineFilters.
        Refusal := ViewFilter.GetRefusal();
        NameLineFilters(Refusal);
        if Refusal.Get('errors', ErrorsToken) then
            if ErrorsToken.IsArray() then
                foreach ErrorToken in ErrorsToken.AsArray() do
                    if ErrorToken.IsObject() then
                        NameLineFilters(ErrorToken.AsObject());
        Argument.SetResponseJson(Refusal);
        Argument."Content Type" := Argument.GetContentTypeJson();
        exit(false);
    end;

    local procedure NameLineFilters(ErrorJson: JsonObject)
    var
        Token: JsonToken;
    begin
        if not ErrorJson.Get('parameter', Token) then
            exit;
        if Token.IsValue() then
            if Token.AsValue().AsText() = 'tableView' then
                ErrorJson.Replace('parameter', 'lineFilters');
    end;

    local procedure CheckLineRecords(var Argument: Record "Message Argument ori"; DataExchDef: Record "Data Exch. Def"; MainMapping: Record "Data Exch. Mapping"; LineCode: Code[20]; TableId: Integer; HasItem: Boolean; TableFilters: Dictionary of [Integer, Text]): Boolean
    var
        DataExchLineDef: Record "Data Exch. Line Def";
        XmlWriter: Codeunit "DataExch Xml Writer ori";
        LineRef: RecordRef;
        IsHeader: Boolean;
        IsLinkedHeader: Boolean;
        NoLineRecordsErr: Label 'No records of table %1 match the filter of line definition %2, so nothing was exported.', Comment = '%1 = table id, %2 = line definition code||is-IS=Engar færslur í töflu %1 passa við síu línuskilgreiningar %2 og því var ekkert flutt út.';
        NoLineRecordsNextStepLbl: Label 'Correct the tableView of this line definition in lineFilters, then retry.', Comment = 'is-IS=Leiðréttu tableView þessarar línuskilgreiningar í lineFilters og reyndu svo aftur.';
        SeveralHeadersErr: Label 'Line definition %1 writes one header record, but its selection in table %2 gives more than one.', Comment = '%1 = line definition code, %2 = table id||is-IS=Línuskilgreining %1 skrifar eina hausfærslu en val hennar í töflu %2 gefur fleiri en eina.';
        SeveralHeadersExpectedLbl: Label 'exactly one record for a header line definition', Comment = 'is-IS=nákvæmlega ein færsla fyrir línuskilgreiningu hauss';
        SeveralHeadersNextStepLbl: Label 'Send lineFilters with this lineDef and a tableView that selects one record. Export several documents with one call each.', Comment = 'is-IS=Sendu lineFilters með þessu lineDef og tableView sem velur eina færslu. Flyttu út fleiri skjöl með einu kalli fyrir hvert.';
        UnfilteredHeadersErr: Label 'Line definition %1 is the header of linked lines and has no item in lineFilters, but table %2 has more than one record.', Comment = '%1 = line definition code, %2 = table id||is-IS=Línuskilgreining %1 er haus tengdra lína og hefur engan lið í lineFilters en tafla %2 hefur fleiri en eina færslu.';
        UnfilteredHeadersExpectedLbl: Label 'an item of lineFilters that selects the headers', Comment = 'is-IS=liður í lineFilters sem velur hausana';
        UnfilteredHeadersNextStepLbl: Label 'Send lineFilters with this lineDef and a tableView that selects the headers of the exported lines.', Comment = 'is-IS=Sendu lineFilters með þessu lineDef og tableView sem velur hausa línanna sem eru fluttar út.';
    begin
        DataExchLineDef.SetLoadFields("Line Type", "Data Line Tag", "Parent Code");
        DataExchLineDef.Get(MainMapping."Data Exch. Def Code", LineCode);
        IsHeader := DataExchLineDef."Line Type" in [DataExchLineDef."Line Type"::Header, DataExchLineDef."Line Type"::Footer];
        // Only this writer keeps several headers apart; every other one writes the first. It writes the root
        // once whatever its Line Type is.
        if DataExchDef."Reading/Writing Codeunit" = Codeunit::"DataExch Xml Writer ori" then begin
            IsLinkedHeader := XmlWriter.HasLinkedLines(DataExchDef.Code, LineCode);
            IsHeader := IsHeader or IsLinkedHeader or XmlWriter.IsRoot(DataExchLineDef);
        end;
        // Without an item a line on the main table takes the main selection; the writer uses its first record.
        if not HasItem then
            if (not IsHeader) or (TableId = MainMapping."Table ID") then
                exit(true);
        LineRef.Open(TableId);
        if HasItem then
            // tableView validated by the caller
            LineRef.SetView(TableFilters.Get(TableId));
        if HasItem and LineRef.IsEmpty() then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(NoLineRecordsErr, TableId, LineCode), 'lineFilters', LineCode, NoRecordsExpectedLbl, NoLineRecordsNextStepLbl);
            exit(false);
        end;
        if (not IsHeader) or (IsLinkedHeader and HasItem) then
            exit(true);
        if HasOneGroup(LineRef, MainMapping."Data Exch. Def Code", LineCode) then
            exit(true);
        if IsLinkedHeader then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(UnfilteredHeadersErr, LineCode, TableId), 'lineFilters', LineCode, UnfilteredHeadersExpectedLbl, UnfilteredHeadersNextStepLbl);
            exit(false);
        end;
        Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(SeveralHeadersErr, LineCode, TableId), 'lineFilters', LineCode, SeveralHeadersExpectedLbl, SeveralHeadersNextStepLbl);
        exit(false);
    end;

    // True for at most one record or, with Data Exch. Field Grouping rows, when every record shares the
    // grouping values of the first: Export Mapping then writes them as one line.
    local procedure HasOneGroup(var LineRef: RecordRef; DefCode: Code[20]; LineCode: Code[20]): Boolean
    var
        DataExchFieldGrouping: Record "Data Exch. Field Grouping";
        GroupFields: List of [Integer];
        FirstValues: Text;
    begin
        DataExchFieldGrouping.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchFieldGrouping.SetLoadFields("Field ID");
        DataExchFieldGrouping.SetRange("Data Exch. Def Code", DefCode);
        DataExchFieldGrouping.SetRange("Data Exch. Line Def Code", LineCode);
        if DataExchFieldGrouping.FindSet() then
            repeat
                GroupFields.Add(DataExchFieldGrouping."Field ID");
            until DataExchFieldGrouping.Next() = 0;
        LineRef.ReadIsolation := IsolationLevel::ReadCommitted;
        if not LineRef.FindSet() then
            exit(true);
        if GroupFields.Count() = 0 then
            exit(LineRef.Next() = 0);
        FirstValues := GroupValues(LineRef, GroupFields);
        while LineRef.Next() <> 0 do
            if GroupValues(LineRef, GroupFields) <> FirstValues then
                exit(false);
        exit(true);
    end;

    local procedure GroupValues(var LineRef: RecordRef; GroupFields: List of [Integer]) Result: Text
    var
        Values: JsonArray;
        FieldId: Integer;
    begin
        // A JSON array keeps the values apart whatever characters they hold.
        foreach FieldId in GroupFields do
            Values.Add(Format(LineRef.Field(FieldId).Value(), 0, 9));
        Values.WriteTo(Result);
    end;

    local procedure InsertTableFilters(EntryNo: Integer; TableFilters: Dictionary of [Integer, Text])
    var
        DataExchTableFilter: Record "Data Exch. Table Filter";
        FilterOutStream: OutStream;
        TableId: Integer;
    begin
        foreach TableId in TableFilters.Keys() do begin
            Clear(DataExchTableFilter);
            DataExchTableFilter."Data Exch. No." := EntryNo;
            DataExchTableFilter."Table ID" := TableId;
            DataExchTableFilter."Table Filters".CreateOutStream(FilterOutStream);
            FilterOutStream.WriteText(TableFilters.Get(TableId));
            DataExchTableFilter.Insert(true);
        end;
    end;

    // Deleting a Data Exch. entry leaves its table filter rows behind, so they are removed after the writer.
    local procedure DeleteTableFilters(EntryNo: Integer; TableFilters: Dictionary of [Integer, Text])
    var
        DataExchTableFilter: Record "Data Exch. Table Filter";
    begin
        // A call without lineFilters wrote no rows and needs no permission to the table.
        if TableFilters.Count() = 0 then
            exit;
        DataExchTableFilter.SetRange("Data Exch. No.", EntryNo);
        DataExchTableFilter.DeleteAll(true);
    end;

    // output "staged" is exclusive: no storage delivery and no inline content. Problems are collected.
    local procedure ReadStagedDelivery(var Argument: Record "Message Argument ori"; RequestJson: JsonObject; var ContentType: Text)
    var
        Reader: Codeunit "Storage Request Reader ori";
        Token: JsonToken;
        Written: Text;
        OutputValue: Text;
        Inline: Boolean;
        MissingOutputErr: Label 'Send output "staged", or leave output out.', Comment = 'is-IS=Sendu output "staged" eða slepptu output.';
        OutputNotStringErr: Label 'output must be a JSON string.', Comment = 'is-IS=output verður að vera JSON-strengur.';
        UnknownOutputErr: Label 'output must be staged.', Comment = 'is-IS=output verður að vera staged.';
        OutputExpectedLbl: Label 'staged', Locked = true;
        OutputNextStepLbl: Label 'Send output as "staged", or remove it and use storageCode or inline.', Comment = 'is-IS=Sendu output sem "staged" eða fjarlægðu það og notaðu storageCode eða inline.';
    begin
        RequestJson.Get('output', Token);
        Token.WriteTo(Written);
        if Written = 'null' then
            Argument.AddError("Bifrost Error Code ori"::MissingParameter, MissingOutputErr, 'output', Written, OutputExpectedLbl, OutputNextStepLbl)
        else
            if not Written.StartsWith('"') then
                Argument.AddError("Bifrost Error Code ori"::InvalidParameterFormat, OutputNotStringErr, 'output', Written, OutputExpectedLbl, OutputNextStepLbl)
            else begin
                OutputValue := Token.AsValue().AsText();
                if OutputValue = '' then
                    Argument.AddError("Bifrost Error Code ori"::MissingParameter, MissingOutputErr, 'output', Written, OutputExpectedLbl, OutputNextStepLbl)
                else
                    if LowerCase(OutputValue) <> 'staged' then
                        Argument.AddError("Bifrost Error Code ori"::InvalidParameter, UnknownOutputErr, 'output', CopyStr(OutputValue, 1, 50), OutputExpectedLbl, OutputNextStepLbl);
            end;
        if RequestJson.Contains('storageCode') then
            AddStagedExclusiveError(Argument, 'storageCode', '');
        if RequestJson.Contains('path') then
            AddStagedExclusiveError(Argument, 'path', '');
        if RequestJson.Contains('folderPath') then
            AddStagedExclusiveError(Argument, 'folderPath', '');
        if Reader.ReadBoolean(Argument, RequestJson, 'inline', false, Inline) then
            if Inline then
                AddStagedExclusiveError(Argument, 'inline', 'true');
        Reader.ReadMutationText(Argument, RequestJson, 'contentType', false, 100, ContentType);
    end;

    local procedure AddStagedExclusiveError(var Argument: Record "Message Argument ori"; ParameterName: Text; Received: Text)
    var
        StagedExclusiveErr: Label 'output staged cannot be combined with %1. Nothing was written.', Comment = '%1 = parameter name||is-IS=output staged er ekki hægt að nota með %1. Ekkert var skrifað.';
        StagedExclusiveExpectedLbl: Label 'output staged without storageCode, path, folderPath or inline true', Comment = 'is-IS=output staged án storageCode, path, folderPath og inline true';
        StagedExclusiveNextStepLbl: Label 'Remove %1, or remove output.', Comment = '%1 = parameter name||is-IS=Fjarlægðu %1 eða fjarlægðu output.';
    begin
        Argument.AddError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(StagedExclusiveErr, ParameterName), ParameterName, Received, StagedExclusiveExpectedLbl, StrSubstNo(StagedExclusiveNextStepLbl, ParameterName));
    end;

    local procedure StageFile(var TempBlob: Codeunit "Temp Blob"; FileName: Text; ContentType: Text; DataExchDef: Record "Data Exch. Def"; var ResponseJson: JsonObject)
    var
        Staging: Codeunit "Blob Staging ori";
        ContentInStream: InStream;
        StagingId: Guid;
    begin
        if ContentType = '' then
            ContentType := DefaultContentType(DataExchDef);
        TempBlob.CreateInStream(ContentInStream);
        StagingId := Staging.Create(ContentInStream, FileName, ContentType, 'DataExchange.Export.Run');
        ResponseJson.Add('contentLength', TempBlob.Length());
        ResponseJson.Add('staged', true);
        ResponseJson.Add('stagingId', LowerCase(Format(StagingId, 0, 4)));
        ResponseJson.Add('contentType', ContentType);
        ResponseJson.Add('byteSize', TempBlob.Length());
    end;

    // No charset is claimed, because the writer of the definition decides the encoding.
    local procedure DefaultContentType(DataExchDef: Record "Data Exch. Def"): Text
    begin
        case DataExchDef."File Type" of
            DataExchDef."File Type"::Xml:
                exit('application/xml');
            DataExchDef."File Type"::Json:
                exit('application/json');
            DataExchDef."File Type"::"Variable Text":
                exit('text/csv');
        end;
        exit('application/octet-stream');
    end;

    /// <summary>
    /// Runs <c>DataExchange.PaymentExport.Run</c>: exports a payment journal batch with the payment export
    /// format of its balancing bank account, as the Payment Journal's Export action does, and delivers the file.
    /// </summary>
    /// <param name="Argument">The request; receives the response.</param>
    procedure RunPaymentExport(var Argument: Record "Message Argument ori")
    var
        GenJournalTemplate: Record "Gen. Journal Template";
        GenJournalBatch: Record "Gen. Journal Batch";
        GenJournalLine: Record "Gen. Journal Line";
        BankAccount: Record "Bank Account";
        CreditTransferRegister: Record "Credit Transfer Register";
        StorageSetup: Record "Storage Setup ori";
        Capture: Codeunit "DataExch Pay Capture ori";
        ImportMgt: Codeunit "DataExch Import Mgt ori";
        Reader: Codeunit "Storage Request Reader ori";
        RequestMgt: Codeunit "Storage Request Mgt ori";
        TempBlob: Codeunit "Temp Blob";
        Connector: Interface "Storage Connector ori";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        TemplateName: Code[10];
        BatchName: Code[10];
        FileName: Text;
        CapturedFileName: Text;
        Path: Text;
        FolderPath: Text;
        ExportedLineNos: Text;
        HasStorage: Boolean;
        Inline: Boolean;
        ReExport: Boolean;
        LineCount: Integer;
        ExportedCount: Integer;
        DataExchEntryNo: Integer;
        EmptyGuid: Guid;
    begin
        RequestJson := Argument.GetRequestJson();
        ReadJournalName(Argument, RequestJson, 'journalTemplate', TemplateName);
        ReadJournalName(Argument, RequestJson, 'journalBatch', BatchName);
        if Reader.ReadMutationText(Argument, RequestJson, 'fileName', false, 250, FileName) then
            if FileName <> '' then
                Reader.CheckFileName(Argument, FileName);
        Reader.ReadBoolean(Argument, RequestJson, 'reExport', false, ReExport);
        ReadDelivery(Argument, RequestJson, FileName, StorageSetup, Connector, Path, HasStorage, Inline, FolderPath);
        if Reader.RespondIfErrors(Argument) then
            exit;
        if Reader.RespondIfTablePermissionDenied(Argument, Database::"Gen. Journal Line", true) then
            exit;
        if Reader.RespondIfTablePermissionDenied(Argument, Database::"Data Exch.", true) then
            exit;
        if Reader.RespondIfTablePermissionDenied(Argument, Database::"Credit Transfer Register", true) then
            exit;
        GenJournalBatch.SetLoadFields("Journal Template Name", Name);
        if not GenJournalBatch.Get(TemplateName, BatchName) then begin
            if GenJournalTemplate.ReadPermission() then begin
                GenJournalTemplate.SetLoadFields(Name);
                if not GenJournalTemplate.Get(TemplateName) then begin
                    Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(TemplateNotFoundErr, TemplateName), 'journalTemplate', TemplateName, TemplateExpectedLbl, TemplateNextStepLbl);
                    exit;
                end;
            end;
            Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(BatchNotFoundErr, TemplateName, BatchName), 'journalBatch', BatchName, BatchExpectedLbl, BatchNextStepLbl);
            exit;
        end;
        GenJournalLine.SetLoadFields("Journal Template Name", "Journal Batch Name", "Line No.", "Bal. Account Type", "Bal. Account No.");
        GenJournalLine.SetRange("Journal Template Name", TemplateName);
        GenJournalLine.SetRange("Journal Batch Name", BatchName);
        LineCount := GenJournalLine.Count();
        if not GenJournalLine.FindFirst() then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(NothingToExportErr, TemplateName, BatchName), 'journalBatch', BatchName, LinesExpectedLbl, LinesNextStepLbl);
            exit;
        end;
        BankAccount.SetLoadFields("No.", "Payment Export Format");
        if (GenJournalLine."Bal. Account Type" <> GenJournalLine."Bal. Account Type"::"Bank Account") or (not BankAccount.Get(GenJournalLine."Bal. Account No.")) or (BankAccount."Payment Export Format" = '') then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(BankRequiredErr, TemplateName, BatchName), 'journalBatch', BatchName, BankExpectedLbl, BankNextStepLbl);
            exit;
        end;
        // Without reExport an exported batch is refused before any write, so a payment file is never produced twice by accident.
        if not ReExport then
            if FindExportedLines(TemplateName, BatchName, ExportedLineNos) then begin
                Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(AlreadyExportedErr, TemplateName, BatchName, ExportedLineNos), 'reExport', Format(ReExport, 0, 9), AlreadyExportedExpectedLbl, AlreadyExportedNextStepLbl);
                exit;
            end;
        if HasStorage and (Path <> '') then
            if not CheckDestination(Argument, StorageSetup, Path) then
                exit;

        // The base-app export marks the lines and fills the credit transfer register. Its client
        // download is captured instead, so the file can be delivered to storage.
        GenJournalLine.SetLoadFields();
        GenJournalLine.Reset();
        GenJournalLine.SetRange("Journal Template Name", TemplateName);
        GenJournalLine.SetRange("Journal Batch Name", BatchName);
        GenJournalLine.FindFirst();
        // Only a batch that would ask to export again leaves the base-app ExportPaymentFile path.
        if ReExport then
            Capture.SetReExport(FindExportedLines(TemplateName, BatchName, ExportedLineNos));
        BindSubscription(Capture);
        GenJournalLine.ExportPaymentFile();
        UnbindSubscription(Capture);
        if not Capture.GetFile(TempBlob, CapturedFileName) then begin
            Argument.AddError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(NoPaymentFileErr, BankAccount."No."), 'journalBatch', BatchName, NoPaymentFileExpectedLbl, NoPaymentFileNextStepLbl);
            Argument.RaiseCollectedErrors("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(NoPaymentFileErr, BankAccount."No."));
        end;
        if FileName = '' then
            FileName := CapturedFileName;
        if HasStorage then
            CompletePath(Argument, StorageSetup, FolderPath, FileName, Path);

        GenJournalLine.Reset();
        GenJournalLine.SetRange("Journal Template Name", TemplateName);
        GenJournalLine.SetRange("Journal Batch Name", BatchName);
        GenJournalLine.SetRange("Exported to Payment File", true);
        ExportedCount := GenJournalLine.Count();
        GenJournalLine.SetRange("Exported to Payment File");
        GenJournalLine.SetFilter("Data Exch. Entry No.", '<>0');
        GenJournalLine.SetLoadFields("Data Exch. Entry No.");
        if GenJournalLine.FindFirst() then
            DataExchEntryNo := GenJournalLine."Data Exch. Entry No.";
        if DataExchEntryNo <> 0 then
            if not EntryIsLinked(DataExchEntryNo) then
                ImportMgt.InsertLink(DataExchEntryNo, EmptyGuid, 'DataExchange.PaymentExport.Run', StorageSetup.Code, Path);
        CreditTransferRegister.SetLoadFields("No.", "From Bank Account No.");
        CreditTransferRegister.SetRange("From Bank Account No.", BankAccount."No.");

        ResponseJson.Add('journalTemplate', TemplateName);
        ResponseJson.Add('journalBatch', BatchName);
        ResponseJson.Add('bankAccountNo', BankAccount."No.");
        ResponseJson.Add('paymentExportFormat', BankAccount."Payment Export Format");
        ResponseJson.Add('lineCount', LineCount);
        ResponseJson.Add('exportedLineCount', ExportedCount);
        if CreditTransferRegister.FindLast() then
            ResponseJson.Add('creditTransferRegisterNo', CreditTransferRegister."No.");
        if DataExchEntryNo <> 0 then
            ResponseJson.Add('entryNo', DataExchEntryNo);
        ResponseJson.Add('fileName', FileName);
        Deliver(Argument, TempBlob, StorageSetup, Connector, Path, HasStorage, Inline, true, ResponseJson);
        RequestMgt.RespondSuccess(Argument, ResponseJson);
    end;

    /// <summary>
    /// Reads the delivery of a produced file: <c>storageCode</c> with <c>path</c> or <c>folderPath</c>
    /// (the file name is appended to a folder), and/or <c>inline</c>. At least one is required. Problems are collected.
    /// </summary>
    /// <param name="Argument">The message argument that collects the problems.</param>
    /// <param name="RequestJson">The request.</param>
    /// <param name="FileName">The file name used with folderPath or as the default path.</param>
    /// <param name="StorageSetup">Returns the resolved storage connection.</param>
    /// <param name="Connector">Returns the connector.</param>
    /// <param name="Path">Returns the destination path.</param>
    /// <param name="HasStorage">Returns whether the file goes to storage.</param>
    /// <param name="Inline">Returns whether the file is returned inline.</param>
    /// <param name="FolderPath">Returns the folder; when FileName is empty the path is completed later with <see cref="CompletePath"/>.</param>
    procedure ReadDelivery(var Argument: Record "Message Argument ori"; RequestJson: JsonObject; FileName: Text; var StorageSetup: Record "Storage Setup ori"; var Connector: Interface "Storage Connector ori"; var Path: Text; var HasStorage: Boolean; var Inline: Boolean; var FolderPath: Text)
    var
        Reader: Codeunit "Storage Request Reader ori";
        RequestMgt: Codeunit "Storage Request Mgt ori";
        StorageCode: Code[20];
        InlineValid: Boolean;
    begin
        Clear(Path);
        Clear(FolderPath);
        // An interface must be initialized before it is passed on, even when no storage is used.
        Connector := StorageSetup."Storage Type";
        HasStorage := RequestJson.Contains('storageCode');
        Inline := false;
        InlineValid := Reader.ReadBoolean(Argument, RequestJson, 'inline', false, Inline);
        if Reader.ReadMutationText(Argument, RequestJson, 'path', false, 2048, Path) then
            if Path <> '' then
                Reader.CheckPath(Argument, 'path', Path);
        if Reader.ReadMutationText(Argument, RequestJson, 'folderPath', false, 2048, FolderPath) then
            if FolderPath <> '' then
                Reader.CheckPath(Argument, 'folderPath', FolderPath);
        if (Path <> '') and (FolderPath <> '') then
            Argument.AddError("Bifrost Error Code ori"::InvalidParameter, PathAndFolderErr, 'folderPath', FolderPath, PathAndFolderExpectedLbl, PathAndFolderNextStepLbl);
        if not HasStorage then begin
            if Path <> '' then
                Argument.AddError("Bifrost Error Code ori"::MissingParameter, StrSubstNo(PathWithoutStorageErr, 'path'), 'storageCode', MissingValueLbl, DeliveryExpectedLbl, DeliveryNextStepLbl)
            else
                if FolderPath <> '' then
                    Argument.AddError("Bifrost Error Code ori"::MissingParameter, StrSubstNo(PathWithoutStorageErr, 'folderPath'), 'storageCode', MissingValueLbl, DeliveryExpectedLbl, DeliveryNextStepLbl);
            if (Path = '') and (FolderPath = '') and InlineValid and not Inline then
                Argument.AddError("Bifrost Error Code ori"::MissingParameter, DeliveryRequiredErr, 'storageCode', MissingValueLbl, DeliveryExpectedLbl, DeliveryNextStepLbl);
            exit;
        end;
        if not Reader.ReadMutationCode(Argument, RequestJson, 'storageCode', StorageCode) then
            exit;
        if (Path = '') and (FileName <> '') then
            Path := RequestMgt.CombinedPath(FolderPath, FileName);
        if RequestMgt.ResolveSetup(Argument, StorageCode, 'storageCode', StorageSetup, Connector) then
            if Path <> '' then
                Reader.CheckStoragePath(Argument, StorageSetup, 'path', Path, false);
    end;

    /// <summary>
    /// Completes a storage path whose file name was only known after the export, and checks it. A
    /// problem is raised, because the export has already written.
    /// </summary>
    /// <param name="Argument">The message argument.</param>
    /// <param name="StorageSetup">The storage connection.</param>
    /// <param name="FolderPath">The requested folder.</param>
    /// <param name="FileName">The produced file name.</param>
    /// <param name="Path">The path; completed when empty.</param>
    procedure CompletePath(var Argument: Record "Message Argument ori"; StorageSetup: Record "Storage Setup ori"; FolderPath: Text; FileName: Text; var Path: Text)
    var
        Reader: Codeunit "Storage Request Reader ori";
        RequestMgt: Codeunit "Storage Request Mgt ori";
        Connector: Interface "Storage Connector ori";
        Existing: Boolean;
        DestinationErr: Label 'The export destination "%1" is not available.', Comment = '%1 = storage path||is-IS=Áfangastaður útflutnings "%1" er ekki tiltækur.';
    begin
        if Path = '' then begin
            Path := RequestMgt.CombinedPath(FolderPath, FileName);
            Reader.CheckStoragePath(Argument, StorageSetup, 'path', Path, false);
            Connector := StorageSetup."Storage Type";
            RequestMgt.CollectWriteDestinationErrors(Argument, StorageSetup, Connector, Path, 'path', Existing);
        end;
        if Argument.HasCollectedErrors() then
            Argument.RaiseCollectedErrors("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(DestinationErr, Path));
    end;

    /// <summary>Refuses a destination that backs an attachment, before any write.</summary>
    /// <param name="Argument">The message argument; receives the refusal.</param>
    /// <param name="StorageSetup">The storage connection.</param>
    /// <param name="Path">The destination path.</param>
    /// <returns>True when the destination may be written.</returns>
    procedure CheckDestination(var Argument: Record "Message Argument ori"; StorageSetup: Record "Storage Setup ori"; Path: Text): Boolean
    var
        RequestMgt: Codeunit "Storage Request Mgt ori";
        Connector: Interface "Storage Connector ori";
        Existing: Boolean;
    begin
        Connector := StorageSetup."Storage Type";
        exit(RequestMgt.CheckWriteDestination(Argument, StorageSetup, Connector, Path, 'path', Existing));
    end;

    /// <summary>
    /// Delivers a produced file: refuses inline content over 1 MB, writes the file to storage as the last
    /// step and adds storageCode, path, contentLength and contentBase64 to the response.
    /// </summary>
    /// <param name="Argument">The message argument.</param>
    /// <param name="TempBlob">The file content.</param>
    /// <param name="StorageSetup">The storage connection, when HasStorage.</param>
    /// <param name="Connector">The connector, when HasStorage.</param>
    /// <param name="Path">The destination path, when HasStorage.</param>
    /// <param name="HasStorage">Whether the file goes to storage.</param>
    /// <param name="Inline">Whether the file is returned inline.</param>
    /// <param name="RaiseOnFailure">True after database writes: a failure is raised so the writes roll back. False: the failure is answered.</param>
    /// <param name="ResponseJson">The data payload that receives the delivery fields.</param>
    /// <returns>True when the file was delivered; false when an error response was written.</returns>
    procedure Deliver(var Argument: Record "Message Argument ori"; var TempBlob: Codeunit "Temp Blob"; StorageSetup: Record "Storage Setup ori"; Connector: Interface "Storage Connector ori"; Path: Text; HasStorage: Boolean; Inline: Boolean; RaiseOnFailure: Boolean; var ResponseJson: JsonObject): Boolean
    var
        ImportMgt: Codeunit "DataExch Import Mgt ori";
        RequestMgt: Codeunit "Storage Request Mgt ori";
        Base64Convert: Codeunit "Base64 Convert";
        ContentInStream: InStream;
        ErrorText: Text;
    begin
        if Inline and (TempBlob.Length() > ImportMgt.MaxInlineBytes()) then begin
            ErrorText := StrSubstNo(InlineTooLargeErr, Format(TempBlob.Length(), 0, 9), Format(ImportMgt.MaxInlineBytes(), 0, 9));
            Argument.AddError("Bifrost Error Code ori"::LimitExceeded, ErrorText, 'inline', Format(TempBlob.Length(), 0, 9), InlineLimitExpectedLbl, UseStorageDeliveryLbl);
            exit(FailDelivery(Argument, RaiseOnFailure, "Bifrost Error Code ori"::LimitExceeded, ErrorText));
        end;
        if HasStorage then
            if not RequestMgt.WriteStorageFile(StorageSetup, Connector, Path, TempBlob) then begin
                ErrorText := StrSubstNo(StorageWriteFailedErr, GetLastErrorText());
                Argument.AddError("Bifrost Error Code ori"::BusinessCentralError, ErrorText, 'storageCode', StorageSetup.Code, '', StorageWriteNextStepLbl);
                exit(FailDelivery(Argument, RaiseOnFailure, "Bifrost Error Code ori"::BusinessCentralError, ErrorText));
            end;
        if HasStorage then begin
            EventReporter.FileArrived(StorageSetup, Path, TempBlob.Length());
            ResponseJson.Add('storageCode', StorageSetup.Code);
            ResponseJson.Add('path', Path);
        end;
        ResponseJson.Add('contentLength', TempBlob.Length());
        if Inline then begin
            TempBlob.CreateInStream(ContentInStream);
            ResponseJson.Add('contentBase64', Base64Convert.ToBase64(ContentInStream));
        end;
        exit(true);
    end;

    local procedure FailDelivery(var Argument: Record "Message Argument ori"; RaiseOnFailure: Boolean; ErrorCode: Enum "Bifrost Error Code ori"; ErrorText: Text): Boolean
    var
        Reader: Codeunit "Storage Request Reader ori";
    begin
        if RaiseOnFailure then
            Argument.RaiseCollectedErrors(ErrorCode, ErrorText);
        Reader.RespondIfErrors(Argument);
        exit(false);
    end;

    local procedure CheckExportDefinition(var Argument: Record "Message Argument ori"; DefCode: Code[20]; var DataExchDef: Record "Data Exch. Def")
    begin
        DataExchDef.ReadIsolation := IsolationLevel::ReadCommitted;
        if not DataExchDef.Get(DefCode) then begin
            Argument.AddError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(DefinitionNotFoundErr, DefCode), 'dataExchDefCode', DefCode, ExportDefinitionExpectedLbl, SelectExportDefinitionLbl);
            exit;
        end;
        case DataExchDef.Type of
            DataExchDef.Type::"Generic Export":
                exit;
            DataExchDef.Type::"Payment Export", DataExchDef.Type::"Positive Pay Export":
                Argument.AddError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(PaymentDefinitionErr, DefCode), 'dataExchDefCode', DefCode, ExportDefinitionExpectedLbl, PaymentDefinitionNextStepLbl);
            else
                Argument.AddError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(ImportDefinitionErr, DefCode), 'dataExchDefCode', DefCode, ExportDefinitionExpectedLbl, SelectExportDefinitionLbl);
        end;
    end;

    local procedure FindExportMapping(var Argument: Record "Message Argument ori"; DataExchDef: Record "Data Exch. Def"; LineDefCode: Code[20]; var DataExchMapping: Record "Data Exch. Mapping")
    begin
        DataExchMapping.ReadIsolation := IsolationLevel::ReadCommitted;
        DataExchMapping.SetRange("Data Exch. Def Code", DataExchDef.Code);
        if LineDefCode <> '' then
            DataExchMapping.SetRange("Data Exch. Line Def Code", LineDefCode);
        DataExchMapping.SetFilter("Table ID", '<>0');
        if DataExchMapping.FindFirst() then
            exit;
        Clear(DataExchMapping);
        if LineDefCode <> '' then
            Argument.AddError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(NoExportMappingLineErr, DataExchDef.Code, LineDefCode), 'lineDef', LineDefCode, ExportMappingExpectedLbl, AddExportMappingLbl)
        else
            Argument.AddError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(NoExportMappingErr, DataExchDef.Code), 'dataExchDefCode', DataExchDef.Code, ExportMappingExpectedLbl, AddExportMappingLbl);
    end;

    local procedure ReadSourceTable(var Argument: Record "Message Argument ori"; RequestJson: JsonObject; var TableId: Integer; var TableParameter: Text)
    var
        AllObjWithCaption: Record AllObjWithCaption;
        Reader: Codeunit "Storage Request Reader ori";
        TableName: Text;
    begin
        TableId := 0;
        TableParameter := '';
        if RequestJson.Contains('tableId') then begin
            if not Reader.ReadInteger(Argument, RequestJson, 'tableId', false, TableId) then begin
                TableParameter := 'tableId';
                exit;
            end;
            if TableId <> 0 then begin
                TableParameter := 'tableId';
                AllObjWithCaption.SetLoadFields("Object Type", "Object ID");
                if not AllObjWithCaption.Get(AllObjWithCaption."Object Type"::Table, TableId) then
                    Argument.AddError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(UnknownTableErr, TableId), 'tableId', Format(TableId, 0, 9), '', SourceNextStepLbl);
                exit;
            end;
        end;
        if not RequestJson.Contains('tableName') then
            exit;
        if not Reader.ReadText(Argument, RequestJson, 'tableName', false, TableName) then begin
            TableParameter := 'tableName';
            exit;
        end;
        if TableName = '' then
            exit;
        TableParameter := 'tableName';
        AllObjWithCaption.SetLoadFields("Object Type", "Object ID", "Object Name");
        AllObjWithCaption.SetRange("Object Type", AllObjWithCaption."Object Type"::Table);
        AllObjWithCaption.SetRange("Object Name", CopyStr(TableName, 1, MaxStrLen(AllObjWithCaption."Object Name")));
        if AllObjWithCaption.FindFirst() then
            TableId := AllObjWithCaption."Object ID"
        else
            Argument.AddError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(UnknownTableErr, TableName), 'tableName', TableName, '', SourceNextStepLbl);
    end;

    local procedure ReadRecordIds(var Argument: Record "Message Argument ori"; RequestJson: JsonObject; var RecordIds: List of [Guid]): Boolean
    var
        Reader: Codeunit "Storage Request Reader ori";
        Token: JsonToken;
        ItemToken: JsonToken;
        RecordSystemId: Guid;
        ValidArray: Boolean;
    begin
        Clear(RecordIds);
        if not RequestJson.Get('recordIds', Token) then
            exit(false);
        if Token.IsValue() then
            if Token.AsValue().IsNull() then
                exit(false);
        // AL evaluates every operand of a boolean expression, so AsArray() must wait for IsArray().
        if Token.IsArray() then
            ValidArray := (Token.AsArray().Count() > 0) and (Token.AsArray().Count() <= 1000);
        if not ValidArray then begin
            Argument.AddError("Bifrost Error Code ori"::InvalidParameterFormat, RecordIdsFormatErr, 'recordIds', CopyStr(Reader.TokenText(Token), 1, 250), RecordIdsExpectedLbl, RecordIdsNextStepLbl);
            exit(true);
        end;
        foreach ItemToken in Token.AsArray() do begin
            if not ItemToken.IsValue() then begin
                Argument.AddError("Bifrost Error Code ori"::InvalidParameterFormat, RecordIdsFormatErr, 'recordIds', CopyStr(Reader.TokenText(ItemToken), 1, 250), RecordIdsExpectedLbl, RecordIdsNextStepLbl);
                exit(true);
            end;
            if not Evaluate(RecordSystemId, ItemToken.AsValue().AsText()) then begin
                Argument.AddError("Bifrost Error Code ori"::InvalidParameterFormat, RecordIdsFormatErr, 'recordIds', ItemToken.AsValue().AsText(), RecordIdsExpectedLbl, RecordIdsNextStepLbl);
                exit(true);
            end;
            if not RecordIds.Contains(RecordSystemId) then
                RecordIds.Add(RecordSystemId);
        end;
        exit(true);
    end;

    local procedure ApplyRecordIds(var SourceRef: RecordRef; RecordIds: List of [Guid])
    var
        SystemIdRef: FieldRef;
        FilterText: TextBuilder;
        RecordSystemId: Guid;
    begin
        foreach RecordSystemId in RecordIds do begin
            if FilterText.Length() > 0 then
                FilterText.Append('|');
            FilterText.Append(Format(RecordSystemId));
        end;
        SystemIdRef := SourceRef.Field(SourceRef.SystemIdNo());
        SystemIdRef.SetFilter(FilterText.ToText());
    end;

    local procedure ApplyValidatedView(var Argument: Record "Message Argument ori"; TableView: Text; var SourceRef: RecordRef): Boolean
    var
        ViewFilter: Codeunit "DataExch View Filter ori";
    begin
        if TableView = '' then
            exit(true);
        ViewFilter.SetSource(Argument."Type", SourceRef.Number(), TableView);
        ViewFilter.Run();
        if not ViewFilter.IsValid() then begin
            // Foundation answered the refusal on its own argument; hand it to the caller.
            Argument.SetResponseJson(ViewFilter.GetRefusal());
            Argument."Content Type" := Argument.GetContentTypeJson();
            exit(false);
        end;
        // tableView validated by the caller
        SourceRef.SetView(ViewFilter.GetAppliedView());
        exit(true);
    end;

    local procedure CreateExportEntry(var DataExch: Record "Data Exch."; DataExchMapping: Record "Data Exch. Mapping"; FileName: Text; TableFilters: Text)
    var
        TableFiltersOutStream: OutStream;
    begin
        DataExch.Init();
        DataExch."Data Exch. Def Code" := DataExchMapping."Data Exch. Def Code";
        DataExch."Data Exch. Line Def Code" := DataExchMapping."Data Exch. Line Def Code";
        DataExch."File Name" := CopyStr(FileName, 1, MaxStrLen(DataExch."File Name"));
        DataExch."Table Filters".CreateOutStream(TableFiltersOutStream);
        TableFiltersOutStream.WriteText(TableFilters);
        DataExch.Insert(true);
    end;

    local procedure RunExportSteps(var DataExch: Record "Data Exch."; DataExchDef: Record "Data Exch. Def"; DataExchMapping: Record "Data Exch. Mapping"; var TempBlob: Codeunit "Temp Blob")
    var
        DataExchField: Record "Data Exch. Field";
        EntryNo: Integer;
        FileOutStream: OutStream;
        FileInStream: InStream;
        TempOutStream: OutStream;
    begin
        // The steps of Export Launcher and Data Exch.ExportFromDataExch, without the external data
        // handling (a client download) and the payment user feedback: the delivery replaces them.
        EntryNo := DataExch."Entry No.";
        if DataExchDef."Data Handling Codeunit" > 0 then
            Codeunit.Run(DataExchDef."Data Handling Codeunit", DataExchMapping);
        if DataExchDef."Validation Codeunit" > 0 then
            Codeunit.Run(DataExchDef."Validation Codeunit", DataExchMapping);
        if DataExchMapping."Pre-Mapping Codeunit" > 0 then
            Codeunit.Run(DataExchMapping."Pre-Mapping Codeunit", DataExch);
        if DataExchMapping."Mapping Codeunit" > 0 then
            Codeunit.Run(DataExchMapping."Mapping Codeunit", DataExch)
        else
            Codeunit.Run(Codeunit::"Export Mapping", DataExch);
        if DataExchMapping."Post-Mapping Codeunit" > 0 then
            Codeunit.Run(DataExchMapping."Post-Mapping Codeunit", DataExch);
        DataExch.Get(EntryNo);
        // Export Generic XML copies this filter to every further line on the same table; it does not load it.
        DataExch.CalcFields("Table Filters");
        if DataExchDef."Reading/Writing Codeunit" > 0 then
            Codeunit.Run(DataExchDef."Reading/Writing Codeunit", DataExch)
        else begin
            // The same as Exp. Writing Gen. Jnl.: the XMLport writes the fields into the entry file.
            DataExch."File Content".CreateOutStream(FileOutStream);
            DataExchField.SetRange("Data Exch. No.", EntryNo);
            Xmlport.Export(DataExchDef."Reading/Writing XMLport", FileOutStream, DataExchField);
            DataExch.Modify(true);
            DataExchField.DeleteAll(true);
        end;
        // A writer such as Export Generic XML fills the file of the record it was given without a
        // Modify; read it from that record before any reload, which would lose it.
        if DataExch."File Content".HasValue() then begin
            DataExch."File Content".CreateInStream(FileInStream);
            TempBlob.CreateOutStream(TempOutStream);
            CopyStream(TempOutStream, FileInStream);
        end;
        DataExch.Get(EntryNo);
    end;

    local procedure CheckFileContent(var Argument: Record "Message Argument ori"; DataExch: Record "Data Exch."; var TempBlob: Codeunit "Temp Blob")
    begin
        if TempBlob.HasValue() then
            exit;
        Argument.AddError("Bifrost Error Code ori"::BusinessCentralError, StrSubstNo(EmptyFileErr, DataExch."Data Exch. Def Code"), 'dataExchDefCode', DataExch."Data Exch. Def Code", '', EmptyFileNextStepLbl);
        Argument.RaiseCollectedErrors("Bifrost Error Code ori"::BusinessCentralError, StrSubstNo(EmptyFileErr, DataExch."Data Exch. Def Code"));
    end;

    local procedure DefaultExportFileName(DataExchDef: Record "Data Exch. Def"): Text
    var
        DataExch: Record "Data Exch.";
    begin
        DataExch."Data Exch. Def Code" := DataExchDef.Code;
        exit(DataExchDef.Code + '-' + TimeStamp() + DataExch.GetFileExtension());
    end;

    /// <summary>Returns a compact local timestamp for generated file names, such as 20261019T143005.</summary>
    /// <returns>The timestamp text.</returns>
    procedure TimeStamp(): Text
    var
        Now: DateTime;
    begin
        Now := CurrentDateTime();
        exit(Format(DT2Date(Now), 0, '<Year4><Month,2><Filler Character,0><Day,2><Filler Character,0>') + 'T' +
            Format(DT2Time(Now), 0, '<Hours24,2><Filler Character,0><Minutes,2><Filler Character,0><Seconds,2><Filler Character,0>'));
    end;

    local procedure ReadJournalName(var Argument: Record "Message Argument ori"; RequestJson: JsonObject; ParameterName: Text; var JournalName: Code[10])
    var
        Reader: Codeunit "Storage Request Reader ori";
        RawText: Text;
    begin
        Clear(JournalName);
        if not Reader.ReadMutationText(Argument, RequestJson, ParameterName, true, 10, RawText) then
            exit;
        if (RawText <> UpperCase(RawText)) or (RawText <> DelChr(RawText, '<>', ' ')) then begin
            Argument.AddError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(JournalNameErr, ParameterName), ParameterName, RawText, JournalNameExpectedLbl, JournalNameNextStepLbl);
            exit;
        end;
        JournalName := CopyStr(RawText, 1, MaxStrLen(JournalName));
    end;

    /// <summary>
    /// Finds the lines of a batch the base-app export would ask to export again: lines marked Exported to
    /// Payment File, and lines applied to a vendor ledger entry that is already exported.
    /// </summary>
    /// <param name="TemplateName">The journal template.</param>
    /// <param name="BatchName">The journal batch.</param>
    /// <param name="LineNos">Returns the line numbers, comma separated; at most 20 are named.</param>
    /// <returns>True when at least one line is already exported.</returns>
    local procedure FindExportedLines(TemplateName: Code[10]; BatchName: Code[10]; var LineNos: Text): Boolean
    var
        GenJournalLine: Record "Gen. Journal Line";
        Found: Integer;
    begin
        LineNos := '';
        GenJournalLine.SetRange("Journal Template Name", TemplateName);
        GenJournalLine.SetRange("Journal Batch Name", BatchName);
        if GenJournalLine.FindSet() then
            repeat
                if GenJournalLine."Exported to Payment File" or GenJournalLine.IsAppliedToVendorLedgerEntryExported() then begin
                    Found += 1;
                    if Found <= 20 then begin
                        if LineNos <> '' then
                            LineNos += ', ';
                        LineNos += Format(GenJournalLine."Line No.", 0, 9);
                    end;
                end;
            until GenJournalLine.Next() = 0;
        if Found > 20 then
            LineNos += StrSubstNo(MoreLinesTok, Found - 20);
        exit(Found > 0);
    end;

    local procedure EntryIsLinked(EntryNo: Integer): Boolean
    var
        EntryLink: Record "DataExch Entry Link ori";
    begin
        EntryLink.SetRange("Entry No.", EntryNo);
        exit(not EntryLink.IsEmpty());
    end;

    var
        EventReporter: Codeunit "Storage Event Reporter ori";
}
