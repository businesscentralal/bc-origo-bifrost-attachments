namespace Origo.Bifrost.Attachments.Test;

using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.TestLibraries.Utilities;

/// <summary>Explicitly bound test listener; never receives production-session events.</summary>
codeunit 96221 "Storage Event Listener301 ori"
{
    EventSubscriberInstance = Manual;

    var
        LibraryAssert: Codeunit "Library Assert";
        FileEvents: Integer;
        ImportEvents: Integer;
        Failures: Integer;
        LastValues: JsonObject;
        Fail: Boolean;
        Durable: Boolean;
        FailProcessed: Boolean;

    /// <summary>Starts one independent observation.</summary>
    procedure Reset()
    begin
        FileEvents := 0;
        ImportEvents := 0;
        Failures := 0;
        Fail := false;
        Durable := false;
        FailProcessed := false;
        Clear(LastValues);
    end;

    /// <summary>Simulates an uncontained listener error.</summary>
    procedure SetFailure()
    begin
        Fail := true;
    end;

    /// <summary>Asserts exactly one report per completed file writer.</summary>
    procedure AssertFileCount(Expected: Integer)
    begin
        LibraryAssert.AreEqual(Expected, FileEvents, 'File Arrived count.');
    end;

    /// <summary>Asserts the final import result and absence of duplicate reports.</summary>
    procedure AssertImport(Expected: Integer; Result: Text)
    var
        Token: JsonToken;
    begin
        LibraryAssert.AreEqual(Expected, ImportEvents, 'Import Finished count.');
        LastValues.Get('result', Token);
        LibraryAssert.AreEqual(Result, Token.AsValue().AsText(), 'Final import result.');
    end;

    /// <summary>Asserts that no import was reported.</summary>
    procedure AssertNoImport()
    begin
        LibraryAssert.AreEqual(0, ImportEvents, 'No Import Finished event.');
    end;

    /// <summary>Asserts how many times the listener failed, so a swallowed error is proven to have happened.</summary>
    procedure AssertFailures(Expected: Integer)
    begin
        LibraryAssert.AreEqual(Expected, Failures, 'Listener failures.');
    end;

    /// <summary>Returns only the captured event values.</summary>
    procedure LastEventValues(): JsonObject
    begin
        exit(LastValues);
    end;

    /// <summary>Enables transactional listener work for the rollback scenario.</summary>
    procedure SetDurable()
    begin
        Durable := true;
    end;

    /// <summary>Fails only after transactional listener work for Processed, allowing Failed to be reported.</summary>
    procedure SetProcessedFailure()
    begin
        FailProcessed := true;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Bifrost Events ori", 'OnBifrostEvent', '', false, false)]
    local procedure OnEvent(EventType: Enum "Bifrost Event Type ori"; MainRecord: RecordRef; Values: JsonObject; var Handled: Boolean)
    var
        Receipt: Record "Storage Event Receipt301 ori";
        ListenerFailedErr: Label 'X301 listener failure with a private marker.', Locked = true;
        Result: JsonToken;
    begin
        if not (EventType in [EventType::"Storage File Arrived ori", EventType::"DataExch Import Finished ori"]) then
            exit;
        if Fail then begin
            // Global variables are not rolled back, so this count survives the error.
            Failures += 1;
            Error(ListenerFailedErr);
        end;
        if EventType = EventType::"Storage File Arrived ori" then begin
            LibraryAssert.AreEqual(Database::"Storage Setup ori", MainRecord.Number(), 'Storage snapshot.');
            FileEvents += 1;
        end else begin
            ImportEvents += 1;
            LibraryAssert.AreEqual(1220, MainRecord.Number(), 'Import snapshot.');
        end;
        if Durable then
            Receipt.Insert();
        if FailProcessed and Values.Get('result', Result) then
            if Result.AsValue().AsText() = 'Processed' then begin
                Failures += 1;
                Error(ListenerFailedErr);
            end;
        LastValues := Values.Clone().AsObject();
        Handled := true;
    end;
}
