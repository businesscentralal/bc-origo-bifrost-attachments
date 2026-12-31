namespace Origo.Bifrost.Attachments.Test;

using Origo.Bifrost;
using Origo.Bifrost.Attachments;

/// <summary>Runs a public storage write and deliberately rolls back its Business Central transaction.</summary>
codeunit 96223 "Storage Event Rollback301 ori"
{
    TableNo = "Storage Setup ori";

    trigger OnRun()
    var
        Receipt: Record "Storage Event Receipt301 ori";
        Fixture: Codeunit "DataExch Fixture ori";
        Request: JsonObject;
        Response: JsonObject;
        RollbackErr: Label 'X301 rollback after a storage write.', Locked = true;
    begin
        // Open a write transaction before reporting to exercise the transactional branch.
        Receipt.Insert();
        Request.Add('storageCode', Rec.Code);
        Request.Add('path', 'X301/rollback.txt');
        Request.Add('contentBase64', Fixture.Encode('external file stays'));
        Response := Fixture.Dispatch("Message Type ori"::"Storage.File.Create", Request);
        Error(RollbackErr);
    end;
}
