namespace Origo.Bifrost.Attachments.Test;

using Microsoft.Utilities;
using Origo.Bifrost;
using System.Apps;
using System.Environment.Configuration;

/// <summary>
/// #289 test plumbing: opens the Bifröst page and nothing of the Attachments setup, so a TestPage can run it.
/// The first open of that page disables a notice in My Notifications. The Base Application subscribes to that change in
/// Background Error Handling Mgt., which calls Document Errors Mgt., so the user needs Execute on both.
/// </summary>
permissionset 96296 "Att289 Plumbing ori"
{
    Assignable = true;
    Access = Internal;

    Permissions =
        page "Bifrost ori" = X,
        tabledata "My Notifications" = RIMD,
        tabledata "NAV App Installed App" = r,
        codeunit "Background Error Handling Mgt." = X,
        codeunit "Document Errors Mgt." = X,
        codeunit "Instruction Mgt." = X,
        codeunit System.TestLibraries.Utilities."Library Assert" = X,
        codeunit System.TestLibraries.Security.AccessControl."Permissions Mock" = X,
        codeunit "Library - Lower Permissions" = X;
}
