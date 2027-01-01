namespace Origo.Bifrost.Attachments.Test;

using Origo.Bifrost.Attachments;
using System.ExternalFileStorage;
using System.Utilities;

/// <summary>Non-transactional provider for #282. In-memory file deletion survives a BC rollback; product Mock is unchanged.</summary>
codeunit 96294 "Storage External 282 ori" implements "Storage Connector ori", "Storage Listing ori"
{
    SingleInstance = true;

    var
        RefuseDelete: Boolean;
        Truncated: Boolean;
        ReadRefusal: Text;

    /// <summary>Configures deterministic delete refusal and incomplete listing.</summary>
    procedure Configure(NewRefuseDelete: Boolean; NewTruncated: Boolean)
    begin
        RefuseDelete := NewRefuseDelete;
        Truncated := NewTruncated;
        ReadRefusal := '';
    end;

    /// <summary>Makes every later read fail with the given provider text, until Configure is called.</summary>
    procedure RefuseRead(NewReadRefusal: Text)
    begin
        ReadRefusal := NewReadRefusal;
    end;

    /// <summary>Reports whether the simulated provider listing is incomplete.</summary>
    procedure ListingTruncated(): Boolean
    begin
        exit(Truncated);
    end;

    /// <summary>Deletes outside the database transaction, or refuses without changing the file.</summary>
    procedure DeleteFile(StorageSetup: Record "Storage Setup ori"; Path: Text)
    var
        Mock: Codeunit "Storage Mock Impl";
        RefusedErr: Label 'External test connector refused delete.', Locked = true;
    begin
        if RefuseDelete then
            Error(RefusedErr);
        Mock.DeleteFile(StorageSetup, Path);
    end;

    /// <summary>Delegates TestConnection to the shared in-memory backend.</summary>
    procedure TestConnection(StorageSetup: Record "Storage Setup ori")
    var
        Mock: Codeunit "Storage Mock Impl";
    begin
        Mock.TestConnection(StorageSetup);
    end;

    /// <summary>Delegates ListEntries to the shared in-memory backend.</summary>
    procedure ListEntries(StorageSetup: Record "Storage Setup ori"; Path: Text; EntryType: Enum "Ext. File Storage File Type"; var TempFileAccountContent: Record "File Account Content" temporary)
    var
        Mock: Codeunit "Storage Mock Impl";
    begin
        Mock.ListEntries(StorageSetup, Path, EntryType, TempFileAccountContent);
    end;

    /// <summary>Delegates GetFile to the shared in-memory backend.</summary>
    procedure GetFile(StorageSetup: Record "Storage Setup ori"; Path: Text; var TempBlob: Codeunit "Temp Blob")
    var
        Mock: Codeunit "Storage Mock Impl";
    begin
        if ReadRefusal <> '' then
            Error(ReadRefusal);
        Mock.GetFile(StorageSetup, Path, TempBlob);
    end;

    /// <summary>Delegates CreateFile to the shared in-memory backend.</summary>
    procedure CreateFile(StorageSetup: Record "Storage Setup ori"; Path: Text; var TempBlob: Codeunit "Temp Blob")
    var
        Mock: Codeunit "Storage Mock Impl";
    begin
        Mock.CreateFile(StorageSetup, Path, TempBlob);
    end;

    /// <summary>Delegates FileExists to the shared in-memory backend.</summary>
    procedure FileExists(StorageSetup: Record "Storage Setup ori"; Path: Text): Boolean
    var
        Mock: Codeunit "Storage Mock Impl";
    begin
        exit(Mock.FileExists(StorageSetup, Path));
    end;

    /// <summary>Delegates CopyFile to the shared in-memory backend.</summary>
    procedure CopyFile(StorageSetup: Record "Storage Setup ori"; SourcePath: Text; TargetPath: Text)
    var
        Mock: Codeunit "Storage Mock Impl";
    begin
        Mock.CopyFile(StorageSetup, SourcePath, TargetPath);
    end;

    /// <summary>Delegates MoveFile to the shared in-memory backend.</summary>
    procedure MoveFile(StorageSetup: Record "Storage Setup ori"; SourcePath: Text; TargetPath: Text)
    var
        Mock: Codeunit "Storage Mock Impl";
    begin
        Mock.MoveFile(StorageSetup, SourcePath, TargetPath);
    end;

    /// <summary>Delegates CreateDirectory to the shared in-memory backend.</summary>
    procedure CreateDirectory(StorageSetup: Record "Storage Setup ori"; Path: Text)
    var
        Mock: Codeunit "Storage Mock Impl";
    begin
        Mock.CreateDirectory(StorageSetup, Path);
    end;

    /// <summary>Delegates DeleteDirectory to the shared in-memory backend.</summary>
    procedure DeleteDirectory(StorageSetup: Record "Storage Setup ori"; Path: Text)
    var
        Mock: Codeunit "Storage Mock Impl";
    begin
        Mock.DeleteDirectory(StorageSetup, Path);
    end;

    /// <summary>Delegates DirectoryExists to the shared in-memory backend.</summary>
    procedure DirectoryExists(StorageSetup: Record "Storage Setup ori"; Path: Text): Boolean
    var
        Mock: Codeunit "Storage Mock Impl";
    begin
        exit(Mock.DirectoryExists(StorageSetup, Path));
    end;
}
