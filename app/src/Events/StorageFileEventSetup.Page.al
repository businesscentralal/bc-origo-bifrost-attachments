namespace Origo.Bifrost.Attachments;

/// <summary>Edits File Arrived filters through the event setup interface.</summary>
page 10035141 "Storage File Event Setup ori"
{
    PageType = Card;
    SourceTable = "Storage File Event Setup ori";
    Caption = 'File Arrived Settings', Comment = 'is-IS=Stillingar fyrir skrá sem barst';
    ApplicationArea = All;
    UsageCategory = None;
    InsertAllowed = false;
    DeleteAllowed = false;
    layout
    {
        area(Content)
        {
            group(Filters)
            {
                Caption = 'Filters', Comment = 'is-IS=Afmarkanir';
                field(Folder; Rec.Folder) { }
                field(IncludeSubfolders; Rec."Include Subfolders") { }
                field(FileNameFilter; Rec."File Name Filter") { }
            }
            group(Limits)
            {
                Caption = 'Event Limits', Comment = 'is-IS=Takmarkanir atburðar';
                InstructionalText = 'Only files written by Bifrost trigger this event. Use a scheduled folder listing for other files and a record event for local attachments. Write playbook results to another folder. External files remain after a rollback; no event is acted on for rolled back changes.', Comment = 'is-IS=Aðeins skrár sem Bifröst skrifar kalla fram þennan atburð. Notaðu áætlaðan möppulista fyrir aðrar skrár og færsluatburð fyrir staðbundin viðhengi. Skrifaðu niðurstöður verkferlis í aðra möppu. Ytri skrár verða eftir við afturköllun; ekki er brugðist við atburði vegna afturkallaðra breytinga.';
            }
        }
    }
}
