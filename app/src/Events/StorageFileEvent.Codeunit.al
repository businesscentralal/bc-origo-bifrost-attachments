namespace Origo.Bifrost.Attachments;

using Origo.Bifrost;

/// <summary>Describes File Arrived and owns its local, permission-checked filters.</summary>
codeunit 10035211 "Storage File Event ori" implements "Bifrost Event ori", "Bifrost Event Setup ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    /// <summary>The main record is the storage connection; filter its Code for one connection.</summary>
    procedure GetMainTableId(SetupCode: Code[20]): Integer
    begin
        exit(Database::"Storage Setup ori");
    end;

    /// <summary>Some writers have open transactions, so synchronous handling is never allowed.</summary>
    procedure IsSyncAllowed(SetupCode: Code[20]): Boolean
    begin
        exit(false);
    end;

    /// <summary>Describes metadata only; size is absent when not known without another storage call.</summary>
    procedure GetValueDefinitions(SetupCode: Code[20]; var Definitions: JsonArray)
    var
        PathLbl: Label 'Logical path in the storage connection.', Comment = 'is-IS=Rökleg slóð í geymslutengingunni.';
        NameLbl: Label 'File name, without its folder.', Comment = 'is-IS=Skráarheiti án möppu.';
        TypeLbl: Label 'Content type, found from the file extension. application/octet-stream when the extension is unknown.', Comment = 'is-IS=Efnisgerð, fundin út frá skráarendingu. application/octet-stream þegar endingin er óþekkt.';
        SizeLbl: Label 'Size in bytes when known. Omitted for copy and move.', Comment = 'is-IS=Stærð í bætum þegar hún er þekkt. Sleppt við afritun og færslu.';
    begin
        AddDefinition(Definitions, 'path', 'text', PathLbl);
        AddDefinition(Definitions, 'fileName', 'text', NameLbl);
        AddDefinition(Definitions, 'contentType', 'text', TypeLbl);
        AddDefinition(Definitions, 'size', 'integer', SizeLbl);
    end;

    /// <summary>Builds an event-specific request from the supplied snapshot without rereading it.</summary>
    procedure BuildRequest(SetupCode: Code[20]; MainRecord: RecordRef; Values: JsonObject; var Data: JsonObject)
    var
        StorageSetup: Record "Storage Setup ori";
    begin
        Data := Values.Clone().AsObject();
        if MainRecord.Number() = Database::"Storage Setup ori" then begin
            MainRecord.SetTable(StorageSetup);
            Data.Add('storageCode', StorageSetup.Code);
        end;
    end;

    /// <summary>Returns the newest own written attachment, otherwise an own retained upload import; never contacts storage.</summary>
    procedure GetSample(SetupCode: Code[20]; var MainRecord: RecordRef; var Values: JsonObject): Boolean
    var
        Link: Record "Storage Attachment Link ori";
        EntryLink: Record "DataExch Entry Link ori";
        StorageSetup: Record "Storage Setup ori";
        StorageCode: Code[20];
        Path: Text;
        Size: Integer;
    begin
        if not StorageSetup.ReadPermission() then
            exit(false);
        Size := -1;
        if Link.ReadPermission() then begin
            Link.SetCurrentKey("Offloaded At");
            Link.Ascending(false);
            Link.SetRange("Offloaded By", UserSecurityId());
            Link.SetRange("Created Storage File", true);
            if Link.FindSet() then
                repeat
                    if StorageSetup.Get(Link."Storage Code") then begin
                        StorageCode := Link."Storage Code";
                        Path := Link."Storage Path";
                        Size := Link."Content Size";
                    end;
                until (StorageCode <> '') or (Link.Next() = 0);
        end;
        if (StorageCode = '') and EntryLink.ReadPermission() then begin
            EntryLink.Ascending(false);
            EntryLink.SetRange(SystemCreatedBy, UserSecurityId());
            EntryLink.SetRange("Message Type", 'Storage.Upload.CommitToDataExchange');
            EntryLink.SetFilter("Storage Code", '<>%1', '');
            if EntryLink.FindSet() then
                repeat
                    if StorageSetup.Get(EntryLink."Storage Code") then begin
                        StorageCode := EntryLink."Storage Code";
                        Path := EntryLink.Path;
                    end;
                until (StorageCode <> '') or (EntryLink.Next() = 0);
        end;
        if StorageCode = '' then
            exit(false);
        StorageSetup.Get(StorageCode);
        MainRecord.GetTable(StorageSetup);
        BuildValues(Path, Size, Values);
        exit(true);
    end;

    /// <summary>Builds the values of one written file; a negative size means it is unknown and is left out.</summary>
    procedure BuildValues(Path: Text; Size: Integer; var Values: JsonObject)
    var
        RequestMgt: Codeunit "Storage Request Mgt ori";
        FileName: Text;
    begin
        FileName := RequestMgt.LeafName(Path);
        Clear(Values);
        Values.Add('path', Path);
        Values.Add('fileName', FileName);
        Values.Add('contentType', ContentType(FileName));
        if Size >= 0 then
            Values.Add('size', Size);
    end;

    /// <summary>File Arrived owns a filter page.</summary>
    procedure HasSetupPage(SetupCode: Code[20]): Boolean
    begin
        exit(true);
    end;

    /// <summary>Opens the selected settings; writes require the same table rights as SetSettings.</summary>
    procedure OpenSetup(SetupCode: Code[20])
    var
        Setup: Record "Storage File Event Setup ori";
    begin
        CheckCode(SetupCode);
        if not Setup.Get(SetupCode) then begin
            CheckWritePermission(Setup);
            Setup.Init();
            Setup.Code := SetupCode;
            Setup.Insert(true);
            // The page is modal, and a modal page cannot open while a change is not saved.
            Commit();
        end;
        Setup.SetRecFilter();
        Page.RunModal(Page::"Storage File Event Setup ori", Setup);
    end;

    /// <summary>Returns a translated summary of this setup.</summary>
    procedure GetSummary(SetupCode: Code[20]): Text
    var
        Setup: Record "Storage File Event Setup ori";
        AllFilesLbl: Label 'All files in the storage connection.', Comment = 'is-IS=Allar skrár í geymslutengingunni.';
        SummaryLbl: Label 'Folder: %1; subfolders: %2; file name: %3', Comment = '%1 = folder, %2 = boolean, %3 = filter||is-IS=Mappa: %1; undirmöppur: %2; skráarheiti: %3';
    begin
        if not Setup.Get(SetupCode) then
            exit(AllFilesLbl);
        exit(StrSubstNo(SummaryLbl, Setup.Folder, Setup."Include Subfolders", Setup."File Name Filter"));
    end;

    /// <summary>Narrows matching by whole folder segments and a file name filter, both without regard to case.</summary>
    procedure CheckMatch(SetupCode: Code[20]; MainRecord: RecordRef; Values: JsonObject; var IsMatch: Boolean)
    var
        Setup: Record "Storage File Event Setup ori";
        RequestMgt: Codeunit "Storage Request Mgt ori";
        Token: JsonToken;
        Path: Text;
        Folder: Text;
        Parent: Text;
        Name: Text;
    begin
        if not IsMatch then
            exit;
        if not Setup.Get(SetupCode) then
            exit;
        if not Values.Get('path', Token) then begin
            IsMatch := false;
            exit;
        end;
        Path := RequestMgt.CanonicalPath(Token.AsValue().AsText());
        Name := RequestMgt.LeafName(Path);
        Parent := CopyStr(Path, 1, StrLen(Path) - StrLen(Name)).TrimEnd('/');
        Parent := LowerCase(Parent);
        Folder := LowerCase(RequestMgt.CanonicalPath(Setup.Folder));
        IsMatch := Parent = Folder;
        if Setup."Include Subfolders" and not IsMatch then
            IsMatch := (Folder = '') or Parent.StartsWith(Folder + '/');
        if IsMatch then
            IsMatch := Setup.MatchesFileName(Name);
    end;

    /// <summary>Reads settings without creating a row.</summary>
    procedure GetSettings(SetupCode: Code[20]; var Settings: JsonObject)
    var
        Setup: Record "Storage File Event Setup ori";
    begin
        CheckCode(SetupCode);
        if not Setup.Get(SetupCode) then
            Setup.Init();
        Clear(Settings);
        Settings.Add('folder', Setup.Folder);
        Settings.Add('includeSubfolders', Setup."Include Subfolders");
        Settings.Add('fileNameFilter', Setup."File Name Filter");
    end;

    /// <summary>Validates all supplied settings before writing with the caller's table permissions.</summary>
    procedure SetSettings(SetupCode: Code[20]; Settings: JsonObject)
    var
        Setup: Record "Storage File Event Setup ori";
        Token: JsonToken;
        SettingName: Text;
        SerializedValue: Text;
        Exists: Boolean;
        InvalidSettingsErr: Label 'Invalid File Arrived setting: %1.', Comment = '%1 = setting name||is-IS=Ógild stilling fyrir skrá sem barst: %1.';
    begin
        CheckCode(SetupCode);
        CheckWritePermission(Setup);
        Exists := Setup.Get(SetupCode);
        if not Exists then begin
            Setup.Init();
            Setup.Code := SetupCode;
        end;
        foreach SettingName in Settings.Keys() do begin
            Settings.Get(SettingName, Token);
            if not Token.IsValue() then
                Error(InvalidSettingsErr, SettingName);
            Token.WriteTo(SerializedValue);
            case SettingName of
                'folder':
                    begin
                        if (CopyStr(SerializedValue, 1, 1) <> '"') then
                            Error(InvalidSettingsErr, SettingName);
                        if StrLen(Token.AsValue().AsText()) > MaxStrLen(Setup.Folder) then
                            Error(InvalidSettingsErr, SettingName);
                        Setup.Validate(Folder, CopyStr(Token.AsValue().AsText(), 1, MaxStrLen(Setup.Folder)));
                    end;
                'includeSubfolders':
                    begin
                        if not (SerializedValue in ['true', 'false']) then
                            Error(InvalidSettingsErr, SettingName);
                        Setup.Validate("Include Subfolders", Token.AsValue().AsBoolean());
                    end;
                'fileNameFilter':
                    begin
                        if (CopyStr(SerializedValue, 1, 1) <> '"') then
                            Error(InvalidSettingsErr, SettingName);
                        if StrLen(Token.AsValue().AsText()) > MaxStrLen(Setup."File Name Filter") then
                            Error(InvalidSettingsErr, SettingName);
                        Setup.Validate("File Name Filter", CopyStr(Token.AsValue().AsText(), 1, MaxStrLen(Setup."File Name Filter")));
                    end;
                else
                    Error(InvalidSettingsErr, SettingName);
            end;
        end;
        if Exists then
            Setup.Modify(true)
        else
            Setup.Insert(true);
    end;

    /// <summary>Deletes only this line's settings, with the caller's delete permission.</summary>
    procedure DeleteSettings(SetupCode: Code[20])
    var
        Setup: Record "Storage File Event Setup ori";
    begin
        CheckCode(SetupCode);
        CheckWritePermission(Setup);
        if Setup.Get(SetupCode) then
            Setup.Delete(true);
    end;

    local procedure CheckWritePermission(Setup: Record "Storage File Event Setup ori")
    var
        PermissionErr: Label 'You do not have permission to change File Arrived settings.', Comment = 'is-IS=Þú hefur ekki heimild til að breyta stillingum fyrir skrá sem barst.';
    begin
        if not Setup.WritePermission() then
            Error(PermissionErr);
    end;

    local procedure CheckCode(SetupCode: Code[20])
    var
        EmptyCodeErr: Label 'An event setup code is required.', Comment = 'is-IS=Uppsetningarkóði atburðar er nauðsynlegur.';
    begin
        if SetupCode = '' then
            Error(EmptyCodeErr);
    end;

    local procedure AddDefinition(var Definitions: JsonArray; Name: Text; TypeName: Text; Description: Text)
    var
        Definition: JsonObject;
    begin
        Definition.Add('name', Name);
        Definition.Add('type', TypeName);
        Definition.Add('description', Description);
        Definitions.Add(Definition);
    end;

    // An own list, because a file is already written here: the caller may have no right to run a Base Application codeunit.
    local procedure ContentType(FileName: Text): Text
    var
        Extension: Text;
    begin
        if FileName.Contains('.') then
            Extension := LowerCase(FileName.Substring(FileName.LastIndexOf('.') + 1));
        case Extension of
            'csv':
                exit('text/csv');
            'txt', 'log':
                exit('text/plain');
            'htm', 'html':
                exit('text/html');
            'md':
                exit('text/markdown');
            'xml':
                exit('application/xml');
            'json':
                exit('application/json');
            'pdf':
                exit('application/pdf');
            'zip':
                exit('application/zip');
            'rtf':
                exit('application/rtf');
            'doc':
                exit('application/msword');
            'docx':
                exit('application/vnd.openxmlformats-officedocument.wordprocessingml.document');
            'xls':
                exit('application/vnd.ms-excel');
            'xlsx':
                exit('application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
            'ppt':
                exit('application/vnd.ms-powerpoint');
            'pptx':
                exit('application/vnd.openxmlformats-officedocument.presentationml.presentation');
            'eml':
                exit('message/rfc822');
            'jpg', 'jpeg':
                exit('image/jpeg');
            'tif', 'tiff':
                exit('image/tiff');
            'png', 'gif', 'bmp', 'webp':
                exit('image/' + Extension);
            'svg':
                exit('image/svg+xml');
            else
                exit('application/octet-stream');
        end;
    end;
}
