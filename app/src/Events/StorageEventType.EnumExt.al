namespace Origo.Bifrost.Attachments;

using Origo.Bifrost;

/// <summary>Events reported by Attachments without an Orchestrator dependency.</summary>
enumextension 10035143 "Storage Event Type ori" extends "Bifrost Event Type ori"
{
    value(10035143; "Storage File Arrived ori")
    {
        Caption = 'File Arrived', Comment = 'is-IS=Skrá barst';
        Implementation = "Bifrost Event ori" = "Storage File Event ori", "Bifrost Event Setup ori" = "Storage File Event ori";
    }
    value(10035144; "DataExch Import Finished ori")
    {
        Caption = 'Data Exchange Import Finished', Comment = 'is-IS=Innflutningi gagnaskipta lokið';
        Implementation = "Bifrost Event ori" = "DataExch Import Event ori";
    }
}
