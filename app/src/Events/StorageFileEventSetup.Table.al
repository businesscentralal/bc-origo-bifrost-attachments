namespace Origo.Bifrost.Attachments;

/// <summary>File Arrived filters owned by one playbook event setup code.</summary>
table 10035143 "Storage File Event Setup ori"
{
    Access = Internal;
    Extensible = false;
    Caption = 'File Arrived Settings', Comment = 'is-IS=Stillingar fyrir skrá sem barst';
    DataClassification = CustomerContent;
    InherentPermissions = R;
    InherentEntitlements = R;

    fields
    {
        field(1; Code; Code[20])
        {
            Caption = 'Code', Comment = 'is-IS=Kóði';
            ToolTip = 'Specifies the event setup code.', Comment = 'is-IS=Tilgreinir uppsetningarkóða atburðarins.';
            NotBlank = true;
        }
        field(2; Folder; Text[2048])
        {
            Caption = 'Folder', Comment = 'is-IS=Mappa';
            ToolTip = 'Specifies the storage folder to match. Empty matches all folders.', Comment = 'is-IS=Tilgreinir geymslumöppuna sem á að samsvara. Tómt gildi samsvarar öllum möppum.';
        }
        field(3; "Include Subfolders"; Boolean)
        {
            Caption = 'Include Subfolders', Comment = 'is-IS=Taka með undirmöppur';
            ToolTip = 'Specifies whether files in subfolders also match the selected folder.', Comment = 'is-IS=Tilgreinir hvort skrár í undirmöppum samsvari einnig valinni möppu.';
            InitValue = true;
        }
        field(4; "File Name Filter"; Text[250])
        {
            Caption = 'File Name Filter', Comment = 'is-IS=Afmörkun skráarheitis';
            ToolTip = 'Specifies a case-insensitive file name pattern, with * for any text and ? for one character. Empty matches all names.', Comment = 'is-IS=Tilgreinir mynstur skráarheitis óháð há- og lágstöfum, með * fyrir hvaða texta sem er og ? fyrir einn staf. Tómt gildi samsvarar öllum heitum.';
        }
    }
    keys
    {
        key(PK; Code) { Clustered = true; }
    }
}
