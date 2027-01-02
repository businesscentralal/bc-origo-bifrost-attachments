namespace Origo.Bifrost.Attachments.Test;

using Microsoft.EServices.EDocument;
using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.TestLibraries.Utilities;

/// <summary>
/// Contract completeness for every message type of Bifröst Attachments, the same bar Bifröst Foundation
/// holds its own types to. A type fails here when a required contract chapter is missing or empty, an
/// error has no machine code, a direction does not match the declared effect, a response field is not
/// described, a successful example does not match the declared response, or a discovery text is missing.
/// </summary>
codeunit 96265 "Storage Contract Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        LibraryAssert: Codeunit "Library Assert";

    [Test]
    procedure EveryType_DeclaresEveryRequiredChapter()
    var
        Contract: Interface "Msg Contract ori";
        Ordinal: Integer;
        Offenders: Text;
    begin
        // [SCENARIO] Every chapter a caller needs is declared and holds content; metering is the only chapter an app may leave out.
        foreach Ordinal in AppOrdinals() do begin
            Contract := Enum::"Message Type ori".FromInteger(Ordinal);
            Offenders += ChapterOffenders(Contract, TypeName(Ordinal));
        end;
        LibraryAssert.AreEqual('', Offenders, 'Contract chapters: ' + Offenders);
    end;

    [Test]
    procedure EveryType_ErrorsCarryCodeWhenAndFix()
    var
        Contract: Interface "Msg Contract ori";
        Errors: JsonArray;
        EntryToken: JsonToken;
        Entry: JsonObject;
        Ordinal: Integer;
        CodeName: Text;
        Offenders: Text;
    begin
        // [SCENARIO] An error without a machine code, a condition or a next step cannot be acted on by a program or a reader.
        foreach Ordinal in AppOrdinals() do begin
            Contract := Enum::"Message Type ori".FromInteger(Ordinal);
            Clear(Errors);
            Contract.GetErrors(Errors);
            foreach EntryToken in Errors do begin
                Entry := EntryToken.AsObject();
                CodeName := ReadText(Entry, 'code');
                if CodeName = '' then
                    Offenders += TypeName(Ordinal) + '|error without code '
                else
                    if not Enum::"Bifrost Error Code ori".Names().Contains(CodeName) then
                        Offenders += TypeName(Ordinal) + '|unknown code ' + CodeName + ' ';
                if ReadText(Entry, 'when') = '' then
                    Offenders += TypeName(Ordinal) + '|error without condition ' + CodeName + ' ';
                if ReadText(Entry, 'fix') = '' then
                    Offenders += TypeName(Ordinal) + '|error without next step ' + CodeName + ' ';
            end;
        end;
        LibraryAssert.AreEqual('', Offenders, 'Error entries: ' + Offenders);
    end;

    [Test]
    procedure EveryType_DirectionMatchesEffect()
    var
        Contract: Interface "Msg Contract ori";
        MessageInterface: Interface "Msg Interface ori";
        Effect: JsonObject;
        Ordinal: Integer;
        EffectName: Text;
        Offenders: Text;
    begin
        // [SCENARIO] A write or irreversible type is Inbound, a read type is Outbound, and the effect names its changes and permission set.
        foreach Ordinal in AppOrdinals() do begin
            Contract := Enum::"Message Type ori".FromInteger(Ordinal);
            MessageInterface := Enum::"Message Type ori".FromInteger(Ordinal);
            Clear(Effect);
            Contract.GetEffect(Effect);
            EffectName := ReadText(Effect, 'effect');
            case EffectName of
                'read':
                    if MessageInterface.GetMessageDirection() <> Enum::"Msg Direction ori"::Outbound then
                        Offenders += TypeName(Ordinal) + '|read is not Outbound ';
                'write', 'irreversible':
                    if MessageInterface.GetMessageDirection() <> Enum::"Msg Direction ori"::Inbound then
                        Offenders += TypeName(Ordinal) + '|' + EffectName + ' is not Inbound ';
                else
                    Offenders += TypeName(Ordinal) + '|unknown effect ' + EffectName + ' ';
            end;
            if ReadText(Effect, 'changes') = '' then
                Offenders += TypeName(Ordinal) + '|effect without changes ';
            if ReadText(Effect, 'permissionSet') = '' then
                Offenders += TypeName(Ordinal) + '|effect without permission set ';
            if not Effect.Contains('idempotent') then
                Offenders += TypeName(Ordinal) + '|effect without idempotent ';
            if not Effect.Contains('preconditions') then
                Offenders += TypeName(Ordinal) + '|effect without preconditions ';
        end;
        LibraryAssert.AreEqual('', Offenders, 'Direction and effect: ' + Offenders);
    end;

    [Test]
    procedure Issue241_NoTypeIsIrreversible_AllLanguages()
    var
        Contract: Interface "Msg Contract ori";
        Effect: JsonObject;
        Ordinal: Integer;
        LanguageId: Integer;
        LanguageIds: List of [Integer];
        SavedLanguageId: Integer;
        Offenders: Text;
    begin
        // [SCENARIO] #241 AC01/AC03: the app posts nothing, so no type is irreversible and no effect text uses the word, in 1033 and 1039.
        SavedLanguageId := GlobalLanguage();
        LanguageIds.Add(1033);
        LanguageIds.Add(1039);
        foreach LanguageId in LanguageIds do begin
            GlobalLanguage(LanguageId);
            foreach Ordinal in AppOrdinals() do begin
                Contract := Enum::"Message Type ori".FromInteger(Ordinal);
                Clear(Effect);
                Contract.GetEffect(Effect);
                if ReadText(Effect, 'effect') = 'irreversible' then
                    Offenders += TypeName(Ordinal) + ' ';
                if ReadText(Effect, 'changes').ToLower().Contains('irreversible') or ReadText(Effect, 'changes').ToLower().Contains('óafturkræf') then
                    Offenders += TypeName(Ordinal) + '|wording ';
            end;
        end;
        GlobalLanguage(SavedLanguageId);
        LibraryAssert.AreEqual('', Offenders, 'Irreversible types: ' + Offenders);
    end;

    [Test]
    procedure Issue345_CommitsKey_OnlyOnTypesThatCommit_AllLanguages()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Contract: JsonObject;
        EffectToken: JsonToken;
        ValueToken: JsonToken;
        Ordinals: List of [Integer];
        Committing: List of [Text];
        Declared: List of [Text];
        Ordinal: Integer;
        LanguageId: Integer;
        LanguageIds: List of [Integer];
        SavedLanguageId: Integer;
        Name: Text;
        Json: Text;
        Offenders: Text;
    begin
        // [SCENARIO] #345 AC2: the published contract carries commits true, a JSON Boolean, on the write types that can commit under Omit Commit, and no commits key on any other type, in 1033 and 1039.
        Committing.AddRange('Storage.Attachment.CreateLinked', 'Storage.Upload.CommitToRecord', 'Storage.Attachment.CreateFromStaging',
            'DataExchange.PaymentExport.Run', 'DataExchange.Entry.Process', 'DataExchange.Export.Run', 'Storage.File.Move');
        // Every type the app declares, over its whole ID range: AppOrdinals() stops at 10035173.
        foreach Ordinal in Enum::"Message Type ori".Ordinals() do
            if (Ordinal >= 10035135) and (Ordinal <= 10035234) then
                Ordinals.Add(Ordinal);
        LibraryAssert.AreEqual(44, Ordinals.Count(), 'Bifröst Attachments declares 44 message types.');
        SavedLanguageId := GlobalLanguage();
        LanguageIds.Add(1033);
        LanguageIds.Add(1039);
        foreach LanguageId in LanguageIds do begin
            GlobalLanguage(LanguageId);
            Clear(Declared);
            foreach Ordinal in Ordinals do begin
                Name := TypeName(Ordinal);
                Clear(Contract);
                ContractMgt.GetContract(Enum::"Message Type ori".FromInteger(Ordinal), Contract);
                Contract.Get('effect', EffectToken);
                if EffectToken.AsObject().Get('commits', ValueToken) then begin
                    Declared.Add(Name);
                    EffectToken.AsObject().WriteTo(Json);
                    if not Json.Contains('"commits":true') then
                        Offenders += Name + '|commits is not the Boolean true ';
                    if ReadText(EffectToken.AsObject(), 'effect') <> 'write' then
                        Offenders += Name + '|commits on a type that is not write ';
                    if not ReadText(EffectToken.AsObject(), 'changes').Contains('under Omit Commit') then
                        Offenders += Name + '|effect text does not say that it commits under Omit Commit ';
                end;
            end;
            foreach Name in Committing do
                if not Declared.Contains(Name) then
                    Offenders += Name + '|commits is missing ';
            foreach Name in Declared do
                if not Committing.Contains(Name) then
                    Offenders += Name + '|unexpected commits ';
        end;
        GlobalLanguage(SavedLanguageId);
        LibraryAssert.AreEqual('', Offenders, 'Commits key: ' + Offenders);
    end;

    [Test]
    procedure EveryType_ResponseFieldsAreDescribed()
    var
        Contract: Interface "Msg Contract ori";
        Response: JsonObject;
        FieldsToken: JsonToken;
        FieldToken: JsonToken;
        ChildrenToken: JsonToken;
        Field: JsonObject;
        Ordinal: Integer;
        FieldName: Text;
        FieldType: Text;
        Offenders: Text;
    begin
        // [SCENARIO] Every response field has a name, a JSON type and a description; an object field and an array of rows describe their members; a field that merely shares a row-list name but is a count (integer) needs none.
        foreach Ordinal in AppOrdinals() do begin
            Contract := Enum::"Message Type ori".FromInteger(Ordinal);
            Clear(Response);
            Contract.GetResponse(Response);
            if not Response.Get('fields', FieldsToken) then
                Offenders += TypeName(Ordinal) + '|response without fields '
            else begin
                if FieldsToken.AsArray().Count() = 0 then
                    Offenders += TypeName(Ordinal) + '|response with no fields ';
                foreach FieldToken in FieldsToken.AsArray() do begin
                    Field := FieldToken.AsObject();
                    FieldName := ReadText(Field, 'name');
                    FieldType := ReadText(Field, 'type');
                    if (FieldName = '') or (FieldType = '') or (ReadText(Field, 'description') = '') then
                        Offenders += TypeName(Ordinal) + '|field ' + FieldName + ' lacks name, type or description ';
                    if (FieldType = 'object') or ((FieldType = 'array') and RowListFieldNames().Contains(FieldName)) then
                        if not Field.Get('children', ChildrenToken) then
                            Offenders += TypeName(Ordinal) + '|field ' + FieldName + ' lacks children '
                        else
                            if ChildrenToken.AsArray().Count() = 0 then
                                Offenders += TypeName(Ordinal) + '|field ' + FieldName + ' has empty children ';
                end;
            end;
        end;
        LibraryAssert.AreEqual('', Offenders, 'Response chapter: ' + Offenders);
    end;

    [Test]
    procedure DefinitionGet_LineDefsAndMappings_AreArraysWithChildren()
    var
        Field: JsonObject;
        ChildrenToken: JsonToken;
        FieldName: Text;
    begin
        // [SCENARIO] Get returns lineDefs and mappings as arrays of rows and must describe them; Import returns the same names as integer counts.
        foreach FieldName in ResponseFieldNames() do begin
            FindResponseField(Enum::"Message Type ori"::"DataExchange.Definition.Get", FieldName, Field);
            LibraryAssert.AreEqual('array', ReadText(Field, 'type'), 'DataExchange.Definition.Get ' + FieldName + ' must be an array.');
            LibraryAssert.IsTrue(Field.Get('children', ChildrenToken), 'DataExchange.Definition.Get ' + FieldName + ' must have children.');
            LibraryAssert.IsTrue(ChildrenToken.AsArray().Count() > 0, 'DataExchange.Definition.Get ' + FieldName + ' has empty children.');
            FindResponseField(Enum::"Message Type ori"::"DataExchange.Definition.Import", FieldName, Field);
            LibraryAssert.AreEqual('integer', ReadText(Field, 'type'), 'DataExchange.Definition.Import ' + FieldName + ' must be an integer count.');
            LibraryAssert.IsFalse(Field.Contains('children'), 'DataExchange.Definition.Import ' + FieldName + ' is a count and has no children.');
        end;
    end;

    local procedure ResponseFieldNames() Names: List of [Text]
    begin
        Names.AddRange('lineDefs', 'mappings');
    end;

    local procedure FindResponseField(MessageType: Enum "Message Type ori"; FieldName: Text; var Field: JsonObject)
    var
        Contract: Interface "Msg Contract ori";
        Response: JsonObject;
        FieldsToken: JsonToken;
        FieldToken: JsonToken;
    begin
        Contract := MessageType;
        Contract.GetResponse(Response);
        Response.Get('fields', FieldsToken);
        foreach FieldToken in FieldsToken.AsArray() do
            if ReadText(FieldToken.AsObject(), 'name') = FieldName then begin
                Field := FieldToken.AsObject();
                exit;
            end;
        LibraryAssert.Fail('Response field ' + FieldName + ' not found.');
    end;

    [Test]
    procedure EveryType_HasSuccessExampleThatMatchesTheResponse()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Contract: JsonObject;
        ChapterToken: JsonToken;
        ResponseChapterToken: JsonToken;
        FieldsChapterToken: JsonToken;
        ExampleToken: JsonToken;
        ResponseToken: JsonToken;
        DataToken: JsonToken;
        DeclaredNames: List of [Text];
        FieldToken: JsonToken;
        KeyName: Text;
        Ordinal: Integer;
        HasSuccess: Boolean;
        Offenders: Text;
    begin
        // [SCENARIO] A reader can see a real successful answer, and every key of it is declared in the response chapter.
        foreach Ordinal in AppOrdinals() do begin
            Clear(Contract);
            Clear(DeclaredNames);
            HasSuccess := false;
            ContractMgt.GetContract(Enum::"Message Type ori".FromInteger(Ordinal), Contract);
            if Contract.Get('response', ResponseChapterToken) then
                if ResponseChapterToken.AsObject().Get('fields', FieldsChapterToken) then
                    foreach FieldToken in FieldsChapterToken.AsArray() do
                        DeclaredNames.Add(ReadText(FieldToken.AsObject(), 'name'));
            if not Contract.Get('examples', ChapterToken) then
                Offenders += TypeName(Ordinal) + '|no examples '
            else
                foreach ExampleToken in ChapterToken.AsArray() do
                    if ExampleToken.AsObject().Get('response', ResponseToken) then
                        if ReadText(ResponseToken.AsObject(), 'status') = 'Success' then begin
                            HasSuccess := true;
                            if ResponseToken.AsObject().Get('data', DataToken) then
                                foreach KeyName in DataToken.AsObject().Keys() do
                                    if not DeclaredNames.Contains(KeyName) then
                                        Offenders += TypeName(Ordinal) + '|example key ' + KeyName + ' is not a declared response field ';
                        end;
            if not HasSuccess then
                Offenders += TypeName(Ordinal) + '|no successful example ';
        end;
        LibraryAssert.AreEqual('', Offenders, 'Examples: ' + Offenders);
    end;

    [Test]
    procedure EveryType_WorkflowStepsAndRelatedTypesExist()
    var
        Contract: Interface "Msg Contract ori";
        Workflow: JsonObject;
        Related: JsonArray;
        StepsToken: JsonToken;
        EntryToken: JsonToken;
        Ordinal: Integer;
        Offenders: Text;
    begin
        // [SCENARIO] A workflow step and a related type name a message type that exists, and a workflow has an explanation.
        foreach Ordinal in AppOrdinals() do begin
            Contract := Enum::"Message Type ori".FromInteger(Ordinal);
            Clear(Workflow);
            if Contract.GetWorkflow(Workflow) then begin
                if ReadText(Workflow, 'text') = '' then
                    Offenders += TypeName(Ordinal) + '|workflow without text ';
                if Workflow.Get('steps', StepsToken) then
                    foreach EntryToken in StepsToken.AsArray() do
                        if not Enum::"Message Type ori".Names().Contains(ReadText(EntryToken.AsObject(), 'messageType')) then
                            Offenders += TypeName(Ordinal) + '|workflow step ' + ReadText(EntryToken.AsObject(), 'messageType') + ' ';
            end;
            Clear(Related);
            Contract.GetRelated(Related);
            foreach EntryToken in Related do
                if not Enum::"Message Type ori".Names().Contains(ReadText(EntryToken.AsObject(), 'name')) then
                    Offenders += TypeName(Ordinal) + '|related ' + ReadText(EntryToken.AsObject(), 'name') + ' ';
        end;
        LibraryAssert.AreEqual('', Offenders, 'Workflow and related: ' + Offenders);
    end;

    [Test]
    procedure EveryType_HasDiscoveryTextsInBothLanguages()
    var
        Discovery: Interface "Msg Discovery ori";
        MessageInterface: Interface "Msg Interface ori";
        EnglishTexts: Dictionary of [Text, Text];
        Ordinal: Integer;
        SavedLanguage: Integer;
        Offenders: Text;
    begin
        // [SCENARIO] Description, selection description and keywords exist in English and have a different Icelandic text.
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        foreach Ordinal in AppOrdinals() do begin
            Discovery := Enum::"Message Type ori".FromInteger(Ordinal);
            MessageInterface := Enum::"Message Type ori".FromInteger(Ordinal);
            EnglishTexts.Add(TypeName(Ordinal) + '|description', MessageInterface.GetDescription());
            EnglishTexts.Add(TypeName(Ordinal) + '|selection description', Discovery.GetSelectionDescription());
            EnglishTexts.Add(TypeName(Ordinal) + '|keywords', Discovery.GetKeywords());
        end;
        GlobalLanguage(1039);
        foreach Ordinal in AppOrdinals() do begin
            Discovery := Enum::"Message Type ori".FromInteger(Ordinal);
            MessageInterface := Enum::"Message Type ori".FromInteger(Ordinal);
            Offenders += DiscoveryOffenders(EnglishTexts, TypeName(Ordinal) + '|description', MessageInterface.GetDescription());
            Offenders += DiscoveryOffenders(EnglishTexts, TypeName(Ordinal) + '|selection description', Discovery.GetSelectionDescription());
            Offenders += DiscoveryOffenders(EnglishTexts, TypeName(Ordinal) + '|keywords', Discovery.GetKeywords());
        end;
        GlobalLanguage(SavedLanguage);
        LibraryAssert.AreEqual('', Offenders, 'Discovery texts: ' + Offenders);
    end;

    [Test]
    procedure Scenario_AC01_CreateLinkedExampleOmitsUnrequestedTypes()
    var
        Request: JsonObject;
        Response: JsonObject;
        Data: JsonObject;
        Token: JsonToken;
    begin
        // [SCENARIO] #361 AC1: the smallest CreateLinked example cannot return an unrequested Data Exchange Type.
        // [GIVEN] The first successful example in the published contract.
        FirstCreateLinkedExample(Request, Response);
        LibraryAssert.AreEqual('Storage.Attachment.CreateLinked', ReadText(Request, 'type'), 'The example type stays unchanged.');
        Request.Get('lcid', Token);
        LibraryAssert.AreEqual(1033, Token.AsValue().AsInteger(), 'Help examples stay English.');
        Request.Get('data', Token);
        Data := Token.AsObject();
        LibraryAssert.AreEqual(3, Data.Keys().Count(), 'The request has only its original three fields.');
        LibraryAssert.AreEqual('ARCHIVE', ReadText(Data, 'storageCode'), 'Keep the example storage code.');
        LibraryAssert.AreEqual('incoming/invoice.pdf', ReadText(Data, 'path'), 'Keep the example path.');
        LibraryAssert.AreEqual('invoice.pdf', ReadText(Data, 'fileName'), 'Keep the example file name.');

        // [WHEN] Reading the example response data.
        LibraryAssert.AreEqual('Success', ReadText(Response, 'status'), 'The example remains successful.');
        Response.Get('data', Token);
        Data := Token.AsObject();

        // [THEN] Optional type keys are absent, rather than null or empty, and processed remains false.
        AssertNoDataExchangeTypes(Data);
        LibraryAssert.IsTrue(Data.Get('processed', Token), 'The example keeps processed.');
        LibraryAssert.IsFalse(Token.AsValue().AsBoolean(), 'The example does not process the incoming document.');
    end;

    [Test]
    procedure Scenario_AC02_CreateLinkedMockMatchesExampleKeys()
    var
        StorageSetup: Record "Storage Setup ori";
        IncomingDocument: Record "Incoming Document";
        Attachment: Record "Incoming Document Attachment";
        AttachmentLink: Record "Storage Attachment Link ori";
        Dispatcher: Codeunit "Dispatcher ori";
        TestConfirmation: Codeunit "Storage Test Confirmation ori";
        MockState: Codeunit "Storage Mock State";
        Request: JsonObject;
        ExampleResponse: JsonObject;
        Response: JsonObject;
        ExampleData: JsonObject;
        ActualData: JsonObject;
        Token: JsonToken;
        KeyName: Text;
        AttachmentId: Guid;
    begin
        // [SCENARIO] #361 AC2: an example-shaped request without process or dataExchangeType has exactly the documented data keys.
        // [GIVEN] An isolated Mock connection and one file, with the example's path and file name.
        MockState.Reset();
        StorageSetup.Init();
        StorageSetup.Code := 'X361';
        StorageSetup."Storage Type" := StorageSetup."Storage Type"::"Test Mock";
        StorageSetup.Enabled := true;
        StorageSetup.Insert();
        FirstCreateLinkedExample(Request, ExampleResponse);
        Request.Get('data', Token);
        Request := Token.AsObject();
        Request.Replace('storageCode', StorageSetup.Code);
        MockState.PutFile(ReadText(Request, 'path'), 'aGVsbG8=');

        // [WHEN] The public dispatcher executes that request without adding optional parameters.
        Response := TestConfirmation.Dispatch(Dispatcher, Enum::"Message Type ori"::"Storage.Attachment.CreateLinked", Request, 0, false);

        // [THEN] The call succeeds, omits all three type keys, and agrees with the example in both directions.
        LibraryAssert.AreEqual('Success', ReadText(Response, 'status'), 'The minimal CreateLinked request succeeds.');
        Response.Get('data', Token);
        ActualData := Token.AsObject();
        AssertNoDataExchangeTypes(ActualData);
        LibraryAssert.IsTrue(ActualData.Get('processed', Token), 'The runtime keeps processed.');
        LibraryAssert.IsFalse(Token.AsValue().AsBoolean(), 'Omitting process does not process the document.');
        ExampleResponse.Get('data', Token);
        ExampleData := Token.AsObject();
        LibraryAssert.AreEqual(ExampleData.Keys().Count(), ActualData.Keys().Count(), 'The example and runtime have the same number of data keys.');
        foreach KeyName in ExampleData.Keys() do
            LibraryAssert.IsTrue(ActualData.Contains(KeyName), 'Runtime data must contain example key ' + KeyName);

        // [THEN] The attachment exists and all fixtures are removed after verification.
        IncomingDocument.SetLoadFields("Entry No.");
        IncomingDocument.Get(ActualData.GetInteger('incomingDocumentEntryNo'));
        Evaluate(AttachmentId, ReadText(ActualData, 'systemId'));
        Attachment.SetLoadFields("Incoming Document Entry No.");
        LibraryAssert.IsTrue(Attachment.GetBySystemId(AttachmentId), 'The call creates the incoming-document attachment.');
        LibraryAssert.AreEqual(IncomingDocument."Entry No.", Attachment."Incoming Document Entry No.", 'The attachment belongs to the returned document.');
        IncomingDocument.Delete(true);
        AttachmentLink.SetRange("Storage Code", StorageSetup.Code);
        LibraryAssert.IsTrue(AttachmentLink.IsEmpty(), 'Deleting the fixture removes its storage link.');
        StorageSetup.Delete(true);
        MockState.Reset();
    end;

    local procedure FirstCreateLinkedExample(var Request: JsonObject; var Response: JsonObject)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Contract: JsonObject;
        Token: JsonToken;
        Example: JsonObject;
    begin
        ContractMgt.GetContract(Enum::"Message Type ori"::"Storage.Attachment.CreateLinked", Contract);
        Contract.Get('examples', Token);
        Token.AsArray().Get(0, Token);
        Example := Token.AsObject();
        Example.Get('request', Token);
        Request := Token.AsObject();
        Example.Get('response', Token);
        Response := Token.AsObject();
    end;

    local procedure AssertNoDataExchangeTypes(Data: JsonObject)
    begin
        LibraryAssert.IsFalse(Data.Contains('requestedDataExchangeType'), 'requestedDataExchangeType must be absent.');
        LibraryAssert.IsFalse(Data.Contains('appliedDataExchangeType'), 'appliedDataExchangeType must be absent.');
        LibraryAssert.IsFalse(Data.Contains('dataExchangeType'), 'dataExchangeType must be absent.');
    end;

    local procedure DiscoveryOffenders(EnglishTexts: Dictionary of [Text, Text]; KeyText: Text; IcelandicText: Text): Text
    begin
        if EnglishTexts.Get(KeyText) = '' then
            exit(KeyText + ' has no English text ');
        if (IcelandicText = '') or (IcelandicText = EnglishTexts.Get(KeyText)) then
            exit(KeyText + ' has no Icelandic text ');
        exit('');
    end;

    local procedure ChapterOffenders(Contract: Interface "Msg Contract ori"; Name: Text) Offenders: Text
    var
        Envelope: JsonObject;
        Response: JsonObject;
        Effect: JsonObject;
        Workflow: JsonObject;
        Target: JsonArray;
        Parameters: JsonArray;
        Errors: JsonArray;
        Related: JsonArray;
        Examples: JsonArray;
        StepsToken: JsonToken;
        Overview: Text;
        Notes: Text;
    begin
        if not Contract.GetEnvelope(Envelope) then
            Offenders += Name + '|envelope ';
        if not Contract.GetTarget(Target) then begin
            if not TargetNotApplicable(Name) then
                Offenders += Name + '|target ';
        end else
            if Target.Count() = 0 then
                Offenders += Name + '|target is empty ';
        if not Contract.GetParameters(Parameters) then begin
            if not ParametersNotApplicable(Name) then
                Offenders += Name + '|parameters ';
        end else
            if (Parameters.Count() = 0) and not ParametersNotApplicable(Name) then
                Offenders += Name + '|parameters are empty ';
        if not Contract.GetResponse(Response) then
            Offenders += Name + '|response ';
        if not Contract.GetErrors(Errors) then
            Offenders += Name + '|errors '
        else
            if Errors.Count() = 0 then
                Offenders += Name + '|errors are empty ';
        if not Contract.GetEffect(Effect) then
            Offenders += Name + '|effect ';
        if not Contract.GetRelated(Related) then
            Offenders += Name + '|related '
        else
            if Related.Count() = 0 then
                Offenders += Name + '|related is empty ';
        if not Contract.GetWorkflow(Workflow) then begin
            if not Name.StartsWith('Help.') then
                Offenders += Name + '|workflow ';
        end else
            if not Workflow.Get('steps', StepsToken) then
                Offenders += Name + '|workflow without steps '
            else
                if StepsToken.AsArray().Count() = 0 then
                    Offenders += Name + '|workflow with no steps ';
        if not Contract.GetExamples(Examples) then
            Offenders += Name + '|examples '
        else
            if Examples.Count() = 0 then
                Offenders += Name + '|examples are empty ';
        if (not Contract.GetOverview(Overview)) or (Overview = '') then
            Offenders += Name + '|overview ';
        if (not Contract.GetNotes(Notes)) or (Notes = '') then
            Offenders += Name + '|notes ';
    end;

    // Types that identify no existing record: a list, a help guide, or a type that creates what it names.
    local procedure TargetNotApplicable(Name: Text): Boolean
    begin
        exit(Name in ['Storage.Account.List', 'Help.Storage.Get', 'Help.DataExchange.Get', 'Storage.Upload.Begin',
            'DataExchange.Definition.List', 'DataExchange.Entry.List', 'DataExchange.Type.List', 'DataExchange.Definition.Import',
            'DataExchange.Definition.Delete']);
    end;

    // Types whose request carries no data.
    local procedure ParametersNotApplicable(Name: Text): Boolean
    begin
        exit(Name in ['Storage.Account.List', 'Help.Storage.Get', 'Help.DataExchange.Get', 'DataExchange.Type.List']);
    end;

    local procedure RowListFieldNames() Names: List of [Text]
    begin
        Names.AddRange('accounts', 'entries', 'definitions', 'types', 'lineDefs', 'columnDefs', 'mappings', 'fields', 'targets', 'warnings', 'processErrors');
    end;

    local procedure ReadText(Entry: JsonObject; PropertyName: Text): Text
    var
        ValueToken: JsonToken;
    begin
        if not Entry.Get(PropertyName, ValueToken) then
            exit('');
        if not ValueToken.IsValue() then
            exit('');
        exit(ValueToken.AsValue().AsText());
    end;

    local procedure AppOrdinals() Ordinals: List of [Integer]
    var
        Ordinal: Integer;
    begin
        foreach Ordinal in Enum::"Message Type ori".Ordinals() do
            // DataExchange.Definition.Delete (10035171) is disabled (#211): it has no target, response fields
            // or success example. Its disabled contract is tested in "DataExch Def Del211 Tests ori".
            if (Ordinal >= 10035135) and (Ordinal <= 10035173) and (Ordinal <> 10035171) then
                Ordinals.Add(Ordinal);
        LibraryAssert.AreEqual(38, Ordinals.Count(), 'Bifröst Attachments declares 39 message types, 38 of them enabled.');
    end;

    local procedure TypeName(Ordinal: Integer): Text
    var
        MessageType: Enum "Message Type ori";
    begin
        exit(MessageType.Names().Get(MessageType.Ordinals().IndexOf(Ordinal)));
    end;
}
