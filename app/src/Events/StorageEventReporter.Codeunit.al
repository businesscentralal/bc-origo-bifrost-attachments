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
    /// <returns>The isolated listener error, or empty text when reporting succeeds.</returns>
    procedure FileArrived(StorageSetup: Record "Storage Setup ori"; Path: Text; Size: Integer): Text
    var
        FileEvent: Codeunit "Storage File Event ori";
    begin
        EventType := EventType::"Storage File Arrived ori";
        MainRecord.GetTable(StorageSetup);
        FileEvent.BuildValues(Path, Size, Values);
        exit(Report());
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

    local procedure Report() EventError: Text
    var
        Events: Codeunit "Bifrost Events ori";
        Reporter: Codeunit "Storage Event Reporter ori";
        ErrorCode: Text;
        ErrorCallStack: Text;
        Dimensions: Dictionary of [Text, Text];
        ListenerErrorLbl: Label 'An Attachments event listener failed without an error message.', Comment = 'is-IS=Atburðahlustari viðhengja brást án villuskilaboða.';
        ListenerFailedLbl: Label 'An Attachments event listener failed.', Locked = true;
    begin
        if Database.IsInWriteTransaction() then begin
            Events.Raise(EventType, MainRecord, Values);
            exit;
        end;
        Reporter.SetSnapshot(EventType, MainRecord, Values);
        ClearLastError();
        if not Reporter.Run() then begin
            // Capture the failed isolated run before any call can replace its error state.
            EventError := GetLastErrorText();
            ErrorCode := GetLastErrorCode();
            ErrorCallStack := GetLastErrorCallStack();
            if EventError = '' then
                EventError := ListenerErrorLbl;
            Dimensions.Add('Category', 'Events');
            Dimensions.Add('errorCode', ErrorCode);
            Dimensions.Add('errorCallStack', ErrorCallStack);
            Session.LogMessage('ATT301', ListenerFailedLbl, Verbosity::Warning, DataClassification::SystemMetadata, TelemetryScope::ExtensionPublisher, Dimensions);
        end;
    end;

    /// <summary>Supplies the immutable snapshot for an isolated reporter run.</summary>
    procedure SetSnapshot(NewEventType: Enum "Bifrost Event Type ori"; NewMainRecord: RecordRef; NewValues: JsonObject)
    begin
        EventType := NewEventType;
        MainRecord := NewMainRecord;
        Values := NewValues;
    end;
}
