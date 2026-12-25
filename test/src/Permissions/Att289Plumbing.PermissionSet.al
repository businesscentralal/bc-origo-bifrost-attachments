namespace Origo.Bifrost.Attachments.Test;

using Origo.Bifrost;
using System.Apps;
using System.Environment.Configuration;

/// <summary>#289 test plumbing: opens the Bifröst page and nothing of the Attachments setup, so a TestPage can run it.</summary>
permissionset 96296 "Att289 Plumbing ori"
{
    Assignable = true;
    Access = Internal;

    Permissions =
        page "Bifrost ori" = X,
        tabledata "My Notifications" = RIMD,
        tabledata "NAV App Installed App" = r,
        codeunit System.TestLibraries.Utilities."Library Assert" = X,
        codeunit System.TestLibraries.Security.AccessControl."Permissions Mock" = X,
        codeunit "Library - Lower Permissions" = X;
}
