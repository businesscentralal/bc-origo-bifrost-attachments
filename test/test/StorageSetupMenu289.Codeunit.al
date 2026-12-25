namespace Origo.Bifrost.Attachments.Test;

using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.Environment.Configuration;

/// <summary>
/// Story #289: the permission cases of the Attachments setup action on the Bifröst page. The tests run with lowered
/// permissions (not SUPER) and give the same result before and after the setup actionref is added to the menu bar.
/// A TestPage cannot read a promoted actionref, so the action it points to is tested.
/// </summary>
codeunit 96276 "Storage Setup Menu 289 ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        LibraryAssert: Codeunit System.TestLibraries.Utilities."Library Assert";
        LowerPermissions: Codeunit "Library - Lower Permissions";

    /// <summary>The Full role (Foundation's BIFROST Full ori, extended by this app) sees and opens the setup.</summary>
    [Test]
    procedure SetupAction_FullPermissions_VisibleEnabledAndOpens()
    var
        AttachmentsSetupPage: Page "Attachments Setup ori";
        Bifrost: TestPage "Bifrost ori";
        AttachmentsSetup: TestPage "Attachments Setup ori";
    begin
        // Story #289, AC2 | Time: independent of Today/WorkDate | Risk: permissions
        LowerTo('BIFROST Full ori');
        Bifrost.OpenView();
        LibraryAssert.IsTrue(Bifrost.AttachmentsSetup.Visible(), 'Full: the setup action must be visible.');
        LibraryAssert.IsTrue(Bifrost.AttachmentsSetup.Enabled(), 'Full: the setup action must be enabled.');
        AttachmentsSetup.Trap();
        Bifrost.AttachmentsSetup.Invoke();
        LibraryAssert.AreEqual(AttachmentsSetupPage.Caption(), AttachmentsSetup.Caption(), 'Full: the setup page must open.');
        AttachmentsSetup.Close();
        Bifrost.Close();
        LowerPermissions.StopLoggingNAVPermissions();
    end;

    /// <summary>The Read role opens the Bifröst page; the setup action is not on it.</summary>
    [Test]
    procedure SetupAction_ReadPermissions_NotAvailable()
    begin
        // Story #289, AC2 | Time: independent of Today/WorkDate | Risk: permissions
        LowerTo('BIFROST Read ori');
        VerifyNotAvailable();
        LowerPermissions.StopLoggingNAVPermissions();
    end;

    /// <summary>A set that opens the Bifröst page but not the setup page: the setup action is not available.</summary>
    [Test]
    procedure SetupAction_PageOnlyPermissions_NotAvailable()
    begin
        // Story #289, AC2 | Time: independent of Today/WorkDate | Risk: permissions
        LowerTo('');
        VerifyNotAvailable();
        LowerPermissions.StopLoggingNAVPermissions();
    end;

    local procedure LowerTo(RoleId: Code[20])
    begin
        ResetBifrostPageNotice();
        Commit();
        LowerPermissions.StartLoggingNAVPermissions();
        LowerPermissions.SetExactPermissionSet('Att289 Plumbing ori');
        if RoleId <> '' then
            LowerPermissions.AddPermissionSet(RoleId);
        LibraryAssert.IsTrue(LowerPermissions.HasChangedPermissions(), 'Permission enforcement must be active.');
    end;

    /// <summary>
    /// The first time a user opens the Bifröst page, Foundation registers and disables a notice in My Notifications.
    /// Without this the result depends on whether the test user has opened the page before.
    /// </summary>
    local procedure ResetBifrostPageNotice()
    var
        MyNotifications: Record "My Notifications";
        BifrostPageNoticeIdTok: Label 'c1630f27-4b11-4e6a-9d4f-8a1e5c3b7d16', Locked = true;
    begin
        MyNotifications.SetRange("User Id", UserId());
        MyNotifications.SetRange("Notification Id", BifrostPageNoticeIdTok);
        MyNotifications.DeleteAll();
    end;

    local procedure VerifyNotAvailable()
    var
        Bifrost: TestPage "Bifrost ori";
    begin
        Bifrost.OpenView();
        // The client removes an action whose page the user may not run, so the TestPage cannot find it.
        asserterror LibraryAssert.IsFalse(Bifrost.AttachmentsSetup.Visible(), 'The setup action must not be on the page.');
        LibraryAssert.ExpectedErrorCode('TestActionNotFound');
        Bifrost.Close();
    end;
}
