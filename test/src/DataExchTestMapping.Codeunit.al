namespace Origo.Bifrost.Attachments.Test;

using System.IO;

/// <summary>
/// Mapping codeunit of the Generic Import test definition. Writes one <c>DataExch Test Target ori</c>
/// row per parsed line with the base app's column mapping, as a customer mapping codeunit would.
/// </summary>
codeunit 96240 "DataExch Test Mapping ori"
{
    TableNo = "Data Exch.";

    trigger OnRun()
    var
        Target: Record "DataExch Test Target ori";
        LineDef: Record "Data Exch. Line Def";
        ProcessDataExch: Codeunit "Process Data Exch.";
        TargetRef: RecordRef;
        MappingFailureErr: Label 'The selected test mapping failed after writing its target.', Locked = true;
    begin
        Target."Data Exch. No." := Rec."Entry No.";
        TargetRef.GetTable(Target);
        if Rec."Data Exch. Line Def Code" <> '' then begin
            LineDef.Get(Rec."Data Exch. Def Code", Rec."Data Exch. Line Def Code");
            ProcessDataExch.ProcessColumnMapping(Rec, LineDef, TargetRef);
        end else
            ProcessDataExch.ProcessAllLinesColumnMapping(Rec, TargetRef);
        if Rec."File Name" = 'X312-fail.csv' then
            Error(MappingFailureErr);
    end;
}
