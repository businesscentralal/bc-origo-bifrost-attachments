namespace Origo.Bifrost.Attachments.Test;

using Origo.Bifrost;
using Origo.Bifrost.Attachments;

/// <summary>Issue 301: event setup reads are inherent; writes require the Attachments capability.</summary>
codeunit 96222 "Storage Event Rights301 ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;
    RequiredTestIsolation = Function;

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
