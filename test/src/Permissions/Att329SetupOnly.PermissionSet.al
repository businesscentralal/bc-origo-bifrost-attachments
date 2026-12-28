namespace Origo.Bifrost.Attachments.Test;

using Origo.Bifrost.Attachments;

/// <summary>#329: a user who may maintain storage connections but has no right on the attachment links.</summary>
permissionset 96252 "Att329 SetupOnly ori"
{
    Assignable = true;
    Access = Internal;

    Permissions =
        table * = X,
        tabledata "Storage Mock Entry ori" = RIMD,
        tabledata "Storage Setup ori" = RIMD,
        codeunit "Library - Lower Permissions" = X,
        codeunit System.TestLibraries.Utilities."Library Assert" = X,
        codeunit System.TestLibraries.Security.AccessControl."Permissions Mock" = X;
}
