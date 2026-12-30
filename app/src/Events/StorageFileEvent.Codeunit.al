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
        TypeLbl: Label 'Content type when known; empty otherwise.', Comment = 'is-IS=Efnisgerð þegar hún er þekkt; annars tómt.';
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
        RequestMgt: Codeunit "Storage Request Mgt ori";
        Latest: DateTime;
        StorageCode: Code[20];
        Path: Text;
        Size: Integer;
    begin
        if not StorageSetup.ReadPermission() then
            exit(false);
        Size := -1;
        Latest := 0DT;
        if Link.ReadPermission() then begin
            Link.SetRange("Offloaded By", UserSecurityId());
            Link.SetRange("Created Storage File", true);
            if Link.FindSet() then
                repeat
                    if (Link."Offloaded At" >= Latest) and StorageSetup.Get(Link."Storage Code") then begin
                        Latest := Link."Offloaded At";
                        StorageCode := Link."Storage Code";
                        Path := Link."Storage Path";
                        Size := Link."Content Size";
                    end;
                until Link.Next() = 0;
        end;
        if (StorageCode = '') and EntryLink.ReadPermission() then begin
            EntryLink.SetRange(SystemCreatedBy, UserSecurityId());
            EntryLink.SetRange("Message Type", 'Storage.Upload.CommitToDataExchange');
            EntryLink.SetFilter("Storage Code", '<>%1', '');
            if EntryLink.FindSet() then
                repeat
                    if (EntryLink.SystemCreatedAt >= Latest) and StorageSetup.Get(EntryLink."Storage Code") then begin
                        Latest := EntryLink.SystemCreatedAt;
                        StorageCode := EntryLink."Storage Code";
                        Path := EntryLink.Path;
                    end;
                until EntryLink.Next() = 0;
        end;
        if StorageCode = '' then
            exit(false);
        StorageSetup.Get(StorageCode);
        MainRecord.GetTable(StorageSetup);
        Clear(Values);
        Values.Add('path', Path);
        Values.Add('fileName', RequestMgt.LeafName(Path));
        Values.Add('contentType', '');
        if Size >= 0 then
            Values.Add('size', Size);
        exit(true);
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
        end;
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

    /// <summary>Narrows matching by canonical folder and an unbounded, case-insensitive wildcard name.</summary>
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
        Folder := UpperCase(RequestMgt.CanonicalPath(Setup.Folder).TrimEnd('/'));
        if Folder <> '' then
            if Setup."Include Subfolders" then
                IsMatch := (UpperCase(Parent) = Folder) or UpperCase(Parent).StartsWith(Folder + '/')
            else
                IsMatch := UpperCase(Parent) = Folder;
        if IsMatch and (Setup."File Name Filter" <> '') then
            IsMatch := WildcardMatches(UpperCase(Name), UpperCase(Setup."File Name Filter"));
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

    local procedure WildcardMatches(Name: Text; Pattern: Text): Boolean
    var
        NamePos: Integer;
        PatternPos: Integer;
        StarPos: Integer;
        RetryPos: Integer;
    begin
        NamePos := 1;
        PatternPos := 1;
        while NamePos <= StrLen(Name) do
            if (PatternPos <= StrLen(Pattern)) and ((CopyStr(Pattern, PatternPos, 1) = '?') or (CopyStr(Pattern, PatternPos, 1) = CopyStr(Name, NamePos, 1))) then begin
                NamePos += 1;
                PatternPos += 1;
            end else
                if CopyStr(Pattern, PatternPos, 1) = '*' then begin
                    StarPos := PatternPos;
                    PatternPos += 1;
                    RetryPos := NamePos;
                end else
                    if StarPos > 0 then begin
                        RetryPos += 1;
                        NamePos := RetryPos;
                        PatternPos := StarPos + 1;
                    end else
                        exit(false);
        while CopyStr(Pattern, PatternPos, 1) = '*' do
            PatternPos += 1;
        exit(PatternPos > StrLen(Pattern));
    end;
}
