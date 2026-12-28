namespace Origo.Bifrost.Attachments;

using Origo.Bifrost;
using System.IO;

/// <summary>
/// Implementation of <c>DataExchange.Definition.List</c>. Lists Data Exch. Def rows.
/// </summary>
codeunit 10035159 "DataExch Def List Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    Access = Internal;

    /// <summary>Checks whether the caller can read the underlying Data Exchange table.</summary>
    procedure IsEnabled(): Boolean
    var
        DataExchDef: Record "Data Exch. Def";
    begin
        exit(DataExchDef.ReadPermission());
    end;

    /// <summary>Provides the FilterTableNo discovery or contract chapter.</summary>
    procedure GetFilterTableNo(): Integer
    begin
        exit(0);
    end;

    /// <summary>Provides the Description discovery or contract chapter.</summary>
    procedure GetDescription(): Text[250]
    var
        DescriptionLbl: Label 'Lists Data Exchange definitions, with the Data Exchange Type codes that reference each one.', Comment = 'is-IS=Listar skilgreiningar gagnaskipta með kóðum þeirra gerða gagnaskipta sem vísa í hverja skilgreiningu.';
    begin
        exit(DescriptionLbl);
    end;

    /// <summary>Provides the Keywords discovery or contract chapter.</summary>
    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'list data exchange definitions, import definitions, exchange formats', Comment = 'is-IS=lista skilgreiningar gagnaskipta, skilgreiningar innflutnings, snið gagnaskipta';
    begin
        exit(KeywordsLbl);
    end;

    /// <summary>Provides the SelectionDescription discovery or contract chapter.</summary>
    procedure GetSelectionDescription(): Text
    var
        SelectionDescriptionLbl: Label 'Lists available Data Exchange definitions and their filters; use the get type for full mappings.', Comment = 'is-IS=Listar tiltækar skilgreiningar gagnaskipta og síur þeirra; notaðu skilaboðategundina fyrir lestur til að sjá alla vörpun.';
    begin
        exit(SelectionDescriptionLbl);
    end;

    /// <summary>Provides the Envelope discovery or contract chapter.</summary>
    procedure GetEnvelope(var Envelope: JsonObject): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Envelope := ContractParts.GetDataExchangeEnvelope(false);
        exit(true);
    end;

    /// <summary>Provides the Target discovery or contract chapter.</summary>
    procedure GetTarget(var Target: JsonArray): Boolean
    var
        Guide: Codeunit "Storage Contract Guide ori";
    begin
        exit(Guide.GetTarget('DataExchange.Definition.List', Target));
    end;

    /// <summary>Provides the Parameters discovery or contract chapter.</summary>
    procedure GetParameters(var Parameters: JsonArray): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Parameters := ContractParts.GetParameters('DataExchange.Definition.List');
        exit(true);
    end;

    /// <summary>Provides the Response discovery or contract chapter.</summary>
    procedure GetResponse(var Response: JsonObject): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Response := ContractParts.GetResponse('DataExchange.Definition.List');
        exit(true);
    end;

    /// <summary>Provides the Errors discovery or contract chapter.</summary>
    procedure GetErrors(var Errors: JsonArray): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Errors := ContractParts.GetErrors('DataExchange.Definition.List');
        exit(true);
    end;

    /// <summary>Provides the Effect discovery or contract chapter.</summary>
    procedure GetEffect(var Effect: JsonObject): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Effect := ContractParts.GetEffect('DataExchange.Definition.List');
        exit(true);
    end;

    /// <summary>Provides the Metering discovery or contract chapter.</summary>
    procedure GetMetering(var Metering: JsonObject): Boolean
    begin
        exit(false);
    end;

    /// <summary>Provides the Related discovery or contract chapter.</summary>
    procedure GetRelated(var Related: JsonArray): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Related := ContractParts.GetRelated('DataExchange.Definition.List');
        exit(true);
    end;

    /// <summary>Provides the Workflow discovery or contract chapter.</summary>
    procedure GetWorkflow(var Workflow: JsonObject): Boolean
    var
        Guide: Codeunit "Storage Contract Guide ori";
    begin
        exit(Guide.GetWorkflow('DataExchange.Definition.List', Workflow));
    end;

    /// <summary>Provides the Examples discovery or contract chapter.</summary>
    procedure GetExamples(var Examples: JsonArray): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
        Guide: Codeunit "Storage Contract Guide ori";
    begin
        Examples := ContractParts.GetExamples('DataExchange.Definition.List');
        Guide.PrependSuccessExample('DataExchange.Definition.List', Examples);
        exit(Examples.Count() > 0);
    end;

    /// <summary>Provides the Overview discovery or contract chapter.</summary>
    procedure GetOverview(var Overview: Text): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Overview := ContractParts.GetOverview('DataExchange.Definition.List');
        exit(Overview <> '');
    end;

    /// <summary>Provides the Notes discovery or contract chapter.</summary>
    procedure GetNotes(var Notes: Text): Boolean
    var
        Guide: Codeunit "Storage Contract Guide ori";
    begin
        exit(Guide.GetNotes('DataExchange.Definition.List', Notes));
    end;

    /// <summary>Provides the MessageDirection discovery or contract chapter.</summary>
    procedure GetMessageDirection(): Enum "Msg Direction ori"
    begin
        exit(Enum::"Msg Direction ori"::Outbound);
    end;

    /// <summary>Executes the registered read operation through Foundation.</summary>
    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    var
        Reader: Codeunit "Storage Request Reader ori";
        Query: Codeunit "Data Exchange Query ori";
    begin
        Argument.AssertVersion1();
        Argument.AssertIsLicensed();
        if Reader.RespondIfTablePermissionDenied(Argument, Database::"Data Exch. Def", false) then
            exit;
        if Reader.RespondIfTablePermissionDenied(Argument, Database::"Data Exch. Line Def", false) then
            exit;
        if Reader.RespondIfTablePermissionDenied(Argument, Database::"Data Exch. Mapping", false) then
            exit;
        if Reader.RespondIfTablePermissionDenied(Argument, Database::"Data Exchange Type", false) then
            exit;
        Query.ListDefinitions(Argument);
    end;
}
