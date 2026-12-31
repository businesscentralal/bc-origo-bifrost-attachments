namespace Origo.Bifrost.Attachments.Test;

/// <summary>Test-only listener receipt access for issue 301.</summary>
permissionset 96298 "Att301 Test ori"
{
    Assignable = true;
    Permissions = table "Storage Event Receipt301 ori" = X,
                  tabledata "Storage Event Receipt301 ori" = RIMD;
}
