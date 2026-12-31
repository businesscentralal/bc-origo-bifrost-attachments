namespace Origo.Bifrost.Attachments.Test;

using Origo.Bifrost;
using System.IO;

/// <summary>Calls Entry.Delete through the public dispatcher in the concurrent test session.</summary>
codeunit 96259 "DataExch Delete341 Call ori"
{
    TableNo = "Data Exch.";
    EventSubscriberInstance = Manual;

    var
        FaultEntryNo: Integer;
        RollbackErr: Label 'Issue 341 synthetic failure after deleting the entry.', Locked = true;

    trigger OnRun()
    var
        Fixture: Codeunit "DataExch Fixture ori";
        Request: JsonObject;
        Response: JsonObject;
        FailureErr: Label 'Entry.Delete failed: %1', Locked = true, Comment = '%1 = response';
        ResponseText: Text;
    begin
        Request.Add('entryNo', Rec."Entry No.");
        Response := Fixture.Dispatch("Message Type ori"::"DataExchange.Entry.Delete", Request);
        if Fixture.ReadText(Response, 'status') <> 'Success' then begin
            Response.WriteTo(ResponseText);
            Error(FailureErr, ResponseText);
        end;
    end;

    /// <summary>Arms a test-only failure after deletion of the selected fixture entry.</summary>
    /// <param name="EntryNo">The entry owned by the rollback test.</param>
    procedure FailAfterDelete(EntryNo: Integer)
    begin
        FaultEntryNo := EntryNo;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Data Exch.", OnAfterDeleteEvent, '', false, false)]
    local procedure FailSelectedDelete(var Rec: Record "Data Exch."; RunTrigger: Boolean)
    begin
        if (FaultEntryNo <> 0) and (Rec."Entry No." = FaultEntryNo) then
            Error(RollbackErr);
    end;
}
