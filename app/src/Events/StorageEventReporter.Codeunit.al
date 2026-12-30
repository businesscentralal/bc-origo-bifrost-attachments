namespace Origo.Bifrost.Attachments;

using Origo.Bifrost;
using System.IO;

/// <summary>Reports completed changes in their existing transaction, isolating only when no write transaction exists.</summary>
codeunit 10035210 "Storage Event Reporter ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    trigger OnRun()
    var
        Events: Codeunit "Bifrost Events ori";
    begin
        Events.Raise(EventType, MainRecord, Values);
    end;

    var
        MainRecord: RecordRef;
        EventType: Enum "Bifrost Event Type ori";
        Values: JsonObject;

    /// <summary>Reports one completed storage write; a negative size means it is unknown.</summary>
    procedure FileArrived(StorageSetup: Record "Storage Setup ori"; Path: Text; Size: Integer)
    var
        RequestMgt: Codeunit "Storage Request Mgt ori";
    begin
        Clear(Values);
        EventType := EventType::"Storage File Arrived ori";
        MainRecord.GetTable(StorageSetup);
        Values.Add('path', Path);
        Values.Add('fileName', RequestMgt.LeafName(Path));
        Values.Add('contentType', '');
        if Size >= 0 then
            Values.Add('size', Size);
        Report();
    end;

    /// <summary>Reports a final result only for an entry created by this app.</summary>
    procedure ImportFinished(DataExch: Record "Data Exch."; Result: Text; SafeError: Text)
    var
        EntryLink: Record "DataExch Entry Link ori";
        ImportMgt: Codeunit "DataExch Import Mgt ori";
    begin
        if not EntryLink.Get(DataExch."Entry No.") then
            exit;
        Clear(Values);
        EventType := EventType::"DataExch Import Finished ori";
        MainRecord.GetTable(DataExch);
        Values.Add('definition', DataExch."Data Exch. Def Code");
        Values.Add('lines', ImportMgt.LineCount(DataExch."Entry No."));
        Values.Add('result', Result);
        if Result = 'Failed' then
            Values.Add('error', SafeError)
        else
            Values.Add('error', '');
        Report();
    end;

    local procedure Report()
    var
        Events: Codeunit "Bifrost Events ori";
        Reporter: Codeunit "Storage Event Reporter ori";
        ListenerFailedLbl: Label 'An Attachments event listener failed.', Locked = true;
    begin
        if Database.IsInWriteTransaction() then begin
            Events.Raise(EventType, MainRecord, Values);
            exit;
        end;
        Reporter.SetSnapshot(EventType, MainRecord, Values);
        if not Reporter.Run() then
            Session.LogMessage('ATT301', ListenerFailedLbl, Verbosity::Warning, DataClassification::SystemMetadata, TelemetryScope::ExtensionPublisher, 'Category', 'Events');
    end;

    /// <summary>Supplies the immutable snapshot for an isolated reporter run.</summary>
    procedure SetSnapshot(NewEventType: Enum "Bifrost Event Type ori"; NewMainRecord: RecordRef; NewValues: JsonObject)
    begin
        EventType := NewEventType;
        MainRecord := NewMainRecord;
        Values := NewValues;
    end;
}
