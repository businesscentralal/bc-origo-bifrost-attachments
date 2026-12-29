namespace Origo.Bifrost.Attachments;

using Origo.Bifrost;

/// <summary>Reports this app's local storage setup to Help.Apps.Get without contacting a storage provider.</summary>
codeunit 10035205 "Storage App Status Subscr ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Help Apps Events ori", 'OnGetAppStatus', '', false, false)]
    local procedure OnGetAppStatus(AppId: Guid; Detail: Boolean; var AppStatus: Codeunit "Help App Status ori")
    var
        StorageSetup: Record "Storage Setup ori";
        CurrentModule: ModuleInfo;
        HasConnection: Boolean;
        HasAccount: Boolean;
        IsEnabled: Boolean;
        Ready: Boolean;
        ConnectionLbl: Label 'Create a storage connection', Comment = 'is-IS=Stofnaðu geymslutengingu';
        AccountLbl: Label 'Select a file account for external storage', Comment = 'is-IS=Veldu skráareikning fyrir ytri geymslu';
        EnableLbl: Label 'Enable the configured connection', Comment = 'is-IS=Virkjaðu uppsettu tenginguna';
        CreateLbl: Label 'Open Bifrost Storage Setup and create a storage connection.', Comment = 'is-IS=Opnaðu Uppsetningu Bifröst geymslu og stofnaðu geymslutengingu.';
        SelectLbl: Label 'Select a file account on the storage connection. Mock storage needs no file account.', Comment = 'is-IS=Veldu skráareikning á geymslutengingunni. Sýndargeymsla þarf engan skráareikning.';
        EnableActionLbl: Label 'Enable a storage connection that has its required file account.', Comment = 'is-IS=Virkjaðu geymslutengingu sem hefur tilskilinn skráareikning.';
        ReadyLbl: Label 'List storage connections with Storage.Account.List, then choose an enabled connection.', Comment = 'is-IS=Sæktu geymslutengingar með Storage.Account.List og veldu síðan virka tengingu.';
        LocalOnlyLbl: Label 'Readiness checks local setup only. Provider access and credentials are not tested.', Comment = 'is-IS=Tilbúin-staða athugar aðeins staðbundna uppsetningu. Aðgangur og skilríki geymsluveitu eru ekki prófuð.';
        DataExchangeLbl: Label 'Data Exchange definitions are configured separately for each import or export workflow.', Comment = 'is-IS=Skilgreiningar gagnaskipta eru settar upp sérstaklega fyrir hvert inn- eða útflutningsferli.';
        CannotReadSetupLbl: Label 'The storage setup cannot be read. An administrator can assign the BIFROST Attach ori permission set.', Comment = 'is-IS=Ekki er hægt að lesa uppsetningu geymslu. Kerfisstjóri getur úthlutað heimildasamstæðunni BIFROST Attach ori.';
    begin
        NavApp.GetCurrentModuleInfo(CurrentModule);
        if AppId <> CurrentModule.Id then
            exit;

        if not StorageSetup.ReadPermission() then begin
            AppStatus.SetReady(false);
            AppStatus.SetNextStep(CannotReadSetupLbl, '', 0);
            if Detail then begin
                AppStatus.AddNote(LocalOnlyLbl);
                AppStatus.AddNote(DataExchangeLbl);
            end;
            exit;
        end;

        ReadSetup(HasConnection, HasAccount, IsEnabled);
        Ready := HasConnection and HasAccount and IsEnabled;
        AppStatus.SetReady(Ready);
        if not HasConnection then
            AppStatus.SetNextStep(CreateLbl, '', Page::"Storage Setup ori")
        else
            if not HasAccount then
                AppStatus.SetNextStep(SelectLbl, '', Page::"Storage Setup ori")
            else
                if not IsEnabled then
                    AppStatus.SetNextStep(EnableActionLbl, '', Page::"Storage Setup ori")
                else
                    AppStatus.SetNextStep(ReadyLbl, 'Storage.Account.List', 0);

        if not Detail then
            exit;
        AppStatus.AddStep('CONNECTION', ConnectionLbl, HasConnection);
        AppStatus.SetStepAction('CONNECTION', '', Page::"Storage Setup ori", CreateLbl);
        AppStatus.AddStep('ACCOUNT', AccountLbl, HasAccount);
        AppStatus.SetStepAction('ACCOUNT', '', Page::"Storage Setup ori", SelectLbl);
        AppStatus.AddStep('ENABLED', EnableLbl, IsEnabled);
        AppStatus.SetStepAction('ENABLED', '', Page::"Storage Setup ori", EnableActionLbl);
        AppStatus.AddNote(LocalOnlyLbl);
        AppStatus.AddNote(DataExchangeLbl);
    end;

    local procedure ReadSetup(var HasConnection: Boolean; var HasAccount: Boolean; var IsEnabled: Boolean)
    var
        StorageSetup: Record "Storage Setup ori";
        RowHasAccount: Boolean;
    begin
        StorageSetup.ReadIsolation := IsolationLevel::ReadCommitted;
        StorageSetup.SetLoadFields("Storage Type", "File Account Id", Enabled);
        if not StorageSetup.FindSet() then
            exit;
        HasConnection := true;
        repeat
            RowHasAccount := (StorageSetup."Storage Type" <> StorageSetup."Storage Type"::"External File Storage") or
                not IsNullGuid(StorageSetup."File Account Id");
            if RowHasAccount then begin
                HasAccount := true;
                if StorageSetup.Enabled then begin
                    IsEnabled := true;
                    exit;
                end;
            end;
        until StorageSetup.Next() = 0;
    end;
}
