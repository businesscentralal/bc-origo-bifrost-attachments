namespace Origo.Bifrost.Attachments.Test;

using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.IO;

/// <summary>Issue 301: event setup reads are inherent; writes require the Attachments capability.</summary>
codeunit 96222 "Storage Event Rights301 ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;
    RequiredTestIsolation = Function;

    /// <summary>Issue 342 AC2: the Data Exchange capability can read a partial progress sample.</summary>
    [Test]
    procedure AC02_RestrictedImportProgressSample()
    var
        Entry: Record "Data Exch.";
        LineDef: Record "Data Exch. Line Def";
        Mapping: Record "Data Exch. Mapping";
        Fixture: Codeunit "DataExch Fixture ori";
        ImportMgt: Codeunit "DataExch Import Mgt ori";
        LibraryAssert: Codeunit System.TestLibraries.Utilities."Library Assert";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Snapshot: RecordRef;
        ImportEvent: Interface "Bifrost Event ori";
        Values: JsonObject;
        DefCode: Code[20];
        EmptyGuid: Guid;
    begin
        DefCode := Fixture.CreateImportDefinition(0);
        Entry."Data Exch. Def Code" := DefCode;
        Entry.Insert();
        ImportMgt.InsertLink(Entry."Entry No.", EmptyGuid, 'DataExchange.Import.Run', '', '');
        LineDef.Get(DefCode, 'LINES');
        LineDef.Code := 'XOTHER';
        LineDef.Insert();
        Mapping.Get(DefCode, 'LINES', Database::"DataExch Test Target ori");
        Mapping."Data Exch. Line Def Code" := 'XOTHER';
        Mapping.Insert();
        ImportMgt.RecordCompletedLine(Entry."Entry No.", 'LINES');
        LowerPermissions.SetExactPermissionSet('BIFROST DataExch ori');
        LowerPermissions.AddPermissionSet('Att321 Reader ori');
        ImportEvent := "Bifrost Event Type ori"::"DataExch Import Finished ori";
        LibraryAssert.IsTrue(ImportEvent.GetSample('', Snapshot, Values), 'Restricted sample is readable.');
        LibraryAssert.AreEqual('PartlyProcessed', Fixture.ReadText(Values, 'result'), 'Restricted progress agrees.');
    end;

    /// <summary>AC7: a restricted caller reads settings but cannot set or delete them.</summary>
    [Test]
    procedure AC07_RestrictedSettings()
    var
        Setup: Record "Storage File Event Setup ori";
        LibraryAssert: Codeunit System.TestLibraries.Utilities."Library Assert";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        EventSetup: Interface "Bifrost Event Setup ori";
        Settings: JsonObject;
    begin
        LowerPermissions.SetExactPermissionSet('BIFROST Attach ori');
        LowerPermissions.AddPermissionSet('Att321 Reader ori');
        EventSetup := "Bifrost Event Type ori"::"Storage File Arrived ori";
        Settings.Add('folder', 'X301');
        EventSetup.SetSettings('X301-RIGHTS', Settings);
        LowerPermissions.SetExactPermissionSet('Att321 Reader ori');
        LibraryAssert.IsFalse(Setup.WritePermission(), 'The restricted role has no settings write permission.');
        EventSetup.GetSettings('X301-RIGHTS', Settings);
        LibraryAssert.IsTrue(Settings.Contains('folder'), 'Inherent read works.');
        asserterror EventSetup.SetSettings('X301-RIGHTS', Settings);
        LibraryAssert.ExpectedErrorCode('Dialog');
        asserterror EventSetup.DeleteSettings('X301-RIGHTS');
        LibraryAssert.ExpectedErrorCode('Dialog');
    end;
}
