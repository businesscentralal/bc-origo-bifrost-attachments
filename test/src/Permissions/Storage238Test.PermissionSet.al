namespace Origo.Bifrost.Attachments.Test;

using Origo.Bifrost;

/// <summary>#238 execution support for the restrictive list tests: test plumbing only, no attachment or record table data.</summary>
permissionset 96289 "Storage238 Test ori"
{
    Assignable = true;
    Access = Internal;

    Permissions =
        tabledata "Setup ori" = R,
        codeunit "Storage ListForRecord 238 ori" = X,
        codeunit "Storage Image Content 317 ori" = X,
        codeunit "DataExch Fixture ori" = X,
        codeunit "Storage Test Confirmation ori" = X,
        codeunit "Storage Mock Impl" = X,
        codeunit "Storage Mock State" = X,
        codeunit "Library - Lower Permissions" = X,
        codeunit System.TestLibraries.Utilities."Library Assert" = X,
        codeunit System.TestLibraries.Security.AccessControl."Permissions Mock" = X;
}
