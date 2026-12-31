namespace Origo.Bifrost.Attachments;

using Origo.Bifrost;
using System.IO;

/// <summary>Describes final outcomes of imports performed through Attachments.</summary>
codeunit 10035212 "DataExch Import Event ori" implements "Bifrost Event ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    /// <summary>The main record is Data Exch.; filter Data Exch. Def Code for one definition.</summary>
    procedure GetMainTableId(SetupCode: Code[20]): Integer
    begin
        exit(Database::"Data Exch.");
    end;

    /// <summary>Import reporting may run in a write transaction.</summary>
    procedure IsSyncAllowed(SetupCode: Code[20]): Boolean
    begin
        exit(false);
    end;

    /// <summary>Describes metadata, final status and a content-free failure identifier.</summary>
    procedure GetValueDefinitions(SetupCode: Code[20]; var Definitions: JsonArray)
    var
        DefinitionLbl: Label 'Data exchange definition code.', Comment = 'is-IS=Kóði gagnaskiptaskilgreiningar.';
        LinesLbl: Label 'Number of imported lines.', Comment = 'is-IS=Fjöldi innfluttra lína.';
        ResultLbl: Label 'Imported: processing was not requested. Processed: no mapped line remains. PartlyProcessed: a mapped line completed and others remain. Failed: mapping failed or could not start; the entry remains. DataExchange.Entry.Process reports Failed after a started mapping rolls back, except with Omit Commit or an open write transaction. Refusals before mapping and imports by Business Central itself, also of incoming documents, give no event.', Comment = 'is-IS=Imported: ekki var óskað eftir vinnslu. Processed: engin vörpuð lína er eftir. PartlyProcessed: vörpuð lína hefur verið unnin en aðrar eru eftir. Failed: vörpun mistókst eða gat ekki hafist; færslan er áfram til. DataExchange.Entry.Process tilkynnir Failed eftir að hafin vörpun er afturkölluð, nema með Omit Commit eða opinni skriffærslu. Höfnun áður en vörpun hefst og innflutningur sem Business Central sér sjálft um, einnig á skjölum í innleið, kalla ekki fram atburð.';
        ErrorLbl: Label 'Only for Failed: which entry failed and the error code, or why the mapping could not start. Never holds values from the file.', Comment = 'is-IS=Aðeins fyrir Failed: hvaða færsla mistókst og villukóðinn, eða hvers vegna vörpunin gat ekki hafist. Inniheldur aldrei gildi úr skránni.';
    begin
        AddDefinition(Definitions, 'definition', 'text', DefinitionLbl);
        AddDefinition(Definitions, 'lines', 'integer', LinesLbl);
        AddDefinition(Definitions, 'result', 'text', ResultLbl);
        AddDefinition(Definitions, 'error', 'text', ErrorLbl);
    end;

    /// <summary>Copies supplied values and the entry number from the snapshot.</summary>
    procedure BuildRequest(SetupCode: Code[20]; MainRecord: RecordRef; Values: JsonObject; var Data: JsonObject)
    var
        DataExch: Record "Data Exch.";
    begin
        Data := Values.Clone().AsObject();
        if MainRecord.Number() = Database::"Data Exch." then begin
            MainRecord.SetTable(DataExch);
            Data.Add('entryNo', DataExch."Entry No.");
        end;
    end;

    /// <summary>Returns an own existing app-created entry without writes or external calls.</summary>
    procedure GetSample(SetupCode: Code[20]; var MainRecord: RecordRef; var Values: JsonObject): Boolean
    var
        EntryLink: Record "DataExch Entry Link ori";
        DataExch: Record "Data Exch.";
        DataExchField: Record "Data Exch. Field";
        CompletedLine: Record "DataExch Entry Line ori";
        Mapping: Record "Data Exch. Mapping";
        ImportMgt: Codeunit "DataExch Import Mgt ori";
        Remaining: List of [Code[20]];
        Result: Text;
    begin
        if not (EntryLink.ReadPermission() and DataExch.ReadPermission() and DataExchField.ReadPermission()) then
            exit(false);
        // Exports mark their entries too, so only the message types that import count.
        EntryLink.Ascending(false);
        EntryLink.SetRange(SystemCreatedBy, UserSecurityId());
        EntryLink.SetFilter("Message Type", '%1|%2', 'DataExchange.Import.Run', 'Storage.Upload.CommitToDataExchange');
        if not EntryLink.FindSet() then
            exit(false);
        while not DataExch.Get(EntryLink."Entry No.") do
            if EntryLink.Next() = 0 then
                exit(false);
        MainRecord.GetTable(DataExch);
        Result := 'Imported';
        if EntryLink.Processed then
            Result := 'Processed'
        else begin
            if not (CompletedLine.ReadPermission() and Mapping.ReadPermission()) then
                exit(false);
            if ImportMgt.FindRemainingLines(DataExch."Entry No.", DataExch."Data Exch. Def Code", Remaining) then
                if Remaining.Count() = 0 then
                    Result := 'Processed'
                else
                    Result := 'PartlyProcessed';
        end;
        Clear(Values);
        Values.Add('definition', DataExch."Data Exch. Def Code");
        Values.Add('lines', ImportMgt.LineCount(DataExch."Entry No."));
        Values.Add('result', Result);
        Values.Add('error', '');
        exit(true);
    end;

    local procedure AddDefinition(var Definitions: JsonArray; Name: Text; TypeName: Text; Description: Text)
    var
        Definition: JsonObject;
    begin
        Definition.Add('name', Name);
        Definition.Add('type', TypeName);
        Definition.Add('description', Description);
        Definitions.Add(Definition);
    end;
}
