namespace Origo.Bifrost.Attachments.Test;

using Origo.Bifrost;
using Origo.Bifrost.Attachments;

/// <summary>
/// #294 (audit bifrost-support#86): Help.Storage.Get refuses a direct call that did not come through
/// Message Task ori, in English and Icelandic, and leaves the argument response and content type untouched.
/// The traced help path only builds Markdown and stores it on the supplied temporary argument; it has no business-table
/// write and no provider or HTTP send, so the mock write/delete counters are the evidence for those.
/// </summary>
codeunit 96297 "Storage Help Guard 294 Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        LibraryAssert: Codeunit System.TestLibraries.Utilities."Library Assert";
        MockState: Codeunit "Storage Mock State";

    [Test]
    procedure Scenario_AC02_DirectCall_RefusedWithLicenceError_1033()
    begin
        // [SCENARIO] #294 AC2: calling the Impl directly (not through the dispatcher) is refused in English and writes nothing.
        AssertDirectCallRefused(1033, 'This operation requires a valid license.');
    end;

    [Test]
    procedure Scenario_AC02_DirectCall_RefusedWithLicenceError_1039()
    begin
        // [SCENARIO] #294 AC2: the same refusal in Icelandic.
        AssertDirectCallRefused(1039, 'Þessi aðgerð krefst gilds leyfis.');
    end;

    [Test]
    procedure Scenario_AC03_Dispatcher_ReturnsGuide_1033()
    begin
        // [SCENARIO] #294 AC3: a licensed call through the dispatcher still succeeds (English).
        AssertDispatcherGuide(1033);
    end;

    [Test]
    procedure Scenario_AC03_Dispatcher_ReturnsGuide_1039()
    begin
        // [SCENARIO] #294 AC3: a licensed call through the dispatcher still succeeds (Icelandic).
        AssertDispatcherGuide(1039);
    end;

    local procedure AssertDispatcherGuide(LanguageId: Integer)
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseContentType: Text[100];
        ResponseTime: Duration;
        EmptyTaskId: Guid;
        MessageId: Guid;
        MessageVersion: Enum "Message Version ori";
        ResponseText: Text;
        Response: JsonObject;
        Token: JsonToken;
    begin
        RequestContent.AddText('{}');
        Dispatcher.EnqueueAndProcess(Enum::"Message Type ori"::"Help.Storage.Get", MessageVersion, '', '', 'application/json', RequestContent, EmptyTaskId, LanguageId, MessageId, ResponseContent, ResponseContentType, ResponseTime);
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
        HelpImpl: Codeunit "Storage Help Get Impl ori";
        Sentinel: JsonObject;
        SavedLanguageId: Integer;
        ResponseBefore: Text;
        ResponseAfter: Text;
    begin
        // [GIVEN] A fresh unlicensed temporary argument with a sentinel response and content type
        SavedLanguageId := GlobalLanguage();
        GlobalLanguage(LanguageId);
        TempArgument.Init();
        TempArgument."Type" := Enum::"Message Type ori"::"Help.Storage.Get";
        TempArgument.Insert(true);
        Sentinel.Add('sentinel', 'unchanged');
        TempArgument.SetResponseJson(Sentinel);
        TempArgument."Content Type" := 'application/x-sentinel';
        TempArgument.Modify();
        TempArgument.GetResponseJson().WriteTo(ResponseBefore);
        MockState.Reset();
        LibraryAssert.AreEqual(0, MockState.GetWriteCalls() + MockState.GetDeleteCalls() + MockState.GetListCalls(), 'mock counters start at zero');

        // [WHEN] The Impl is called directly
        asserterror HelpImpl.ExecuteBifrostTask(TempArgument);

        // [THEN] The licence error is raised and nothing changed
        GlobalLanguage(SavedLanguageId);
        LibraryAssert.ExpectedError(ExpectedError);
        TempArgument.GetResponseJson().WriteTo(ResponseAfter);
        LibraryAssert.AreEqual(ResponseBefore, ResponseAfter, 'response is unchanged');
        LibraryAssert.AreEqual('application/x-sentinel', TempArgument."Content Type", 'content type is unchanged');
        LibraryAssert.AreEqual(0, MockState.GetWriteCalls(), 'no storage write');
        LibraryAssert.AreEqual(0, MockState.GetDeleteCalls(), 'no storage delete');
        LibraryAssert.AreEqual(0, MockState.GetListCalls(), 'no storage list');
    end;
}
