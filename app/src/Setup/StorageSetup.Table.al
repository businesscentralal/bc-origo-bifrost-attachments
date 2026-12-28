namespace Origo.Bifrost.Attachments;

using System.ExternalFileStorage;

/// <summary>
/// One row per configured storage connection. Each row binds a short <c>Code</c> — the
/// value carried in a Bifrost request's <c>storageCode</c> — to a Business Central
/// external file storage account (a <c>Connector</c> plus a registered <c>File Account Id</c>).
/// Storage message types resolve the row by <c>Code</c> and route the action through the
/// <c>Storage Type</c> interface, which delegates to the
/// <c>External File Storage</c> facade. Secrets are owned by the connector apps, never stored here.
/// </summary>
table 10035137 "Storage Setup ori"
{
    Extensible = false;
    Caption = 'Bifrost Storage Setup', Comment = 'is-IS=Uppsetning Bifröst geymslu';
    DataClassification = CustomerContent;
    LookupPageId = "Storage Setup ori";
    DrillDownPageId = "Storage Setup ori";

    fields
    {
        field(1; "Code"; Code[20])
        {
            Caption = 'Code', Comment = 'is-IS=Kóði';
            NotBlank = true;
            ToolTip = 'Specifies the code that a Bifrost request passes as ''storageCode'' to select this storage connection.', Comment = 'is-IS=Tilgreinir kóðann sem Bifröst-beiðni sendir sem ''storageCode'' til að velja þessa geymslutengingu.';
        }
        field(2; Description; Text[100])
        {
            Caption = 'Description', Comment = 'is-IS=Lýsing';
            ToolTip = 'Specifies a human-readable description of the storage connection.', Comment = 'is-IS=Tilgreinir læsilega lýsingu á geymslutengingunni.';
        }
        field(3; "Storage Type"; Enum "Storage Type ori")
        {
            Caption = 'Storage Type', Comment = 'is-IS=Geymslutegund';
            ToolTip = 'Specifies how storage actions are carried out. The default routes through the Business Central External File Storage facade.', Comment = 'is-IS=Tilgreinir hvernig geymsluaðgerðir eru framkvæmdar. Sjálfgefið leiðir í gegnum ytri skráageymslu Business Central.';
        }
        field(4; Connector; Enum "Ext. File Storage Connector")
        {
            Caption = 'Connector', Comment = 'is-IS=Tengill';
            ToolTip = 'Specifies the Business Central external file storage connector (for example Azure Blob, Azure File Share or SharePoint) that owns the file account.', Comment = 'is-IS=Tilgreinir ytri skráageymslutengil Business Central (til dæmis Azure Blob, Azure File Share eða SharePoint) sem á skráareikninginn.';

            trigger OnValidate()
            begin
                if Connector <> xRec.Connector then
                    ClearFileAccount();
            end;
        }
        field(5; "File Account Id"; Guid)
        {
            Caption = 'File Account Id', Comment = 'is-IS=Kenni skráareiknings';
            ToolTip = 'Specifies the registered Business Central file account used for this storage connection.', Comment = 'is-IS=Tilgreinir skráða skráareikninginn í Business Central sem notaður er fyrir þessa geymslutengingu.';
        }
        field(6; "File Account Name"; Text[250])
        {
            Caption = 'File Account Name', Comment = 'is-IS=Heiti skráareiknings';
            Editable = false;
            ToolTip = 'Specifies the display name of the selected file account.', Comment = 'is-IS=Tilgreinir birtingarheiti valda skráareikningsins.';
        }
        field(7; "Base Path"; Text[250])
        {
            Caption = 'Base Path', Comment = 'is-IS=Grunnslóð';
            ToolTip = 'Specifies an optional path prefix prepended to every path used through this connection. Leave blank to address the account root.', Comment = 'is-IS=Tilgreinir valfrjálst slóðarforskeyti sem bætt er framan við hverja slóð sem notuð er um þessa tengingu. Skildu eftir autt til að vísa á rót reikningsins.';
        }
        field(8; Enabled; Boolean)
        {
            Caption = 'Enabled', Comment = 'is-IS=Virk';
            ToolTip = 'Specifies whether this storage connection can be used by Bifrost requests.', Comment = 'is-IS=Tilgreinir hvort Bifröst-beiðnir geta notað þessa geymslutengingu.';
        }
    }

    keys
    {
        key(PK; "Code")
        {
            Clustered = true;
        }
    }

    fieldgroups
    {
        fieldgroup(Brick; "Code", Description, "File Account Name", Enabled) { }
        fieldgroup(DropDown; "Code", Description, "File Account Name") { }
    }

    trigger OnDelete()
    var
        MockEntry: Record "Storage Mock Entry ori";
    begin
        // Before the Mock content is deleted, so a refused delete changes nothing.
        CheckNoAttachmentLinks("Code", ConnectionInUseDeleteErr);
        MockEntry.SetRange("Storage Code", Code);
        MockEntry.DeleteAll(true);
    end;

    trigger OnRename()
    begin
        CheckNoAttachmentLinks(xRec."Code", ConnectionInUseRenameErr);
    end;

    /// <summary>Clears the selected file account when the connector changes.</summary>
    internal procedure ClearFileAccount()
    begin
        Clear("File Account Id");
        Clear("File Account Name");
    end;

    /// <summary>Returns true when a file account has been selected for this row.</summary>
    /// <returns>True when <c>File Account Id</c> is not the empty GUID.</returns>
    internal procedure HasFileAccount(): Boolean
    begin
        exit(not IsNullGuid("File Account Id"));
    end;

    /// <summary>Tests the storage connection and shows a success message, or errors if the backend cannot be reached.</summary>
    internal procedure TestConnection()
    var
        StorageConnector: Interface "Storage Connector ori";
        ConnectionOkMsg: Label 'The storage connection ''%1'' is reachable.', Comment = '%1 = storage code||is-IS=Hægt er að ná sambandi við geymslutenginguna ''%1''.';
    begin
        TestField("Code");
        if ("Storage Type" = "Storage Type"::"External File Storage") and not HasFileAccount() then
            Error(NoAccountErr);
        StorageConnector := "Storage Type";
        StorageConnector.TestConnection(Rec);
        Message(ConnectionOkMsg, "Code");
    end;

    local procedure CheckNoAttachmentLinks(StorageCode: Code[20]; ConnectionInUseErr: Text)
    var
        LinkCount: Integer;
        ErrorText: Text;
    begin
        LinkCount := CountAttachmentLinks(StorageCode);
        if LinkCount = 0 then
            exit;
        ErrorText := StrSubstNo(ConnectionInUseErr, StorageCode, LinkCount);
        // Storage.Attachment.Restore refuses a disabled connection.
        if not Enabled then
            ErrorText += ' ' + EnableBeforeRestoreErr;
        Error(ErrorText);
    end;

    /// <summary>Counts the attachments that keep their content in a connection, also for a user without any right on the links.</summary>
    [InherentPermissions(PermissionObjectType::TableData, Database::"Storage Attachment Link ori", 'R')]
    local procedure CountAttachmentLinks(StorageCode: Code[20]): Integer
    var
        Link: Record "Storage Attachment Link ori";
    begin
        Link.SetRange("Storage Code", StorageCode);
        exit(Link.Count());
    end;

    var
        ConnectionInUseDeleteErr: Label 'Storage connection "%1" cannot be deleted because attachments keep their content in it. Number of attachments: %2. Restore or delete these attachments first. An approved assistant can restore them.', Comment = '%1 = storage code, %2 = number of attachments||is-IS=Ekki er hægt að eyða geymslutengingunni "%1" því viðhengi geyma innihald sitt í henni. Fjöldi viðhengja: %2. Endurheimtu þessi viðhengi eða eyddu þeim fyrst. Samþykktur aðstoðarmaður getur endurheimt þau.';
        ConnectionInUseRenameErr: Label 'The code of storage connection "%1" cannot be changed because attachments keep their content in it. Number of attachments: %2. Restore or delete these attachments first. An approved assistant can restore them.', Comment = '%1 = storage code, %2 = number of attachments||is-IS=Ekki er hægt að breyta kóða geymslutengingarinnar "%1" því viðhengi geyma innihald sitt í henni. Fjöldi viðhengja: %2. Endurheimtu þessi viðhengi eða eyddu þeim fyrst. Samþykktur aðstoðarmaður getur endurheimt þau.';
        EnableBeforeRestoreErr: Label 'The connection is disabled. Enable it before you restore the attachments.', Comment = 'is-IS=Tengingin er óvirk. Virkjaðu hana áður en þú endurheimtir viðhengin.';
        NoAccountErr: Label 'Select a file account before testing the connection.', Comment = 'is-IS=Veldu skráareikning áður en tengingin er prófuð.';
}
