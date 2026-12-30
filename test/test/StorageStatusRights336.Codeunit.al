namespace Origo.Bifrost.Attachments.Test;

using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.Security.AccessControl;
using System.Utilities;

/// <summary>Issue 336: Help.Apps.Get works with Foundation Read and Full roles through Dispatcher.</summary>
codeunit 96254 "Storage Status Rights 336 ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;
    RequiredTestIsolation = Function;

    var
        Assert: Codeunit System.TestLibraries.Utilities."Library Assert";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        PlumbingRoleTok: Label 'Att336 Test ori', Locked = true;
        ReadRoleTok: Label 'BIFROST Read ori', Locked = true;
        FullRoleTok: Label 'BIFROST Full ori', Locked = true;

    /// <summary>AC1/AC2: Read role asks about Attachments in English.</summary>
    [Test]
    procedure AC1_Read_Attachments_English()
    begin
        // Issue #336, AC1/AC2 | Time: independent of Today/WorkDate | Risk: permissions
        VerifyRole(ReadRoleTok, 'Bifrost Attachments', 1033);
    end;

    /// <summary>AC1/AC2: Read role asks about Attachments in Icelandic.</summary>
    [Test]
    procedure AC1_Read_Attachments_Icelandic()
    begin
        // Issue #336, AC1/AC2 | Time: independent of Today/WorkDate | Risk: permissions
        VerifyRole(ReadRoleTok, 'Bifrost Attachments', 1039);
    end;

    /// <summary>AC1/AC2: Read role asks about Foundation in English.</summary>
    [Test]
    procedure AC1_Read_Foundation_English()
    begin
        // Issue #336, AC1/AC2 | Time: independent of Today/WorkDate | Risk: permissions
        VerifyRole(ReadRoleTok, 'Bifrost Foundation', 1033);
    end;

    /// <summary>AC1/AC2: Read role asks about Foundation in Icelandic.</summary>
    [Test]
    procedure AC1_Read_Foundation_Icelandic()
    begin
        // Issue #336, AC1/AC2 | Time: independent of Today/WorkDate | Risk: permissions
        VerifyRole(ReadRoleTok, 'Bifrost Foundation', 1039);
    end;

    /// <summary>AC1/AC2: Full role asks about Attachments in English.</summary>
    [Test]
    procedure AC1_Full_Attachments_English()
    begin
        // Issue #336, AC1/AC2 | Time: independent of Today/WorkDate | Risk: permissions
        VerifyRole(FullRoleTok, 'Bifrost Attachments', 1033);
    end;

    /// <summary>AC1/AC2: Full role asks about Attachments in Icelandic.</summary>
    [Test]
    procedure AC1_Full_Attachments_Icelandic()
    begin
        // Issue #336, AC1/AC2 | Time: independent of Today/WorkDate | Risk: permissions
        VerifyRole(FullRoleTok, 'Bifrost Attachments', 1039);
    end;

    /// <summary>AC1/AC2: Full role asks about Foundation in English.</summary>
    [Test]
    procedure AC1_Full_Foundation_English()
    begin
        // Issue #336, AC1/AC2 | Time: independent of Today/WorkDate | Risk: permissions
        VerifyRole(FullRoleTok, 'Bifrost Foundation', 1033);
    end;

    /// <summary>AC1/AC2: Full role asks about Foundation in Icelandic.</summary>
    [Test]
    procedure AC1_Full_Foundation_Icelandic()
    begin
        // Issue #336, AC1/AC2 | Time: independent of Today/WorkDate | Risk: permissions
        VerifyRole(FullRoleTok, 'Bifrost Foundation', 1039);
    end;

    /// <summary>AC2: overview omits unknown steps and actions in both languages.</summary>
    [Test]
    procedure AC2_Read_Overview_BothLanguages()
    var
        English: Text;
        Icelandic: Text;
    begin
        // Issue #336, AC2 | Time: independent of Today/WorkDate | Risk: permissions
        English := VerifyRole(ReadRoleTok, '', 1033);
        Icelandic := VerifyRole(ReadRoleTok, '', 1039);
        Assert.AreNotEqual(English, Icelandic, 'The unreadable setup guidance must be translated.');
    end;

    local procedure VerifyRole(RoleId: Code[20]; Subject: Text[250]; LanguageId: Integer): Text
    var
        StorageSetup: Record "Storage Setup ori";
        Entry: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
        Item: JsonToken;
        Notes: JsonArray;
        ExpectedNext: Text;
    begin
        // [GIVEN] Our own ready Mock setup, before reducing permissions. Never warm up Help.Apps.Get.
        LowerPermissions.StopLoggingNAVPermissions();
        StorageSetup.DeleteAll(true);
        StorageSetup.Init();
        StorageSetup.Code := 'BIFT-336';
        StorageSetup."Storage Type" := StorageSetup."Storage Type"::Mock;
        StorageSetup.Enabled := true;
        StorageSetup.Insert(true);
        AssertNoAppGrant(PlumbingRoleTok);
        if RoleId = UpperCase(ReadRoleTok) then
            AssertNoAppGrant(RoleId);
        Send("Message Type ori"::"Help.Storage.Get", '', 1033);
        LowerPermissions.StartLoggingNAVPermissions();
        LowerPermissions.SetExactPermissionSet(PlumbingRoleTok);
        LowerPermissions.AddPermissionSet(RoleId);
        Assert.AreEqual(RoleId = UpperCase(FullRoleTok), StorageSetup.ReadPermission(), 'Read must lack setup access; Full includes the unchanged app extension.');
        // [WHEN] Dispatching the requested app with only the actual Foundation role and test plumbing.
        Response := Send("Message Type ori"::"Help.Apps.Get", Subject, LanguageId);
        LowerPermissions.StopLoggingNAVPermissions();
        // [THEN] Both apps succeed; unreadable setup is explicitly unknown and links to no action.
        Assert.AreEqual('Success', TextOf(Response, 'status'), 'Help.Apps.Get must succeed.');
        Assert.IsTrue(Response.Get('result', Token), 'The response includes a result.');
        Entry := Token.AsObject();
        if Subject = '' then
            Entry := FindAttachments(Entry);
        if Subject = 'Bifrost Foundation' then begin
            Assert.AreEqual('Bifrost Foundation', TextOf(Entry, 'name'), 'Foundation is the other app.');
            if Entry.Get('setupSteps', Token) then
                foreach Item in Token.AsArray() do
                    Assert.IsFalse(TextOf(Item.AsObject(), 'code') in ['CONNECTION', 'ACCOUNT', 'ENABLED'], 'Foundation must not receive storage steps.');
            StorageSetup.DeleteAll(true);
            exit('');
        end;
        Assert.AreEqual('app', TextOf(Entry, 'statusSource'), 'The status comes from the app subscriber.');
        Assert.IsTrue(Entry.Get('ready', Token), 'Ready must be explicit.');
        Assert.AreEqual(RoleId = UpperCase(FullRoleTok), Token.AsValue().AsBoolean(), 'Unreadable setup must never report the seeded ready connection.');
        if RoleId = UpperCase(FullRoleTok) then begin
            Assert.AreEqual('Storage.Account.List', TextOf(Entry, 'nextMessageType'), 'The readable ready response stays unchanged.');
            Assert.IsTrue(Entry.Get('setupSteps', Token), 'Readable detail retains three steps.');
            Assert.AreEqual(3, Token.AsArray().Count(), 'All readable setup steps remain.');
        end else begin
            ExpectedNext := 'The storage setup cannot be read. An administrator can assign the BIFROST Attach ori permission set.';
            if LanguageId = 1039 then
                ExpectedNext := 'Ekki er hægt að lesa uppsetningu geymslu. Kerfisstjóri getur úthlutað heimildasamstæðunni BIFROST Attach ori.';
            Assert.AreEqual(ExpectedNext, TextOf(Entry, 'nextStep'), 'Unreadable setup guidance follows the requested language.');
            Assert.IsFalse(Entry.Contains('nextPageUrl'), 'Unknown setup must not link to a page.');
            Assert.IsFalse(Entry.Contains('nextMessageType'), 'Unknown setup must not recommend a message type.');
            if Entry.Get('setupSteps', Token) then
                Assert.AreEqual(0, Token.AsArray().Count(), 'Unknown connection/account/enabled states must not be returned.');
        end;
        if Subject <> '' then begin
            Assert.IsTrue(Entry.Get('notes', Token), 'Detail retains both existing notes.');
            Notes := Token.AsArray();
            Assert.AreEqual(2, Notes.Count(), 'Both local-only and Data Exchange notes remain.');
            Notes.Get(0, Token);
            ExpectedNext := 'Readiness checks local setup only. Provider access and credentials are not tested.';
            if LanguageId = 1039 then
                ExpectedNext := 'Tilbúin-staða athugar aðeins staðbundna uppsetningu. Aðgangur og skilríki geymsluveitu eru ekki prófuð.';
            Assert.AreEqual(ExpectedNext, Token.AsValue().AsText(), 'The local-only note is unchanged.');
            Notes.Get(1, Token);
            ExpectedNext := 'Data Exchange definitions are configured separately for each import or export workflow.';
            if LanguageId = 1039 then
                ExpectedNext := 'Skilgreiningar gagnaskipta eru settar upp sérstaklega fyrir hvert inn- eða útflutningsferli.';
            Assert.AreEqual(ExpectedNext, Token.AsValue().AsText(), 'The Data Exchange note is unchanged.');
        end else begin
            Assert.IsFalse(Entry.Contains('notes'), 'Overview omits detail notes.');
            Assert.IsFalse(Entry.Contains('setupSteps'), 'Overview omits detail steps.');
        end;
        StorageSetup.DeleteAll(true);
        exit(TextOf(Entry, 'nextStep'));
    end;

    local procedure AssertNoAppGrant(RoleId: Code[20])
    var
        Permission: Record "Expanded Permission";
    begin
        Permission.SetRange("Role ID", RoleId);
        Assert.IsFalse(Permission.IsEmpty(), 'The exact role must exist.');
        Permission.SetRange("Object ID", 10035135, 10035234);
        Assert.IsTrue(Permission.IsEmpty(), 'This role must grant no Attachments object.');
        Permission.SetRange("Object ID", 0);
        Permission.SetRange("Object Type", Permission."Object Type"::Codeunit);
        Assert.IsTrue(Permission.IsEmpty(), 'This role must not grant execute on all codeunits.');
    end;

    local procedure Send(MessageType: Enum "Message Type ori"; Subject: Text[250]; LanguageId: Integer) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        ResponseBlob: Codeunit "Temp Blob";
        Request: BigText;
        ResponseContent: BigText;
        ResponseStream: InStream;
        EmptyTaskId: Guid;
        MessageId: Guid;
        ResponseTime: Duration;
        ResponseContentType: Text[100];
        ResponseText: Text;
    begin
        Request.AddText('{}');
        Dispatcher.EnqueueAndProcess(MessageType, "Message Version ori"::"1.0", Subject, '', 'application/json', Request, EmptyTaskId, LanguageId, MessageId, ResponseBlob, ResponseContentType, ResponseTime, true);
        ResponseBlob.CreateInStream(ResponseStream, TextEncoding::UTF8);
        ResponseContent.Read(ResponseStream);
        ResponseContent.GetSubText(ResponseText, 1);
        Assert.IsTrue(Response.ReadFrom(ResponseText), 'Dispatcher returns JSON.');
        Assert.AreEqual('Success', TextOf(Response, 'status'), CopyStr(ResponseText, 1, 1000));
    end;

    local procedure FindAttachments(Result: JsonObject): JsonObject
    var
        Bucket: Text;
        Token: JsonToken;
        Item: JsonToken;
    begin
        foreach Bucket in Result.Keys() do
            if Result.Get(Bucket, Token) then
                if Token.IsArray() then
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
    end;
}
