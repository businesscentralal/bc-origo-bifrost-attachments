namespace Origo.Bifrost.Attachments;

using Origo.Bifrost;
using System.ExternalFileStorage;

/// <summary>
/// Implementation of the <c>Storage.Account.List</c> message type. Lists the configured
/// storage connections — their codes, descriptions, connectors and enabled state — so a
/// caller can discover the <c>storageCode</c> values to use. No secrets are exposed.
/// </summary>
codeunit 10035150 "Storage Account List Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    Access = Internal;

    procedure IsEnabled(): Boolean
    var
        StorageSetup: Record "Storage Setup ori";
    begin
        exit(StorageSetup.ReadPermission());
    end;

    procedure GetFilterTableNo(): Integer
    begin
        exit(0);
    end;

    procedure GetDescription(): Text[250]
    var
        DescriptionLbl: Label 'Lists the configured storage connections (codes, descriptions, connectors and enabled state). No secrets are exposed.', Comment = 'is-IS=Listar uppsettar geymslutengingar (kóða, lýsingar, tengla og hvort þær séu virkar). Engin leyndarmál eru birt.';
    begin
        exit(DescriptionLbl);
    end;

    /// <summary>
    /// Search terms users say for this type, English with the Icelandic translation. Used to rank
    /// search results; never shown to the caller.
    /// </summary>
    /// <returns>Comma-separated keywords in the current language.</returns>
    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'storage connections, which storage accounts, list storage accounts, configured storage, cloud storage setup, where are files stored, azure blob connection, sharepoint connection, file share connection, storage code', Comment = 'is-IS=geymslutengingar, geymslutenging, hvaða geymslur, geymslureikningar, uppsettar geymslur, skýjageymsla, skýjageymslu, hvar eru skrár geymdar, sharepoint tenging, geymslukóði';
    begin
        exit(KeywordsLbl);
    end;

    /// <summary>What separates this type from its siblings when a caller is choosing one.</summary>
    /// <returns>One sentence.</returns>
    procedure GetSelectionDescription(): Text
    var
        SelectionDescriptionLbl: Label 'Lists the configured storage connections to Azure Blob Storage, Azure File Share or SharePoint so a caller can pick the storage code; it reads no files.', Comment = 'is-IS=Listar uppsettar geymslutengingar við Azure Blob Storage, Azure File Share eða SharePoint svo kallandi geti valið geymslukóða; les engar skrár.';
    begin
        exit(SelectionDescriptionLbl);
    end;

    procedure GetEnvelope(var Envelope: JsonObject): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Envelope := ContractParts.GetEnvelope(false);
        exit(true);
    end;

    procedure GetTarget(var Target: JsonArray): Boolean
    var
        Guide: Codeunit "Storage Contract Guide ori";
    begin
        exit(Guide.GetTarget('Storage.Account.List', Target));
    end;

    procedure GetParameters(var Parameters: JsonArray): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Parameters := ContractParts.GetParameters('Storage.Account.List');
        exit(false);
    end;

    procedure GetResponse(var Response: JsonObject): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Response := ContractParts.GetResponse('Storage.Account.List');
        exit(true);
    end;

    procedure GetErrors(var Errors: JsonArray): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Errors := ContractParts.GetErrors('Storage.Account.List');
        exit(true);
    end;

    procedure GetEffect(var Effect: JsonObject): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Effect := ContractParts.GetEffect('Storage.Account.List');
        exit(true);
    end;

    procedure GetMetering(var Metering: JsonObject): Boolean
    begin
        exit(false);
    end;

    procedure GetRelated(var Related: JsonArray): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Related := ContractParts.GetRelated('Storage.Account.List');
        exit(true);
    end;

    procedure GetWorkflow(var Workflow: JsonObject): Boolean
    var
        Guide: Codeunit "Storage Contract Guide ori";
    begin
        exit(Guide.GetWorkflow('Storage.Account.List', Workflow));
    end;

    procedure GetExamples(var Examples: JsonArray): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
        Guide: Codeunit "Storage Contract Guide ori";
    begin
        Examples := ContractParts.GetExamples('Storage.Account.List');
        Guide.PrependSuccessExample('Storage.Account.List', Examples);
        exit(Examples.Count() > 0);
    end;

    procedure GetOverview(var Overview: Text): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Overview := ContractParts.GetOverview('Storage.Account.List');
        exit(Overview <> '');
    end;

    procedure GetNotes(var Notes: Text): Boolean
    var
        Guide: Codeunit "Storage Contract Guide ori";
    begin
        exit(Guide.GetNotes('Storage.Account.List', Notes));
    end;

    procedure GetMessageDirection(): Enum "Msg Direction ori"
    begin
        exit(Enum::"Msg Direction ori"::Outbound);
    end;

    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    var
        StorageSetup: Record "Storage Setup ori";
        Reader: Codeunit "Storage Request Reader ori";
        RequestMgt: Codeunit "Storage Request Mgt ori";
        DataObject: JsonObject;
        AccountsArray: JsonArray;
    begin
        Argument.AssertVersion1();
        Argument.AssertIsLicensed();
        if Reader.RespondIfTablePermissionDenied(Argument, Database::"Storage Setup ori", false) then
            exit;
        StorageSetup.ReadIsolation := IsolationLevel::ReadCommitted;
        StorageSetup.SetLoadFields("Code", Description, Connector, "Base Path", Enabled);
        if StorageSetup.FindSet() then
            repeat
                AccountsArray.Add(AccountToJson(StorageSetup));
            until StorageSetup.Next() = 0;
        DataObject.Add('accounts', AccountsArray);
        RequestMgt.RespondSuccess(Argument, DataObject);
    end;

    local procedure AccountToJson(var StorageSetup: Record "Storage Setup ori") AccountObject: JsonObject
    begin
        AccountObject.Add('code', StorageSetup."Code");
        AccountObject.Add('description', StorageSetup.Description);
        AccountObject.Add('connector', ConnectorName(StorageSetup.Connector));
        AccountObject.Add('basePath', StorageSetup."Base Path");
        AccountObject.Add('enabled', StorageSetup.Enabled);
    end;

    local procedure ConnectorName(Connector: Enum "Ext. File Storage Connector"): Text
    var
        Ordinals: List of [Integer];
        Names: List of [Text];
        Index: Integer;
    begin
        Ordinals := Connector.Ordinals();
        Names := Connector.Names();
        Index := Ordinals.IndexOf(Connector.AsInteger());
        if Index = 0 then
            exit('');
        exit(Names.Get(Index));
    end;
}
