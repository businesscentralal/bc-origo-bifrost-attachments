namespace Origo.Bifrost.Attachments;

using System.Environment.Configuration;
using System.ExternalFileStorage;

/// <summary>
/// Setup wizard for Bifrost Attachments: an introduction and the storage connections. The app makes no HTTP
/// requests itself, so the wizard only points to the connector app. The wizard writes no connection.
/// </summary>
page 10035140 "Storage Setup Wizard ori"
{
    Extensible = false;
    PageType = NavigatePage;
    Caption = 'Bifrost Attachments Setup', Comment = 'is-IS=Uppsetning Bifröst viðhengja';
    ApplicationArea = All;
    Editable = true;
    ContextSensitiveHelpPage = 'storage-setup';

    layout
    {
        area(Content)
        {
            group(Step1Welcome)
            {
                Visible = (CurrentStep = 1);
                group(WelcomeHeader)
                {
                    Caption = 'Welcome to Bifrost Attachments', Comment = 'is-IS=Velkomin í Bifröst viðhengi';
                    ShowCaption = true;
                    InstructionalText = 'This wizard helps you set up external storage for Bifrost. The extension exposes Azure Blob, Azure File Share and SharePoint connectors as Bifrost message types, giving read/write access to cloud storage from Business Central.', Comment = 'is-IS=Þessi leiðsögn hjálpar þér að setja upp ytri geymslu fyrir Bifröst. Viðbótin býður upp á Azure Blob, Azure File Share og SharePoint tengla sem skilaboðategundir Bifröst og veitir þannig les- og skrifaðgang að skýjageymslu úr Business Central.';
                }
                group(WelcomeNote)
                {
                    Caption = 'Note', Comment = 'is-IS=Athugasemd';
                    InstructionalText = 'You need a configured file storage account (Azure Blob, Azure File Share, or SharePoint). The storage connector is a separate app. If it cannot reach the storage, an administrator may need to turn on Allow HttpClient Requests for the connector app in Extension Management.', Comment = 'is-IS=Þú þarft uppsettan skráageymslureikning (Azure Blob, Azure File Share eða SharePoint). Geymslutengillinn er sérstakt forrit. Ef hann nær ekki sambandi við geymsluna gæti kerfisstjóri þurft að kveikja á Leyfa HttpClient-beiðnir fyrir tengilforritið í Viðbótastjórnun.';
                }
            }
            group(Step2Connection)
            {
                Visible = (CurrentStep = 2);
                group(ConnectionHeader)
                {
                    Caption = 'Storage connection', Comment = 'is-IS=Geymslutenging';
                    InstructionalText = 'The storage connector is a separate app. If it cannot reach the storage, an administrator may need to turn on Allow HttpClient Requests for the connector app in Extension Management.', Comment = 'is-IS=Geymslutengillinn er sérstakt forrit. Ef hann nær ekki sambandi við geymsluna gæti kerfisstjóri þurft að kveikja á Leyfa HttpClient-beiðnir fyrir tengilforritið í Viðbótastjórnun.';
                }
                part(ConnectionList; "Storage Conn. Part ori")
                {
                    Caption = 'Storage Connections', Comment = 'is-IS=Geymslutengingar';
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(ActionBack)
            {
                Caption = 'Back', Comment = 'is-IS=Til baka';
                Image = PreviousRecord;
                InFooterBar = true;
                Enabled = (CurrentStep > 1);

                trigger OnAction()
                begin
                    CurrentStep -= 1;
                end;
            }
            action(ActionNext)
            {
                Caption = 'Next', Comment = 'is-IS=Áfram';
                Image = NextRecord;
                InFooterBar = true;
                Visible = (CurrentStep < 2);

                trigger OnAction()
                begin
                    CurrentStep += 1;
                end;
            }
            action(FileAccountWizard)
            {
                Caption = 'Storage Setup Wizard', Comment = 'is-IS=Uppsetningarleiðsögn geymslu';
                ToolTip = 'Run the guided setup to add a new file storage account (Azure Blob, Azure File Share, SharePoint, etc.).', Comment = 'is-IS=Keyra uppsetningarleiðsögnina til að bæta við nýjum skráageymslureikningi (Azure Blob, Azure File Share, SharePoint, o.fl.).';
                Image = Setup;
                InFooterBar = true;
                Visible = (CurrentStep = 2);

                trigger OnAction()
                begin
                    Page.RunModal(Page::"File Account Wizard");
                    CurrPage.ConnectionList.Page.Update(false);
                end;
            }
            action(StorageSetup)
            {
                Caption = 'Bifrost Storage Setup', Comment = 'is-IS=Uppsetning Bifröst geymslu';
                ToolTip = 'View and manage storage connections used to route Bifrost file requests to file accounts.', Comment = 'is-IS=Skoða og stjórna geymslutengingum sem eru notaðar til að beina skráarbeiðnum Bifröst á skráageymslureikninga.';
                Image = Attach;
                InFooterBar = true;
                Visible = (CurrentStep = 2);

                trigger OnAction()
                begin
                    Page.RunModal(Page::"Storage Setup ori");
                    CurrPage.ConnectionList.Page.Update(false);
                end;
            }
            action(ActionFinish)
            {
                Caption = 'Finish', Comment = 'is-IS=Ljúka';
                Image = Approve;
                InFooterBar = true;
                Visible = (CurrentStep = 2);

                trigger OnAction()
                begin
                    FinishWizard();
                    CurrPage.Close();
                end;
            }
        }
    }

    var
        CurrentStep: Integer;

    trigger OnOpenPage()
    var
        GuidedExperience: Codeunit "Guided Experience";
    begin
        CurrentStep := 1;
        if GuidedExperience.IsAssistedSetupComplete(ObjectType::Page, Page::"Storage Setup Wizard ori") then
            CurrentStep := 2;
    end;

    local procedure FinishWizard()
    var
        GuidedExperience: Codeunit "Guided Experience";
    begin
        GuidedExperience.CompleteAssistedSetup(ObjectType::Page, Page::"Storage Setup Wizard ori");
    end;
}
