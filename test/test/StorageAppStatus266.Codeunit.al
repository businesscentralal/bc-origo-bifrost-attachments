namespace Origo.Bifrost.Attachments.Test;

using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.TestLibraries.Utilities;
using System.Utilities;

/// <summary>Issue 266: exercises app readiness through the public Help.Apps.Get dispatcher in English and Icelandic.</summary>
codeunit 96286 "Storage App Status 266 ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";

    /// <summary>Verifies EmptySetup BothLanguages through the public dispatcher.</summary>
    [Test]
    procedure EmptySetup_BothLanguages()
    begin
        VerifyScenario(0, 1033);
        VerifyScenario(0, 1039);
    end;

    /// <summary>Verifies MissingAccount BothLanguages through the public dispatcher.</summary>
    [Test]
    procedure MissingAccount_BothLanguages()
    begin
        VerifyScenario(1, 1033);
        VerifyScenario(1, 1039);
    end;

    /// <summary>Verifies DisabledConnection BothLanguages through the public dispatcher.</summary>
    [Test]
    procedure DisabledConnection_BothLanguages()
    begin
        VerifyScenario(2, 1033);
        VerifyScenario(2, 1039);
    end;

    /// <summary>Verifies ConfiguredExternalStorage BothLanguages through the public dispatcher.</summary>
    [Test]
    procedure ConfiguredExternalStorage_BothLanguages()
    begin
        VerifyScenario(3, 1033);
        VerifyScenario(3, 1039);
    end;

    /// <summary>Verifies MixedRowsCannotCombine BothLanguages through the public dispatcher.</summary>
    [Test]
    procedure MixedRowsCannotCombine_BothLanguages()
    begin
        VerifyScenario(4, 1033);
        VerifyScenario(4, 1039);
    end;

    /// <summary>Verifies MockNeedsNoAccount BothLanguages through the public dispatcher.</summary>
    [Test]
    procedure MockNeedsNoAccount_BothLanguages()
    begin
        VerifyScenario(5, 1033);
        VerifyScenario(5, 1039);
    end;

    /// <summary>Verifies AnotherAppAndInvalidSubject BothLanguages through the public dispatcher.</summary>
    [Test]
    procedure AnotherAppAndInvalidSubject_BothLanguages()
    var
        Entry: JsonObject;
        Token: JsonToken;
        StepToken: JsonToken;
        LanguageId: Integer;
    begin
        // [GIVEN] Storage is ready; another app must never inherit its status steps.
        Seed(5);
        for LanguageId := 1033 to 1039 do
            if LanguageId in [1033, 1039] then begin
                // [WHEN] Dispatching another installed app and an unknown app name.
                Entry := ResultOf(Dispatch('Bifrost Foundation', LanguageId));
                // [THEN] Our subscriber has not added storage steps to that app.
                if Entry.Get('setupSteps', Token) then
                    foreach StepToken in Token.AsArray() do
                        Assert.IsFalse(TextOf(StepToken.AsObject(), 'code') in ['CONNECTION', 'ACCOUNT', 'ENABLED'], 'Other apps must not get storage setup steps.');
                Entry := Dispatch('BIFT-NO-SUCH-APP-266', LanguageId);
                Assert.AreEqual('Error', TextOf(Entry, 'status'), 'An unknown app remains invalid input.');
            end;
    end;

    local procedure VerifyScenario(Scenario: Integer; LanguageId: Integer)
    var
        Entry: JsonObject;
        Overview: JsonObject;
        Token: JsonToken;
        Steps: JsonArray;
        Notes: JsonArray;
        Step: JsonObject;
        Ready: Boolean;
        Index: Integer;
        ExpectedName: Text;
        ExpectedNext: Text;
    begin
        // [GIVEN] Empty, incomplete, configured, mixed or Mock-only local setup.
        Seed(Scenario);
        Ready := Scenario in [3, 5];
        // [WHEN] Both overview and detail run through the real dispatcher and isolated event.
        Overview := FindApp(ResultOf(Dispatch('', LanguageId)));
        Entry := ResultOf(Dispatch('Bifrost Attachments', LanguageId));
        // [THEN] The app owns readiness, and only detail includes ordered actionable steps and notes.
        Assert.AreEqual('app', TextOf(Overview, 'statusSource'), 'Overview must use the subscriber.');
        Assert.IsFalse(Overview.Contains('setupSteps'), 'Overview omits setup detail.');
        Assert.AreEqual('app', TextOf(Entry, 'statusSource'), 'Detail must use the subscriber.');
        Assert.IsTrue(Entry.Get('ready', Token), 'Ready must be present.');
        Assert.AreEqual(Ready, Token.AsValue().AsBoolean(), 'Ready requires one usable connection.');
        Assert.IsTrue(Entry.Get('setupSteps', Token), 'Detail must include setup steps.');
        Steps := Token.AsArray();
        Assert.AreEqual(3, Steps.Count(), 'Exactly three local setup steps.');
        for Index := 0 to 2 do begin
            Steps.Get(Index, Token);
            Step := Token.AsObject();
            Assert.IsTrue(Step.Contains('pageUrl'), 'Each step links to setup.');
            Assert.IsTrue(Step.Get('completed', Token), 'Each step has a completion state.');
            case Index of
                0:
                    Assert.AreEqual(Scenario <> 0, Token.AsValue().AsBoolean(), 'Connection existence.');
                1:
                    Assert.AreEqual(Scenario in [2, 3, 4, 5], Token.AsValue().AsBoolean(), 'Account selected or not required.');
                2:
                    Assert.AreEqual(Ready, Token.AsValue().AsBoolean(), 'Enabled must refer to a configured connection.');
            end;
        end;
        Steps.Get(0, Token);
        ExpectedName := 'Create a storage connection';
        if LanguageId = 1039 then
            ExpectedName := 'Stofnaðu geymslutengingu';
        Assert.AreEqual(ExpectedName, TextOf(Token.AsObject(), 'name'), 'Setup text follows session language.');
        Assert.IsTrue(Entry.Get('notes', Token), 'Detail includes local-only and Data Exchange notes.');
        Notes := Token.AsArray();
        Assert.AreEqual(2, Notes.Count(), 'Two factual notes.');
        case Scenario of
            0:
                ExpectedNext := 'Open Bifrost Storage Setup and create a storage connection.';
            1:
                ExpectedNext := 'Select a file account on the storage connection. Mock storage needs no file account.';
            2, 4:
                ExpectedNext := 'Enable a storage connection that has its required file account.';
            3, 5:
                ExpectedNext := 'List storage connections with Storage.Account.List, then choose an enabled connection.';
        end;
        if LanguageId = 1039 then
            case Scenario of
                0:
                    ExpectedNext := 'Opnaðu Uppsetningu Bifröst geymslu og stofnaðu geymslutengingu.';
                1:
                    ExpectedNext := 'Veldu skráareikning á geymslutengingunni. Sýndargeymsla þarf engan skráareikning.';
                2, 4:
                    ExpectedNext := 'Virkjaðu geymslutengingu sem hefur tilskilinn skráareikning.';
                3, 5:
                    ExpectedNext := 'Sæktu geymslutengingar með Storage.Account.List og veldu síðan virka tengingu.';
            end;
        Assert.AreEqual(ExpectedNext, TextOf(Entry, 'nextStep'), 'The next action identifies the first incomplete step in the requested language.');
        if Ready then
            Assert.AreEqual('Storage.Account.List', TextOf(Entry, 'nextMessageType'), 'Ready suggests a read type.')
        else
            Assert.IsTrue(Entry.Contains('nextPageUrl'), 'Incomplete setup links to the setup page.');
    end;

    local procedure Seed(Scenario: Integer)
    var
        Setup: Record "Storage Setup ori";
    begin
        Setup.DeleteAll(true);
        if Scenario = 0 then
            exit;
        Setup.Init();
        Setup.Code := 'BIFT-266-A';
        Setup.Enabled := Scenario in [1, 3, 5];
        if Scenario in [2, 3, 4] then
            Setup."File Account Id" := CreateGuid();
        if Scenario = 5 then
            Setup."Storage Type" := Setup."Storage Type"::Mock;
        Setup.Insert(true);
        if Scenario = 4 then begin
            // A disabled configured row and an enabled row with no account cannot combine.
            Setup.Init();
            Setup.Code := 'BIFT-266-B';
            Clear(Setup."File Account Id");
            Setup.Enabled := true;
            Setup.Insert(true);
        end;
    end;

    local procedure Dispatch(Subject: Text[250]; LanguageId: Integer) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        ResponseBlob: Codeunit "Temp Blob";
        Request: BigText;
        ResponseContent: BigText;
        ResponseContentType: Text[100];
        ResponseText: Text;
        ResponseStream: InStream;
        EmptyTaskId: Guid;
        MessageId: Guid;
        ResponseTime: Duration;
    begin
        Request.AddText('{}');
        Dispatcher.EnqueueAndProcess("Message Type ori"::"Help.Apps.Get", "Message Version ori"::"1.0", Subject, '', 'application/json', Request, EmptyTaskId, LanguageId, MessageId, ResponseBlob, ResponseContentType, ResponseTime, true);
        ResponseBlob.CreateInStream(ResponseStream, TextEncoding::UTF8);
        ResponseContent.Read(ResponseStream);
        ResponseContent.GetSubText(ResponseText, 1);
        Assert.IsTrue(Response.ReadFrom(ResponseText), 'Dispatcher returns JSON.');
        if Subject <> 'BIFT-NO-SUCH-APP-266' then
            Assert.AreEqual('Success', TextOf(Response, 'status'), ResponseText);
    end;

    local procedure ResultOf(Response: JsonObject): JsonObject
    var
        Token: JsonToken;
    begin
        Assert.IsTrue(Response.Get('result', Token), 'Help.Apps.Get returns result.');
        exit(Token.AsObject());
    end;

    local procedure FindApp(Result: JsonObject): JsonObject
    var
        Bucket: Text;
        Buckets: List of [Text];
        Token: JsonToken;
        Item: JsonToken;
    begin
        Buckets.Add('ready');
        Buckets.Add('setupNotFinished');
        Buckets.Add('updateAvailable');
        foreach Bucket in Buckets do
            if Result.Get(Bucket, Token) then
                foreach Item in Token.AsArray() do
                    if TextOf(Item.AsObject(), 'name') = 'Bifrost Attachments' then
                        exit(Item.AsObject());
        Error('Attachments must appear in an installed-app bucket.');
    end;

    local procedure TextOf(Json: JsonObject; PropertyName: Text): Text
    var
        Token: JsonToken;
    begin
        if Json.Get(PropertyName, Token) then
            if Token.IsValue() then
                if not Token.AsValue().IsNull() then
                    exit(Token.AsValue().AsText());
        exit('');
    end;
}
