namespace Origo.Bifrost.Attachments;

using System.IO;

/// <summary>
/// Records which line definitions of a Bifröst <c>Data Exch.</c> entry
/// <c>DataExchange.Entry.Process</c> has completed, one row per line definition, so that a line is
/// not mapped twice. The rows go with the entry marker <see cref="Table.DataExchEntryLink"/>.
/// </summary>
/// <remarks>
/// <c>InherentPermissions</c> lets every caller of the Data Exchange message types write the rows
/// without a permission-set assignment; the generic <c>Data.Records.*</c> types cannot write them
/// (<see cref="Codeunit.StorageDataRestriction"/>).
/// </remarks>
table 10035142 "DataExch Entry Line ori"
{
    Caption = 'Bifrost Data Exchange Line', Comment = 'is-IS=Unnin línuskilgreining Bifröst';
    DataClassification = SystemMetadata;
    Access = Internal;
    Extensible = false;
    InherentEntitlements = X;
    InherentPermissions = RIMD;

    fields
    {
        field(1; "Entry No."; Integer)
        {
            Caption = 'Entry No.', Comment = 'is-IS=Færslunúmer';
            ToolTip = 'Specifies the Data Exch. entry whose line definition was processed.', Comment = 'is-IS=Tilgreinir gagnaskiptafærsluna sem línuskilgreiningin var unnin í.';
            TableRelation = "Data Exch."."Entry No.";
        }
        field(2; "Line Def Code"; Code[20])
        {
            Caption = 'Line Definition Code', Comment = 'is-IS=Kóði línuskilgreiningar';
            ToolTip = 'Specifies the line definition whose mappings were applied to the entry.', Comment = 'is-IS=Tilgreinir línuskilgreininguna sem vörpunum var beitt fyrir á færsluna.';
        }
    }

    keys
    {
        key(PK; "Entry No.", "Line Def Code")
        {
            Clustered = true;
        }
    }
}
