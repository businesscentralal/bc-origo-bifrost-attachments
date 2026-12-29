namespace Origo.Bifrost.Attachments.Test;

using Microsoft.EServices.EDocument;
using Microsoft.Foundation.Attachment;
using Microsoft.Sales.Customer;
using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.IO;
using System.Environment;
using System.Reflection;
using System.Security.AccessControl;

/// <summary>
/// #321: Foundation raises the data guard events in the caller's session. A user without any permission set of this app
/// must read unrelated tables, and the guards must still refuse the protected tables and fields for that user.
/// The reader is a dashboard viewer (BIFROST DashView ori), a role without execute on the guard codeunit. BIFROST API ori
/// grants execute on all codeunits, so it cannot show the fault; it is used only for Data.Records.Set, which the viewer may not run.
/// </summary>
codeunit 96277 "Storage Guard Rights 321 ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;
    RequiredTestIsolation = Function;

    var
        LibraryAssert: Codeunit System.TestLibraries.Utilities."Library Assert";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        ApiRoleTok: Label 'BIFROST API ori', Locked = true;
        DashboardViewerRoleTok: Label 'BIFROST DashView ori', Locked = true;
        CustomerViewTok: Label 'WHERE(No.=CONST(%1))', Comment = '%1 = customer number', Locked = true;
        FieldClosedTok: Label 'Document Attachment field %1 must stay write restricted.', Comment = '%1 = field number', Locked = true;
        MissingPropertyTok: Label '%1 %2: InherentPermissions "%3", InherentEntitlements "%4"', Comment = '%1 = codeunit ID, %2 = codeunit name, %3 = inherent permissions, %4 = inherent entitlements', Locked = true;
        ReaderRoleTok: Label 'Att321 Reader ori', Locked = true;
        ReadClosedTok: Label 'Table %1 must stay read restricted.', Comment = '%1 = table number', Locked = true;
        WriteClosedForceTok: Label 'Table %1 must stay write restricted with force.', Comment = '%1 = table number', Locked = true;
        WriteClosedTok: Label 'Table %1 must stay write restricted.', Comment = '%1 = table number', Locked = true;

    /// <summary>A user without this app's permission sets reads an unrelated table in English.</summary>
    [Test]
    procedure DataRecordsGet_UnrelatedTable_NoAppPermissions_English()
    begin
        // Issue #321, test 1 | Time: independent of Today/WorkDate | Risk: permissions
        AssertCustomerIsRead(1033);
    end;

    /// <summary>A user without this app's permission sets reads an unrelated table in Icelandic.</summary>
    [Test]
    procedure DataRecordsGet_UnrelatedTable_NoAppPermissions_Icelandic()
    begin
        // Issue #321, test 1 | Time: independent of Today/WorkDate | Risk: permissions
        AssertCustomerIsRead(1039);
    end;

    /// <summary>The generic read of upload sessions is refused as a restricted table, not as a missing right.</summary>
    [Test]
    procedure DataRecordsGet_UploadSession_NoAppPermissions_Refused()
    var
        Request: JsonObject;
    begin
        // Issue #321, test 2 | Time: independent of Today/WorkDate | Risk: permissions
        Request.Add('tableId', Database::"Storage Upload Session ori");
        AssertRefusedInBothLanguages("Message Type ori"::"Data.Records.Get", Request, Format(Database::"Storage Upload Session ori", 0, 9));
    end;

    /// <summary>The generic write of the storage setup is refused as a restricted table, not as a missing right.</summary>
    [Test]
    procedure DataRecordsSet_StorageSetup_NoAppPermissions_Refused()
    var
        StorageSetup: Record "Storage Setup ori";
        Request: JsonObject;
        SetupCode: Code[20];
    begin
        // Issue #321, test 2 | Time: independent of Today/WorkDate | Risk: permissions
        SetupCode := NewCode();
        Request := SetRequest(Database::"Storage Setup ori", 'Code', SetupCode, 'Enabled', 'true');
        AssertRefusedInBothLanguages("Message Type ori"::"Data.Records.Set", Request, Format(Database::"Storage Setup ori", 0, 9));
        LibraryAssert.IsFalse(StorageSetup.Get(SetupCode), 'A refused write must not create a row.');
    end;

    /// <summary>The generic write of the data exchange type on an incoming document is refused and the document is unchanged.</summary>
    [Test]
    procedure DataRecordsSet_IncomingDocumentType_NoAppPermissions_Refused()
    var
        IncomingDocument: Record "Incoming Document";
        Request: JsonObject;
    begin
        // Issue #321, test 2 | Time: independent of Today/WorkDate | Risk: permissions
        LowerPermissions.StopLoggingNAVPermissions();
        IncomingDocument.Init();
        IncomingDocument.Insert();
        Request := SetRequest(Database::"Incoming Document", 'Entry No.', Format(IncomingDocument."Entry No.", 0, 9), 'Data Exchange Type', 'X321');
        AssertRefusedInBothLanguages("Message Type ori"::"Data.Records.Set", Request, Format(Database::"Incoming Document", 0, 9));
        IncomingDocument.Get(IncomingDocument."Entry No.");
        LibraryAssert.AreEqual('', IncomingDocument."Data Exchange Type", 'A refused write must not change the document.');
    end;

    /// <summary>Every guarded table and field has the same answer for that user as before.</summary>
    [Test]
    procedure Guards_NoAppPermissions_SameTablesAndFields()
    var
        IncomingDocument: Record "Incoming Document";
        TempArgument: Record "Message Argument ori" temporary;
        WritePolicy: Codeunit "Write Policy ori";
        FieldNo: Integer;
        TableNo: Integer;
    begin
        // Issue #321, expected 2 | Time: independent of Today/WorkDate | Risk: permissions
        LowerToReader();
        foreach TableNo in ReadRestrictedTables() do
            LibraryAssert.IsTrue(TempArgument.IsTableReadRestrictedForDataRecords(TableNo), StrSubstNo(ReadClosedTok, TableNo));
        foreach TableNo in WriteRestrictedTables() do begin
            LibraryAssert.IsTrue(TempArgument.IsTableWriteRestrictedForDataRecords(TableNo, false), StrSubstNo(WriteClosedTok, TableNo));
            LibraryAssert.IsTrue(TempArgument.IsTableWriteRestrictedForDataRecords(TableNo, true), StrSubstNo(WriteClosedForceTok, TableNo));
        end;
        for FieldNo := 8750 to 8753 do
            LibraryAssert.IsTrue(WritePolicy.IsFieldWriteRestrictedForDataRecords(Database::"Document Attachment", FieldNo), StrSubstNo(FieldClosedTok, FieldNo));
        LibraryAssert.IsTrue(WritePolicy.IsFieldWriteRestrictedForDataRecords(Database::"Incoming Document", IncomingDocument.FieldNo("Data Exchange Type")), 'Incoming Document Data Exchange Type must stay write restricted.');
        // The boundary: tables and fields next to the guarded ones stay open.
        LibraryAssert.IsFalse(TempArgument.IsTableReadRestrictedForDataRecords(Database::"Storage Setup ori"), 'The storage setup stays readable through the guard.');
        LibraryAssert.IsFalse(TempArgument.IsTableReadRestrictedForDataRecords(Database::Customer), 'Customer is not read restricted.');
        LibraryAssert.IsFalse(TempArgument.IsTableWriteRestrictedForDataRecords(Database::Customer, false), 'Customer is not write restricted.');
        LibraryAssert.IsFalse(WritePolicy.IsFieldWriteRestrictedForDataRecords(Database::"Incoming Document", IncomingDocument.FieldNo(Description)), 'Incoming Document Description is not write restricted.');
        LowerPermissions.StopLoggingNAVPermissions();
    end;

    /// <summary>Execute is the only inherent right: the user still cannot read or write this app's setup.</summary>
    [Test]
    procedure InherentExecute_GivesNoDataAccess()
    var
        StorageSetup: Record "Storage Setup ori";
    begin
        // Issue #321, expected 2 | Time: independent of Today/WorkDate | Risk: permissions
        LowerToReader();
        LibraryAssert.IsFalse(StorageSetup.ReadPermission(), 'The user must not read the storage setup.');
        LibraryAssert.IsFalse(StorageSetup.WritePermission(), 'The user must not write the storage setup.');
        LowerPermissions.StopLoggingNAVPermissions();
    end;

    /// <summary>
    /// Fails when a codeunit of this app with an automatic subscriber on Message Argument ori lacks InherentPermissions = X or
    /// InherentEntitlements = X. A new guard codeunit is covered without a change here.
    /// </summary>
    [Test]
    procedure MessageArgumentSubscribers_HaveInherentExecute()
    var
        CodeUnitMetadata: Record "CodeUnit Metadata";
        EventSubscription: Record "Event Subscription";
        AttachmentsApp: ModuleInfo;
        Checked: List of [Integer];
        Missing: TextBuilder;
    begin
        // Issue #321, test 3 | Time: independent of Today/WorkDate | Risk: permissions
        LowerPermissions.StopLoggingNAVPermissions();
        NavApp.GetModuleInfo(AttachmentsAppId(), AttachmentsApp);
        EventSubscription.SetRange("Publisher Object Type", EventSubscription."Publisher Object Type"::Table);
        EventSubscription.SetRange("Publisher Object ID", Database::"Message Argument ori");
        EventSubscription.SetRange("Originating App Name", AttachmentsApp.Name());
        EventSubscription.SetFilter("Subscriber Instance", '<>%1', 'Manual');
        if EventSubscription.FindSet() then
            repeat
                if not Checked.Contains(EventSubscription."Subscriber Codeunit ID") then begin
                    Checked.Add(EventSubscription."Subscriber Codeunit ID");
                    CodeUnitMetadata.Get(EventSubscription."Subscriber Codeunit ID");
                    if (CodeUnitMetadata.InherentPermissions <> 'X') or (CodeUnitMetadata.InherentEntitlements <> 'X') then
                        Missing.AppendLine(StrSubstNo(MissingPropertyTok, CodeUnitMetadata.ID, CodeUnitMetadata.Name, CodeUnitMetadata.InherentPermissions, CodeUnitMetadata.InherentEntitlements));
                end;
            until EventSubscription.Next() = 0;
        LibraryAssert.IsTrue(Checked.Contains(Codeunit::"Storage Data Restriction ori"), 'The scan must find the known guard codeunit.');
        LibraryAssert.AreEqual('', Missing.ToText(), 'Codeunits with automatic subscribers on Message Argument ori need both properties set to X.');
    end;

    local procedure AssertCustomerIsRead(LanguageId: Integer)
    var
        Customer: Record Customer;
        Request: JsonObject;
        Response: JsonObject;
        ResponseText: Text;
    begin
        // [GIVEN] A customer of this test and a user without any permission set of this app.
        LowerPermissions.StopLoggingNAVPermissions();
        Customer.Init();
        Customer."No." := NewCode();
        Customer.Name := 'Guard rights 321';
        Customer.Insert();
        Request.Add('tableId', Database::Customer);
        Request.Add('tableView', StrSubstNo(CustomerViewTok, Customer."No."));
        LowerToReader();
        // [WHEN] The user reads that customer with the generic data type.
        Response := Send("Message Type ori"::"Data.Records.Get", Request, LanguageId);
        LowerPermissions.StopLoggingNAVPermissions();
        // [THEN] The customer is returned.
        Response.WriteTo(ResponseText);
        LibraryAssert.AreEqual('Success', ReadText(Response, 'status'), 'The read must succeed: ' + CopyStr(ResponseText, 1, 1000));
        LibraryAssert.IsTrue(ResponseText.Contains(Customer."No."), 'The customer must be returned: ' + CopyStr(ResponseText, 1, 1000));
        LibraryAssert.IsTrue(ResponseText.Contains('Guard rights 321'), 'The customer name must be returned.');
    end;

    local procedure AssertRefusedInBothLanguages(MessageType: Enum "Message Type ori"; Request: JsonObject; ExpectedTableNo: Text)
    var
        English: Text;
        Icelandic: Text;
    begin
        English := AssertRefused(MessageType, Request, 1033, ExpectedTableNo);
        Icelandic := AssertRefused(MessageType, Request, 1039, ExpectedTableNo);
        LibraryAssert.AreNotEqual(English, Icelandic, 'The refusal follows the requested language.');
    end;

    local procedure AssertRefused(MessageType: Enum "Message Type ori"; Request: JsonObject; LanguageId: Integer; ExpectedTableNo: Text): Text
    var
        Response: JsonObject;
        ResponseText: Text;
    begin
        if MessageType = MessageType::"Data.Records.Set" then
            LowerToWriter()
        else
            LowerToReader();
        Response := Send(MessageType, Request, LanguageId);
        LowerPermissions.StopLoggingNAVPermissions();
        Response.WriteTo(ResponseText);
        LibraryAssert.AreEqual('Error', ReadText(Response, 'status'), 'The call must be refused: ' + CopyStr(ResponseText, 1, 1000));
        // A missing right names the codeunit and no table; the guard refusal names the table.
        LibraryAssert.IsTrue(ReadText(Response, 'error').Contains(ExpectedTableNo), 'The refusal must name the guarded table: ' + CopyStr(ResponseText, 1, 1000));
        LibraryAssert.IsFalse(ResponseText.Contains(Format(Codeunit::"Storage Data Restriction ori", 0, 9)), 'The refusal must not come from a missing execute right: ' + CopyStr(ResponseText, 1, 1000));
        exit(ReadText(Response, 'error'));
    end;

    local procedure Send(MessageType: Enum "Message Type ori"; Request: JsonObject; LanguageId: Integer) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseTime: Duration;
        EmptyTaskId: Guid;
        MessageId: Guid;
        RequestText: Text;
        ResponseText: Text;
        ResponseContentType: Text[100];
    begin
        Request.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        Dispatcher.EnqueueAndProcess(MessageType, "Message Version ori"::"1.0", '', '', 'application/json', RequestContent, EmptyTaskId, LanguageId, MessageId, ResponseContent, ResponseContentType, ResponseTime);
        ResponseContent.GetSubText(ResponseText, 1);
        LibraryAssert.IsTrue(Response.ReadFrom(ResponseText), 'Foundation must return a JSON response: ' + CopyStr(ResponseText, 1, 1000));
    end;

    /// <summary>A dashboard viewer who may read Customer. The execute right on the guard can only come from the codeunit itself.</summary>
    local procedure LowerToReader()
    begin
        LowerPermissions.StopLoggingNAVPermissions();
        AssertRoleHasNoAppGrant(DashboardViewerRoleTok);
        AssertRoleHasNoAppGrant(ReaderRoleTok);
        AssertRoleHasNoCodeunitWildcard(DashboardViewerRoleTok);
        AssertRoleHasNoCodeunitWildcard(ReaderRoleTok);
        LoadFoundationSession();
        LowerTo(DashboardViewerRoleTok);
    end;

    /// <summary>
    /// Foundation's internal codeunit Line Error Context ori is not in BIFROST DashView ori, so a user with that right must
    /// use it first in the session. Foundation's own test of the role (98503) also sends a message before it lowers the rights.
    /// Send a help type, never a generic data type: Business Central does not check execute again on a codeunit the session
    /// has loaded, so a data read here would load the guard codeunit and hide a missing right.
    /// </summary>
    local procedure LoadFoundationSession()
    var
        Request: JsonObject;
    begin
        Send("Message Type ori"::"Help.Storage.Get", Request, 1033);
    end;

    /// <summary>An API user without this app's permission sets, for the generic write.</summary>
    local procedure LowerToWriter()
    begin
        LowerPermissions.StopLoggingNAVPermissions();
        AssertRoleHasNoAppGrant(ApiRoleTok);
        AssertRoleHasNoAppGrant(ReaderRoleTok);
        LowerTo(ApiRoleTok);
    end;

    local procedure LowerTo(RoleId: Code[20])
    var
        StorageSetup: Record "Storage Setup ori";
    begin
        LowerPermissions.StartLoggingNAVPermissions();
        LowerPermissions.SetExactPermissionSet(ReaderRoleTok);
        LowerPermissions.AddPermissionSet(RoleId);
        LibraryAssert.IsFalse(StorageSetup.ReadPermission(), 'Restricted permissions must be active.');
    end;

    local procedure AssertRoleHasNoAppGrant(RoleId: Code[20])
    var
        ExpandedPermission: Record "Expanded Permission";
    begin
        ExpandedPermission.SetRange("Role ID", RoleId);
        LibraryAssert.IsFalse(ExpandedPermission.IsEmpty(), RoleId + ' must exist.');
        ExpandedPermission.SetRange("Object ID", 10035135, 10035234);
        LibraryAssert.IsTrue(ExpandedPermission.IsEmpty(), RoleId + ' must not grant an object of this app.');
    end;

    local procedure AssertRoleHasNoCodeunitWildcard(RoleId: Code[20])
    var
        ExpandedPermission: Record "Expanded Permission";
    begin
        ExpandedPermission.SetRange("Role ID", RoleId);
        ExpandedPermission.SetRange("Object Type", ExpandedPermission."Object Type"::Codeunit);
        ExpandedPermission.SetRange("Object ID", 0);
        LibraryAssert.IsTrue(ExpandedPermission.IsEmpty(), RoleId + ' must not grant all codeunits.');
    end;

    local procedure SetRequest(TableNo: Integer; KeyName: Text; KeyValue: Text; FieldName: Text; FieldValue: Text) Request: JsonObject
    var
        DataArray: JsonArray;
        Fields: JsonObject;
        PrimaryKey: JsonObject;
        RecordObject: JsonObject;
    begin
        PrimaryKey.Add(KeyName, KeyValue);
        Fields.Add(FieldName, FieldValue);
        RecordObject.Add('primaryKey', PrimaryKey);
        RecordObject.Add('fields', Fields);
        DataArray.Add(RecordObject);
        Request.Add('tableId', TableNo);
        Request.Add('data', DataArray);
    end;

    local procedure ReadRestrictedTables() Tables: List of [Integer]
    begin
        Tables.Add(Database::"Storage Upload Session ori");
        Tables.Add(Database::"Storage Upload Chunk ori");
    end;

    local procedure WriteRestrictedTables() Tables: List of [Integer]
    begin
        Tables.Add(Database::"Storage Upload Session ori");
        Tables.Add(Database::"Storage Upload Chunk ori");
        Tables.Add(Database::"Storage Setup ori");
        Tables.Add(Database::"Storage Attachment Link ori");
        Tables.Add(Database::"Storage Attach. Meta ori");
        Tables.Add(Database::"DataExch Entry Link ori");
        Tables.Add(Database::"DataExch Entry Line ori");
        Tables.Add(Database::"Data Exch.");
        Tables.Add(Database::"Data Exch. Field");
        Tables.Add(Database::"Data Exchange Type");
        Tables.Add(Database::"Data Exch. Def");
        Tables.Add(Database::"Data Exch. Line Def");
        Tables.Add(Database::"Data Exch. Column Def");
        Tables.Add(Database::"Data Exch. Mapping");
        Tables.Add(Database::"Data Exch. Field Mapping");
    end;

    local procedure AttachmentsAppId(): Guid
    begin
        exit('672df32a-a0c5-4a22-b591-0efa38023e95');
    end;

    local procedure NewCode(): Code[20]
    begin
        exit(CopyStr('X321' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, 20));
    end;

    local procedure ReadText(Json: JsonObject; PropertyName: Text): Text
    var
        Token: JsonToken;
    begin
        if Json.Get(PropertyName, Token) then
            if Token.IsValue() then
                exit(Token.AsValue().AsText());
    end;
}
