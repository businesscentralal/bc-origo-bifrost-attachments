namespace Origo.Bifrost.Attachments.Test;

using Origo.Bifrost;

/// <summary>Opens a surrounding write after Foundation prepares the licensed argument, before the public handler runs.</summary>
codeunit 96270 "DataExch Tx342 Runner ori"
{
    EventSubscriberInstance = Manual;

    var
        Writes: Integer;

    /// <summary>Asserts that the public dispatcher reached the surrounding write exactly once.</summary>
    procedure AssertStarted()
    var
        LibraryAssert: Codeunit System.TestLibraries.Utilities."Library Assert";
    begin
        LibraryAssert.AreEqual(1, Writes, 'The caller transaction was opened before processing.');
    end;

    [EventSubscriber(ObjectType::Table, Database::"Message Argument ori", 'OnAfterInsertEvent', '', false, false)]
    local procedure OpenWrite(var Rec: Record "Message Argument ori"; RunTrigger: Boolean)
    var
        Receipt: Record "Storage Event Receipt301 ori";
    begin
        if (Rec.Type <> "Message Type ori"::"DataExchange.Entry.Process") or (Writes <> 0) then
            exit;
        if Rec."Omit Commit" or not RunTrigger then
            exit;
        Receipt.Insert();
        Writes += 1;
    end;
}
