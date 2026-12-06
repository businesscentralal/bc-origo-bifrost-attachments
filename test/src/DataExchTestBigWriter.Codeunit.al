namespace Origo.Bifrost.Attachments.Test;

using System.IO;

/// <summary>
/// Writing codeunit of a test export definition. By default it produces a file just over 1 MB, so the
/// inline delivery limit can be tested without thousands of source records. SetMode switches the next
/// run (once) to a small writer that persists its file, one that fills the file without a Modify (as
/// Export Generic XML does), an empty one, or one that raises.
/// </summary>
codeunit 96245 "DataExch Test Big Writer ori"
{
    TableNo = "Data Exch.";
    SingleInstance = true;

    var
        NextMode: Option Big,SmallPersisted,SmallUnpersisted,Empty,Throwing;
        SmallContentTok: Label '<Customers><Customer><No>X1</No></Customer></Customers>', Locked = true;
        WriterFailedErr: Label 'Test writer failure.', Locked = true;

    trigger OnRun()
    var
        FileOutStream: OutStream;
        Mode: Option Big,SmallPersisted,SmallUnpersisted,Empty,Throwing;
    begin
        Mode := NextMode;
        NextMode := NextMode::Big;
        case Mode of
            Mode::Big:
                begin
                    Rec."File Content".CreateOutStream(FileOutStream);
                    FileOutStream.WriteText(PadStr('', 1100000, 'X'));
                    Rec.Modify(true);
                end;
            Mode::SmallPersisted:
                begin
                    Rec."File Content".CreateOutStream(FileOutStream);
                    FileOutStream.WriteText(SmallContentTok);
                    Rec.Modify(true);
                end;
            Mode::SmallUnpersisted:
                begin
                    Rec."File Content".CreateOutStream(FileOutStream);
                    FileOutStream.WriteText(SmallContentTok);
                end;
            Mode::Throwing:
                Error(WriterFailedErr);
        end;
    end;

    /// <summary>Sets the behaviour of the next run only: 0 big, 1 small persisted, 2 small unpersisted, 3 empty, 4 throwing.</summary>
    /// <param name="NewMode">The mode number.</param>
    procedure SetMode(NewMode: Integer)
    begin
        NextMode := NewMode;
    end;

    /// <summary>Returns the content of the small modes.</summary>
    /// <returns>The XML text.</returns>
    procedure SmallContent(): Text
    begin
        exit(SmallContentTok);
    end;
}
