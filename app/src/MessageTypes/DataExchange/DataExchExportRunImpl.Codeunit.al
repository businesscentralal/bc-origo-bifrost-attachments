namespace Origo.Bifrost.Attachments;

using Origo.Bifrost;
using System.IO;

/// <summary>
/// Implementation of <c>DataExchange.Export.Run</c>. Exports records with a Generic Export definition and
/// delivers the file to storage or inline.
/// </summary>
codeunit 10035164 "DataExch Export Run Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    Access = Internal;
    TableNo = "Message Argument ori";

    trigger OnRun()
    var
        ExportMgt: Codeunit "DataExch Export Mgt ori";
    begin
        ExportMgt.RunGenericExport(Rec);
    end;

    /// <summary>Reports whether the caller holds the table permission this message type needs.</summary>
    /// <returns>True when the permission is held.</returns>
    procedure IsEnabled(): Boolean
    var
        DataExch: Record "Data Exch.";
    begin
        exit(DataExch.WritePermission());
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
        DescriptionLbl: Label 'Exports records with a Generic Export definition and writes the file to storage, stages it or returns it inline.', Comment = 'is-IS=Flytur út færslur með skilgreiningu fyrir almennan útflutning og skrifar skrána í geymslu, vistar hana tímabundið eða skilar henni innfellt.';
    begin
        exit(DescriptionLbl);
    end;

    /// <summary>Search terms users say for this type, English with the Icelandic translation.</summary>
    /// <returns>Comma-separated keywords in the current language.</returns>
    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'data exchange export, export records to file, export csv, generic export, export to storage, export to staging, export json', Comment = 'is-IS=útflutningur gagnaskipta, flytja færslur út í skrá, flytja út csv, almennur útflutningur, flytja út í geymslu, flytja út í bráðabirgðageymslu, flytja út json';
    begin
        exit(KeywordsLbl);
    end;

    /// <summary>What separates this type from its siblings when a caller is choosing one.</summary>
    /// <returns>One sentence.</returns>
    procedure GetSelectionDescription(): Text
    var
        SelectionDescriptionLbl: Label 'Runs a Generic Export definition over a table view or a list of record SystemIds and delivers the file; payment files use DataExchange.PaymentExport.Run.', Comment = 'is-IS=Keyrir skilgreiningu fyrir almennan útflutning á töflusýn eða lista af SystemId-auðkennum færslna og afhendir skrána; notaðu DataExchange.PaymentExport.Run fyrir greiðsluskrár.';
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
        Envelope.Add('messageType', 'DataExchange.Export.Run');
        exit(true);
    end;

    /// <summary>Supplies the target chapter for this message type.</summary>
    /// <param name="Target">Out: the record the request addresses.</param>
    /// <returns>True; the chapter was supplied.</returns>
    procedure GetTarget(var Target: JsonArray): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Target := ContractParts.GetDataExchangeTarget('DataExchange.Export.Run');
        exit(true);
    end;

    /// <summary>Supplies the parameters chapter for this message type.</summary>
    /// <param name="Parameters">Out: the chapter built by Storage Contract Parts ori.</param>
    /// <returns>True; the chapter was supplied.</returns>
    procedure GetParameters(var Parameters: JsonArray): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Parameters := ContractParts.GetParameters('DataExchange.Export.Run');
        exit(true);
    end;

    /// <summary>Supplies the response chapter for this message type.</summary>
    /// <param name="Response">Out: the chapter built by Storage Contract Parts ori.</param>
    /// <returns>True; the chapter was supplied.</returns>
    procedure GetResponse(var Response: JsonObject): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Response := ContractParts.GetResponse('DataExchange.Export.Run');
        exit(true);
    end;

    /// <summary>Supplies the errors chapter for this message type.</summary>
    /// <param name="Errors">Out: the chapter built by Storage Contract Parts ori.</param>
    /// <returns>True; the chapter was supplied.</returns>
    procedure GetErrors(var Errors: JsonArray): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Errors := ContractParts.GetErrors('DataExchange.Export.Run');
        exit(true);
    end;

    /// <summary>Supplies the effect chapter for this message type.</summary>
    /// <param name="Effect">Out: the chapter built by Storage Contract Parts ori.</param>
    /// <returns>True; the chapter was supplied.</returns>
    procedure GetEffect(var Effect: JsonObject): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
    begin
        Effect := ContractParts.GetEffect('DataExchange.Export.Run');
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
        Related := ContractParts.GetRelated('DataExchange.Export.Run');
        exit(true);
    end;

    /// <summary>Declares that this implementation supplies no workflow chapter.</summary>
    /// <param name="Workflow">Unchanged; callers must ignore this value when the procedure returns false.</param>
    /// <returns>False; this chapter is not supplied.</returns>
    procedure GetWorkflow(var Workflow: JsonObject): Boolean
    var
        Guide: Codeunit "Storage Contract Guide ori";
    begin
        exit(Guide.GetWorkflow('DataExchange.Export.Run', Workflow));
    end;

    /// <summary>Returns the recorded English examples for this message type.</summary>
    /// <param name="Examples">Out: recorded request and answer pairs.</param>
    /// <returns>True when recorded examples are available.</returns>
    procedure GetExamples(var Examples: JsonArray): Boolean
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
        Guide: Codeunit "Storage Contract Guide ori";
    begin
        Examples := ContractParts.GetExamples('DataExchange.Export.Run');
        Guide.PrependSuccessExample('DataExchange.Export.Run', Examples);
        exit(Examples.Count() > 0);
    end;

    /// <summary>Summarizes the operation.</summary>
    /// <param name="Overview">Out: the overview in the current language.</param>
    /// <returns>True; the chapter was supplied.</returns>
    procedure GetOverview(var Overview: Text): Boolean
    var
        OverviewLbl: Label 'Selects the records of the mapping source table with tableView or recordIds, runs the standard export steps of the definition (Export Mapping and the writer) and writes the file to storage (storageCode with path or folderPath) and/or returns it inline (at most 1 MB), or with output staged puts it in your own staging and returns stagingId. The Data Exch. entry keeps the file.', Locked = true;
    begin
        Overview := OverviewLbl;
        exit(true);
    end;

    /// <summary>Explains the rules and limits of the operation.</summary>
    /// <param name="Notes">Out: the notes in the current language.</param>
    /// <returns>True; the chapter was supplied.</returns>
    procedure GetNotes(var Notes: Text): Boolean
    var
        NotesLbl: Label 'Only Generic Export definitions are accepted; import definitions are refused and payment definitions point to DataExchange.PaymentExport.Run. tableId or tableName must be the mapping table. The external data handling step of the definition is replaced by the delivery. Without a writing codeunit the standard CSV and fixed-width XMLport writers require an interactive client; background calls refuse with PreconditionFailed before writes. Use a background-safe writing codeunit or the Business Central export page. For a CSV file set File Type Variable Text and writing codeunit 10035208 DataExch Csv Writer. It writes one row per line with the columns 1 to Column Count of the line definition, every value in double quotes and a quote inside a value doubled. A column number without a definition and an empty value are an empty field, also with Export If Not Blank. Column Separator and Line Separator of the definition are used, and the last row ends with the line separator too. The rows come in this order: other Header line definitions, the line definition that is run, other Detail and then other Footer line definitions, by code in each group; another Header or Footer line definition writes its first line only. Send lineDef with the Detail line when the definition has Header or Footer lines: a Footer line that is run is not moved to the end. The file follows File Encoding: UTF-8 without a byte order mark, UTF-16 little-endian without a byte order mark, WINDOWS or MS-DOS (code page 850). Business Central imports MS-DOS with a different character table; use UTF-8 for a file that Business Central will read again. With WINDOWS or MS-DOS a value or separator with a letter the encoding does not have fails the call. Set File Encoding to UTF-8 when Data.Content.Convert reads the file. A number or date without a Data Format follows the session language. Column captions are not written. Example with a Header line on Company Information and a Detail line on Cust. Ledger Entry: "CRONUS" on the first row, then "2851","10000","260.65". Writing codeunit 1276 with XMLport 1230 also runs in the background, but writes Windows-1252 whatever File Encoding says, writes only the line definition that is run and does not double quotes. For a JSON file set File Type Json and writing codeunit 10035207 DataExch Json Writer. Names come from the Path of the column, split on / with empty parts dropped: the last part is the property name; a Path without a name, such as blank or //, uses the column Name. A Header or Footer line definition writes its first line as properties, and the parts before the name are nested objects. The line definition that is run and every further Detail line definition write a list: the part before the name is the list, earlier parts are nested objects, and without one the line definition code names the list. Line definitions share objects of the same path. Data Line Tag and Namespace are ignored. A Decimal column gives a JSON number and a Boolean column true or false, both read in format 9: a Data Format or transformation rule on such a column must give format 9 text, or be left blank. Text, Date and DateTime give a string as mapped. A Text column on a number, date or option field follows the session language; use the matching Data Type for a language-neutral value. An empty value is an empty string for Text and null for the other types, where only spaces count as empty; Export If Not Blank leaves the property out. The file is always UTF-8 without a byte order mark, whatever File Encoding says. A further line definition that selects no records fails the call; no empty list is written. Example columns /Export/CompanyName (Header) and /Export/Row/CustomerNo (Detail) give {"Export":{"CompanyName":"CRONUS","Row":[{"CustomerNo":"10000"}]}}. For an XML file with several headers, each with only its own lines, set File Type Xml and writing codeunit 10035209 DataExch Xml Writer. One line definition, with blank Data Line Tag and Parent Code, writes the root; it is not the one that is run. The line definition of the lines has Parent Code = the line definition of the header, and the field mapping of its key has Target Table ID and Target Field ID = the table and key field of the header, for example 112 and 3; several such mappings are one composite key and all must match. The header must map the key field to a column too; a key column with a blank Path is not written. The Business Central pages show no Target fields: set them by importing the definition with DataExchange.Definition.Import, and read them back with DataExchange.Definition.Get. The first part of the Path of the columns is the element written once per record. Data Line Tag of linked lines is the Data Line Tag of the header plus that element, or an element below it that a column of the header writes. Send lineDef with the lines, tableView for them and one lineFilters item that selects all headers. Example: a header with Data Line Tag /Invoices and Path /Invoice/No, and lines with Data Line Tag /Invoices/Invoice and Path /Line/ItemNo, give <Invoices><Invoice><No>103034</No><Line><ItemNo>1000</ItemNo></Line></Invoice><Invoice><No>103035</No><Line><ItemNo>1001</ItemNo></Line></Invoice></Invoices>. A header without lines is written; a selected line without a selected header, and two selected headers with the same key, are refused. A line of a line is not supported. Path, attributes, Namespace, Export If Not Blank and the XML declaration work as with codeunit 1283, but event subscribers of codeunit 1283 are not called, and a Data Line Tag that is not found fails the call. The JSON and CSV writers and codeunit 1283 ignore Parent Code: linked lines need codeunit 10035209. lineFilters needs writing codeunit 1283 Export Generic XML, 10035207, 10035208 or 10035209 and filters the other line definitions of the file; the filter is applied by the standard mapping codeunit 1269, and another mapping codeunit must read "Table Filters" of its Data Exch. record itself. A header or footer line definition writes one record: on another table it must select exactly one, and on the source table without an item it takes the first record of the selection. With codeunit 10035209 the header of linked lines writes every record of its lineFilters item, or of the selection when it is on the source table; on another table without an item more than one record is refused. A further Detail line definition without a filter exports its whole table, or the selection when it is on the source table. Export several documents with one call each, or with codeunit 10035209. A file over 1 MB with inline true, or a failed storage write, rolls the whole export back. A failed call leaves no staged file and no Data Exch. entry; a third-party codeunit of the definition that commits by itself is outside this guarantee. Example: {"dataExchDefCode":"CUSTEXPORT","tableId":18,"output":"staged"} answers {"entryNo":13,"fileName":"customers.csv","recordCount":3,"contentLength":120,"staged":true,"stagingId":"<stagingId>","contentType":"text/csv","byteSize":120}.', Locked = true;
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

    /// <summary>Validates the definition, the records and the delivery before writing; a later failure rolls back.</summary>
    /// <param name="Argument">The licensed request; receives the response.</param>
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
        // No Boolean return: an error after a write rolls back every write of the call.
        Codeunit.Run(Codeunit::"DataExch Export Run Impl ori", Argument);
    end;
}
