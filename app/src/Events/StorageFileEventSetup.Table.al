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
            ToolTip = 'Specifies the folder that files must be in, relative to the storage connection. Upper and lower case letters are treated as the same. Leave empty to start at the root of the connection.', Comment = 'is-IS=Tilgreinir möppuna sem skrár þurfa að vera í, miðað við geymslutenginguna. Ekki er gerður greinarmunur á há- og lágstöfum. Hafðu reitinn auðan til að byrja í rót tengingarinnar.';
        }
        field(3; "Include Subfolders"; Boolean)
        {
            Caption = 'Include Subfolders', Comment = 'is-IS=Taka með undirmöppur';
            ToolTip = 'Specifies whether files in subfolders of the folder also start the event. If the folder is empty and this is off, only files in the root of the connection do.', Comment = 'is-IS=Tilgreinir hvort skrár í undirmöppum möppunnar kalli einnig fram atburðinn. Ef mappan er auð og slökkt er á þessu gera aðeins skrár í rót tengingarinnar það.';
            InitValue = true;
        }
        field(4; "File Name Filter"; Text[250])
        {
            Caption = 'File Name Filter', Comment = 'is-IS=Afmörkun skráarheitis';
            ToolTip = 'Specifies a filter on the file name without its folder, for example *.csv or *.csv|*.txt. Upper and lower case letters are treated as the same. Leave empty for all files.', Comment = 'is-IS=Tilgreinir afmörkun á skráarheiti án möppu, til dæmis *.csv eða *.csv|*.txt. Ekki er gerður greinarmunur á há- og lágstöfum. Hafðu reitinn auðan fyrir allar skrár.';

            trigger OnValidate()
            var
                InvalidFilterErr: Label 'The file name filter %1 is not a valid filter. Use for example *.csv or *.csv|*.txt.', Comment = '%1 = the filter||is-IS=Afmörkun skráarheitis, %1, er ekki gild afmörkun. Notaðu til dæmis *.csv eða *.csv|*.txt.';
            begin
                if not TryMatchFileName('', "File Name Filter") then
                    Error(InvalidFilterErr, "File Name Filter");
            end;
        }
    }
    keys
    {
        key(PK; Code) { Clustered = true; }
    }

    /// <summary>Tells whether a file name of any length is within the File Name Filter, without regard to case.</summary>
    /// <param name="FileName">The file name without its folder.</param>
    /// <returns>True when the filter is empty or includes the name.</returns>
    procedure MatchesFileName(FileName: Text) IsMatch: Boolean
    begin
        if "File Name Filter" = '' then
            exit(true);
        IsMatch := IsWithinFilter(FileName, "File Name Filter");
    end;

    [TryFunction]
    local procedure TryMatchFileName(FileName: Text; NameFilter: Text)
    begin
        IsWithinFilter(FileName, NameFilter);
    end;

    // Folder is the longest text field of the table; the temporary row only carries the name through the platform's filter.
    local procedure IsWithinFilter(FileName: Text; NameFilter: Text): Boolean
    var
        TempName: Record "Storage File Event Setup ori" temporary;
    begin
        TempName.Folder := CopyStr(LowerCase(FileName), 1, MaxStrLen(TempName.Folder));
        TempName.Insert();
        TempName.SetFilter(Folder, LowerCase(NameFilter));
        exit(not TempName.IsEmpty());
    end;
}
