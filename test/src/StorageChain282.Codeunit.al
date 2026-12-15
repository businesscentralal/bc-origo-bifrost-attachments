namespace Origo.Bifrost.Attachments.Test;

using Origo.Bifrost;
using System.IO;

/// <summary>Runs #282 per-file work in one transaction through the public dispatcher.</summary>
codeunit 96292 "Storage Chain 282 ori"
{
    TableNo = "Data Exch. Def";
    SingleInstance = true;

    trigger OnRun()
    var
        Dispatcher: Codeunit "Dispatcher ori";
        Confirmation: Codeunit "Storage Test Confirmation ori";
        Fixture: Codeunit "DataExch Fixture ori";
        Request: JsonObject;
    begin
        Request.Add('storageCode', 'BIFT-282');
        Request.Add('path', 'input.csv');
        Request.Add('dataExchDefCode', Rec.Code);
        Fixture.Data(Confirmation.Dispatch(Dispatcher, "Message Type ori"::"DataExchange.Import.Run", Request, 0, false));
        if FailBeforeDelete then
            Error(ChainFailureErr);
        Request.Remove('dataExchDefCode');
        Fixture.Data(Confirmation.Dispatch(Dispatcher, "Message Type ori"::"Storage.File.Delete", Request, 0, false));
        if FailAfterDelete then
            Error(ChainFailureErr);
    end;

    var
        FailBeforeDelete: Boolean;
        FailAfterDelete: Boolean;
        ChainFailureErr: Label 'BIFT-282 raised chain failure', Locked = true;

    /// <summary>Chooses which raised failure, if any, terminates the chain.</summary>
    procedure Configure(FailBefore: Boolean; FailAfter: Boolean)
    begin
        FailBeforeDelete := FailBefore;
        FailAfterDelete := FailAfter;
    end;
}
