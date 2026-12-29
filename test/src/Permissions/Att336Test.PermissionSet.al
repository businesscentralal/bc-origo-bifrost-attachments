namespace Origo.Bifrost.Attachments.Test;

/// <summary>Issue 336: test library execution only; no Attachments object or table data grant.</summary>
permissionset 96254 "Att336 Test ori"
{
    Assignable = true;
    Access = Internal;

    Permissions =
        codeunit "Library - Lower Permissions" = X,
        codeunit System.TestLibraries.Utilities."Library Assert" = X,
        codeunit System.TestLibraries.Security.AccessControl."Permissions Mock" = X;
}
