namespace Origo.Bifrost.Attachments.Test;

using Origo.Bifrost.Attachments;
using System.Apps;
using System.Environment.Configuration;
using System.ExternalFileStorage;
using System.Media;
using System.Reflection;

/// <summary>
/// Issue 351: the Attachments setup wizard has an introduction and a storage connection step, and nothing about HTTP for
/// this app. The caption-free checks give the same result in English and Icelandic.
/// </summary>
codeunit 96231 "Storage Wizard 351 Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;
    RequiredTestIsolation = Function;

    var
        LibraryAssert: Codeunit System.TestLibraries.Utilities."Library Assert";
        FileAccountWizardOpened: Boolean;
        ConnectionCodeTok: Label 'BIFTS-WIZ351', Locked = true;
        AddedCodeTok: Label 'BIFTS-WIZ351B', Locked = true;

    /// <summary>AC1: Next goes from the introduction straight to the storage connection, the last step. Back returns.</summary>
    [Test]
    procedure AC1_Next_GoesFromIntroductionToStorageConnection()
    var
        Wizard: TestPage "Storage Setup Wizard ori";
    begin
        // Time: independent of Today/WorkDate | Risk: setup
        Initialize();
        InsertConnection(ConnectionCodeTok);

        Wizard.OpenEdit();
        AssertIntroduction(Wizard);

        Wizard.ActionNext.Invoke();
        AssertStorageConnection(Wizard);
        LibraryAssert.IsTrue(Wizard.ConnectionList.GoToKey(ConnectionCodeTok), 'The connection must be in the list.');
        LibraryAssert.IsFalse(Wizard.ConnectionList.Editable(), 'The connection list must be read-only.');

        Wizard.ActionBack.Invoke();
        AssertIntroduction(Wizard);
        Wizard.Close();
        LibraryAssert.IsFalse(IsWizardComplete(), 'Closing without Finish must not complete the setup.');
    end;

    /// <summary>AC1: the wizard page has no HTTP field.</summary>
    [Test]
    procedure AC1_WizardHasNoHttpField()
    var
        PageControlField: Record "Page Control Field";
    begin
        PageControlField.SetRange(PageNo, Page::"Storage Conn. Part ori");
        LibraryAssert.RecordIsNotEmpty(PageControlField);
        PageControlField.SetRange(PageNo, Page::"Storage Setup Wizard ori");
        PageControlField.SetFilter(ControlName, '@*http*');
        LibraryAssert.RecordIsEmpty(PageControlField);
    end;

    /// <summary>AC1: a completed setup opens on the storage connection step.</summary>
    [Test]
    procedure AC1_CompletedSetup_OpensOnStorageConnection()
    var
        GuidedExperience: Codeunit "Guided Experience";
        Wizard: TestPage "Storage Setup Wizard ori";
    begin
        Initialize();
        GuidedExperience.CompleteAssistedSetup(ObjectType::Page, Page::"Storage Setup Wizard ori");

        Wizard.OpenEdit();
        AssertStorageConnection(Wizard);
        Wizard.Close();
    end;

    /// <summary>AC1: Finish works without a connection and completes the assisted setup.</summary>
    [Test]
    procedure AC1_FinishWithoutConnection_CompletesSetup()
    var
        StorageSetup: Record "Storage Setup ori";
        Wizard: TestPage "Storage Setup Wizard ori";
    begin
        Initialize();
        StorageSetup.DeleteAll(false);

        Wizard.OpenEdit();
        Wizard.ActionNext.Invoke();
        LibraryAssert.IsFalse(Wizard.ConnectionList.First(), 'The connection list must be empty.');
        Wizard.ActionFinish.Invoke();

        LibraryAssert.IsTrue(IsWizardComplete(), 'Finish must complete the assisted setup.');
        LibraryAssert.RecordIsEmpty(StorageSetup);
    end;

    /// <summary>AC1: the two actions open the Microsoft wizard and the connection list. A new connection shows on return.</summary>
    [Test]
    [HandlerFunctions('FileAccountWizardHandler,StorageSetupHandler')]
    procedure AC1_ConnectionActions_OpenSetupPagesAndRefreshTheList()
    var
        Wizard: TestPage "Storage Setup Wizard ori";
    begin
        Initialize();
        InsertConnection(ConnectionCodeTok);
        Commit(); // Page.RunModal is not allowed in a write transaction; the test isolation removes the data

        Wizard.OpenEdit();
        Wizard.ActionNext.Invoke();
        Wizard.FileAccountWizard.Invoke();
        LibraryAssert.IsTrue(FileAccountWizardOpened, 'The Microsoft file account wizard must open.');

        Wizard.StorageSetup.Invoke();
        LibraryAssert.IsTrue(Wizard.ConnectionList.GoToKey(AddedCodeTok), 'The new connection must be in the list.');
        AssertStorageConnection(Wizard);
        Wizard.Close();
    end;

    /// <summary>AC4: a wizard run leaves Allow HttpClient Requests on, and an existing connection as it was.</summary>
    [Test]
    procedure AC4_Finish_KeepsHttpOnAndConnection()
    begin
        VerifyFinishKeepsSetup(true);
    end;

    /// <summary>AC4: a wizard run leaves Allow HttpClient Requests off, and an existing connection as it was.</summary>
    [Test]
    procedure AC4_Finish_KeepsHttpOffAndConnection()
    begin
        VerifyFinishKeepsSetup(false);
    end;

    /// <summary>An ordinary user with the Full role runs the wizard to the end; the wizard needs no write right to the extension settings.</summary>
    [Test]
    procedure FullRole_RunsWizardToFinish()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Wizard: TestPage "Storage Setup Wizard ori";
    begin
        // Risk: permissions
        Initialize();
        InsertConnection(ConnectionCodeTok);
        Commit(); // the lowered session reads the fixture; the test isolation removes it

        LowerPermissions.StartLoggingNAVPermissions();
        LowerPermissions.SetExactPermissionSet('Att289 Plumbing ori');
        LowerPermissions.AddPermissionSet('D365 READ'); // the base rights of an ordinary user, without them the list is hidden
        LowerPermissions.AddPermissionSet('BIFROST Full ori');
        LibraryAssert.IsTrue(LowerPermissions.HasChangedPermissions(), 'Permission enforcement must be active.');
        Wizard.OpenEdit();
        Wizard.ActionNext.Invoke();
        LibraryAssert.IsTrue(Wizard.ConnectionList.GoToKey(ConnectionCodeTok), 'The connection must be in the list.');
        Wizard.ActionFinish.Invoke();
        LowerPermissions.StopLoggingNAVPermissions();

        LowerPermissions.SetOutsideO365Scope();
        LibraryAssert.IsTrue(IsWizardComplete(), 'Finish must complete the assisted setup.');
    end;

    local procedure VerifyFinishKeepsSetup(HttpAllowed: Boolean)
    var
        OldSetting: Record "NAV App Setting";
        NavAppSetting: Record "NAV App Setting";
        StorageSetup: Record "Storage Setup ori";
        Wizard: TestPage "Storage Setup Wizard ori";
        AttachmentsInfo: ModuleInfo;
        Existed: Boolean;
        Before: Text;
    begin
        Initialize();
        InsertConnection(ConnectionCodeTok);
        StorageSetup.Get(ConnectionCodeTok);
        Before := Format(StorageSetup);
        NavApp.GetModuleInfo(AttachmentsAppId(), AttachmentsInfo);
        Existed := OldSetting.Get(AttachmentsInfo.Id());
        if not Existed then begin
            NavAppSetting."App ID" := AttachmentsInfo.Id();
            NavAppSetting.Insert();
        end;
        NavAppSetting.Get(AttachmentsInfo.Id());
        NavAppSetting."Allow HttpClient Requests" := HttpAllowed;
        NavAppSetting.Modify();

        Wizard.OpenEdit();
        Wizard.ActionNext.Invoke();
        Wizard.ActionFinish.Invoke();

        LibraryAssert.IsTrue(IsWizardComplete(), 'Finish must complete the assisted setup.');
        NavAppSetting.Get(AttachmentsInfo.Id());
        LibraryAssert.AreEqual(HttpAllowed, NavAppSetting."Allow HttpClient Requests", 'The wizard must not change Allow HttpClient Requests.');
        StorageSetup.Get(ConnectionCodeTok);
        LibraryAssert.AreEqual(Before, Format(StorageSetup), 'The wizard must not change an existing connection.');

        StorageSetup.Delete(false);
        if Existed then begin
            NavAppSetting."Allow HttpClient Requests" := OldSetting."Allow HttpClient Requests";
            NavAppSetting.Modify();
        end else
            NavAppSetting.Delete();
    end;

    local procedure Initialize()
    var
        StorageSetup: Record "Storage Setup ori";
        GuidedExperience: Codeunit "Guided Experience";
    begin
        FileAccountWizardOpened := false;
        StorageSetup.SetFilter(Code, '%1|%2', ConnectionCodeTok, AddedCodeTok);
        StorageSetup.DeleteAll(false);
        if not GuidedExperience.Exists("Guided Experience Type"::"Assisted Setup", ObjectType::Page, Page::"Storage Setup Wizard ori") then
            GuidedExperience.InsertAssistedSetup(
                ConnectionCodeTok, ConnectionCodeTok, ConnectionCodeTok, 0, ObjectType::Page, Page::"Storage Setup Wizard ori",
                "Assisted Setup Group"::Extensions, '', "Video Category"::Uncategorized, '');
        GuidedExperience.ResetAssistedSetup(ObjectType::Page, Page::"Storage Setup Wizard ori");
        LibraryAssert.IsFalse(IsWizardComplete(), 'The setup must start as not complete.');
    end;

    local procedure InsertConnection(ConnectionCode: Code[20])
    var
        StorageSetup: Record "Storage Setup ori";
    begin
        StorageSetup.Init();
        StorageSetup.Code := ConnectionCode;
        StorageSetup.Description := ConnectionCode;
        StorageSetup."Storage Type" := StorageSetup."Storage Type"::"Test Mock";
        StorageSetup.Enabled := true;
        StorageSetup.Insert();
    end;

    local procedure IsWizardComplete(): Boolean
    var
        GuidedExperience: Codeunit "Guided Experience";
    begin
        exit(GuidedExperience.IsAssistedSetupComplete(ObjectType::Page, Page::"Storage Setup Wizard ori"));
    end;

    local procedure AttachmentsAppId(): Guid
    begin
        exit('672df32a-a0c5-4a22-b591-0efa38023e95');
    end;

    local procedure AssertIntroduction(var Wizard: TestPage "Storage Setup Wizard ori")
    begin
        LibraryAssert.IsTrue(Wizard.ActionNext.Visible(), 'Introduction: Next must be available.');
        LibraryAssert.IsFalse(Wizard.ActionBack.Enabled(), 'Introduction: Back must be disabled.');
        LibraryAssert.IsFalse(Wizard.ActionFinish.Visible(), 'Introduction: Finish must be hidden.');
        LibraryAssert.IsFalse(Wizard.FileAccountWizard.Visible(), 'Introduction: Storage Setup Wizard must be hidden.');
        LibraryAssert.IsFalse(Wizard.StorageSetup.Visible(), 'Introduction: Bifrost Storage Setup must be hidden.');
    end;

    local procedure AssertStorageConnection(var Wizard: TestPage "Storage Setup Wizard ori")
    begin
        LibraryAssert.IsFalse(Wizard.ActionNext.Visible(), 'Storage connection: it must be the last step.');
        LibraryAssert.IsTrue(Wizard.ActionBack.Enabled(), 'Storage connection: Back must be enabled.');
        LibraryAssert.IsTrue(Wizard.ActionFinish.Visible(), 'Storage connection: Finish must be available.');
        LibraryAssert.IsTrue(Wizard.FileAccountWizard.Visible(), 'Storage connection: Storage Setup Wizard must be available.');
        LibraryAssert.IsTrue(Wizard.StorageSetup.Visible(), 'Storage connection: Bifrost Storage Setup must be available.');
    end;

    [ModalPageHandler]
    procedure FileAccountWizardHandler(var FileAccountWizard: TestPage "File Account Wizard")
    begin
        FileAccountWizardOpened := true;
    end;

    [ModalPageHandler]
    procedure StorageSetupHandler(var StorageSetupList: TestPage "Storage Setup ori")
    begin
        LibraryAssert.IsTrue(StorageSetupList.GoToKey(ConnectionCodeTok), 'The Bifrost connection list must open.');
        InsertConnection(AddedCodeTok);
    end;
}
