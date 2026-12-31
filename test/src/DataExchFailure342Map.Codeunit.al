namespace Origo.Bifrost.Attachments.Test;

using System.IO;

/// <summary>Issue 342 mapping failures after a target write, including a real stale-record conflict.</summary>
codeunit 96269 "DataExch Failure342 Map ori"
{
    TableNo = "Data Exch.";

    trigger OnRun()
    var
        CurrentEntry: Record "Data Exch.";
        StaleEntry: Record "Data Exch.";
        Mapping: Codeunit "DataExch Test Mapping ori";
        Paragraph: Text[2];
        OrdinaryErr: Label 'X342 mapping failed after writing its private target.', Locked = true;
        LockEnErr: Label 'We can''t save your changes right now, because the data is being updated in a transaction done by another session.%1You''ll have to wait until the other transaction has completed, which may take a while. Please try again later.', Locked = true;
        LockIsErr: Label 'Við getum ekki vistað breytingar eins og er vegna þess að verið er að uppfæra gögnin í færslu sem gerð er í annarri lotu.%1Bíðið þar til hinni færslunni er lokið en það getur tekið tíma. Reyna skal aftur síðar.', Locked = true;
    begin
        Mapping.Run(Rec);
        case Rec."File Name" of
            'ordinary.csv', 'handling.csv':
                Error(OrdinaryErr);
            'conflict.csv':
                begin
                    CurrentEntry.Get(Rec."Entry No.");
                    StaleEntry.Get(Rec."Entry No.");
                    CurrentEntry."File Name" := 'current.csv';
                    CurrentEntry.Modify();
                    StaleEntry."File Name" := 'stale.csv';
                    StaleEntry.Modify();
                end;
            'lock.csv':
                begin
                    Paragraph[1] := 10;
                    Paragraph[2] := 10;
                    if GlobalLanguage() = 1039 then
                        Error(LockIsErr, Paragraph);
                    Error(LockEnErr, Paragraph);
                end;
        end;
    end;
}
