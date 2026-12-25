namespace Origo.Bifrost.Attachments.Test;

using Microsoft.Foundation.Company;

/// <summary>Standard BC read of Company Information: the header table of the JSON definitions beside BIFROST DataExch ori (#302).</summary>
permissionset 96293 "Att302 CompInfo ori"
{
    Assignable = true;
    Access = Internal;

    Permissions =
        tabledata "Company Information" = R;
}
