namespace Origo.Bifrost.Attachments.Test;

using System.IO;

/// <summary>Records completion or the original platform failure after the independent delete transaction.</summary>
codeunit 96257 "DataExch Delete341 Sess ori"
{
    TableNo = "Data Exch.";

    trigger OnRun()
    var
        Receipt: Record "DataExch Test Target ori";
        DeleteCall: Codeunit "DataExch Delete341 Call ori";
        ErrorCode: Text;
        ErrorStack: Text;
        ErrorText: Text;
        Succeeded: Boolean;
        Offset: Integer;
        LineNo: Integer;
    begin
        Commit();
        ClearLastError();
        Succeeded := DeleteCall.Run(Rec);
        if not Succeeded then begin
            ErrorCode := GetLastErrorCode();
            ErrorStack := GetLastErrorCallStack();
            ErrorText := GetLastErrorText();
        end;
        Receipt.Init();
        Receipt."Data Exch. No." := -Rec."Entry No.";
        Receipt."Line No." := 1;
        Receipt.Code := CopyStr(ErrorCode, 1, MaxStrLen(Receipt.Code));
        Receipt.Amount := 0;
        if Succeeded then
            Receipt.Amount := 1;
        Receipt.Name := CopyStr(ErrorText, 1, MaxStrLen(Receipt.Name));
        Receipt.Insert();
        LineNo := 2;
        Offset := 1;
        while Offset <= StrLen(ErrorStack) do begin
            Receipt."Line No." := LineNo;
            Receipt.Name := CopyStr(ErrorStack, Offset, MaxStrLen(Receipt.Name));
            Receipt.Insert();
            LineNo += 1;
            Offset += MaxStrLen(Receipt.Name);
        end;
        Commit();
    end;
}
