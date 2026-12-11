namespace Origo.Bifrost.Attachments.Test;

using System.Environment;
using System.Security.AccessControl;

/// <summary>#238: the User and Tenant Media reads that Storage238 NoUsr ori removes from the API role.</summary>
permissionset 96291 "Storage238 Deny ori"
{
    Assignable = false;
    Access = Internal;

    Permissions =
        tabledata User = R,
        tabledata "Tenant Media" = R;
}
