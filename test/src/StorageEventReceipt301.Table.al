namespace Origo.Bifrost.Attachments.Test;

/// <summary>Transactional listener work used to prove that rolled back events are not acted on.</summary>
table 96220 "Storage Event Receipt301 ori"
{
    DataClassification = SystemMetadata;
    fields
    {
        field(1; "Entry No."; Integer)
        {
            AutoIncrement = true;
        }
    }
    keys
    {
        key(PK; "Entry No.") { Clustered = true; }
    }
}
