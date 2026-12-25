namespace Origo.Bifrost.Attachments.Test;

using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.IO;

/// <summary>
/// #293 (audit bifrost-support#86): Help.DataExchange.Get refuses a direct call that did not come through
/// Message Task ori, in English and Icelandic, and leaves its argument response and all storage and Data Exchange data untouched.
/// </summary>
codeunit 96295 "DataExch Help Guard 293 Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        LibraryAssert: Codeunit System.TestLibraries.Utilities."Library Assert";
        MockState: Codeunit "Storage Mock State";

    [Test]
    procedure Scenario_AC02_DirectCall_RefusedWithLicenceError_1033()
    begin
        // [SCENARIO] #293 AC2: calling the Impl directly (not through the dispatcher) is refused in English and writes nothing.
        AssertDirectCallRefused(1033, 'This operation requires a valid license.');
    end;

    [Test]
    procedure Scenario_AC02_DirectCall_RefusedWithLicenceError_1039()
    begin
        // [SCENARIO] #293 AC2: the same refusal in Icelandic.
        AssertDirectCallRefused(1039, 'Þessi aðgerð krefst gilds leyfis.');
    end;

    [Test]
    procedure Scenario_AC03_Dispatcher_ReturnsGuide()
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseContentType: Text[100];
        MessageVersion: Enum "Message Version ori";
        ResponseText: Text;
        Response: JsonObject;
        Token: JsonToken;
    begin
        // [SCENARIO] #293 AC3: a licensed call through the dispatcher still succeeds and returns the Markdown guide.
        RequestContent.AddText('{}');
        Dispatcher.Execute(Enum::"Message Type ori"::"Help.DataExchange.Get", MessageVersion, '', '', 'application/json', RequestContent, ResponseContent, ResponseContentType);
        ResponseContent.GetSubText(ResponseText, 1);
        LibraryAssert.IsTrue(Response.ReadFrom(ResponseText), 'response is JSON');
        Response.Get('status', Token);
        LibraryAssert.AreEqual('Success', Token.AsValue().AsText(), 'dispatcher call succeeds');
        Response.Get('data', Token);
        Token.AsObject().Get('markdown', Token);
        LibraryAssert.IsTrue(Token.AsValue().AsText().StartsWith('# '), 'guide is returned');
    end;

    local procedure AssertDirectCallRefused(LanguageId: Integer; ExpectedError: Text)
    var
        TempArgument: Record "Message Argument ori" temporary;
        DataExch: Record "Data Exch.";
        DataExchField: Record "Data Exch. Field";
        HelpImpl: Codeunit "DataExch Help Get Impl ori";
        SavedLanguageId: Integer;
        ResponseBefore: Text;
        ResponseAfter: Text;
        EntriesBefore: Integer;
        FieldsBefore: Integer;
        WritesBefore: Integer;
        DeletesBefore: Integer;
    begin
        // [GIVEN] A fresh unlicensed temporary argument and the baseline of every observable state
        SavedLanguageId := GlobalLanguage();
        GlobalLanguage(LanguageId);
        TempArgument.Init();
        TempArgument."Type" := Enum::"Message Type ori"::"Help.DataExchange.Get";
        TempArgument.Insert(true);
        TempArgument.GetResponseJson().WriteTo(ResponseBefore);
        EntriesBefore := DataExch.Count();
        FieldsBefore := DataExchField.Count();
        WritesBefore := MockState.GetWriteCalls();
        DeletesBefore := MockState.GetDeleteCalls();

        // [WHEN] The Impl is called directly
        asserterror HelpImpl.ExecuteBifrostTask(TempArgument);

        // [THEN] The licence error is raised and nothing changed
        GlobalLanguage(SavedLanguageId);
        LibraryAssert.ExpectedError(ExpectedError);
        TempArgument.GetResponseJson().WriteTo(ResponseAfter);
        LibraryAssert.AreEqual(ResponseBefore, ResponseAfter, 'response is unchanged');
        LibraryAssert.AreEqual(EntriesBefore, DataExch.Count(), 'Data Exch. unchanged');
        LibraryAssert.AreEqual(FieldsBefore, DataExchField.Count(), 'Data Exch. Field unchanged');
        LibraryAssert.AreEqual(WritesBefore, MockState.GetWriteCalls(), 'no storage write');
        LibraryAssert.AreEqual(DeletesBefore, MockState.GetDeleteCalls(), 'no storage delete');
    end;
}
