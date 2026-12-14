namespace Origo.Bifrost.Attachments.Test;

using Origo.Bifrost.Attachments;

/// <summary>
/// #276 test seam: an AL test runs as one user, so this manual subscriber makes the
/// DataExchange.Entry.* owner rule see another caller than the user who created the entry.
/// </summary>
codeunit 96290 "DataExch Caller Seam276 ori"
{
    EventSubscriberInstance = Manual;

    var
        OtherCallerId: Guid;

    /// <summary>Sets the user security ID the owner rule reports as the caller while bound.</summary>
    /// <param name="CallerId">The other caller.</param>
    procedure SetCaller(CallerId: Guid)
    begin
        OtherCallerId := CallerId;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"DataExch Import Mgt ori", 'OnBeforeGetCallerUserSecurityId', '', false, false)]
    local procedure ReportOtherCaller(var CallerId: Guid; var Handled: Boolean)
    begin
        CallerId := OtherCallerId;
        Handled := true;
    end;
}
