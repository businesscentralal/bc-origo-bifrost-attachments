namespace Origo.Bifrost.Attachments.Test;

/// <summary>Story 355: execution support for the test fixtures of a native BC user. Grants no product object and no storage table.</summary>
permissionset 96240 "Att355 Native ori"
{
    Assignable = true;
    Access = Internal;

    Permissions =
        tabledata "DataExch Test Target ori" = RIMD,
        codeunit "Storage Read Rights 355 ori" = X,
        codeunit "DataExch Test Mapping ori" = X,
        codeunit "Storage External 282 ori" = X,
        codeunit "Storage Mock Impl" = X,
        codeunit "Storage Mock State" = X,
        codeunit "Library - Lower Permissions" = X,
        codeunit System.TestLibraries.Utilities."Library Assert" = X,
        codeunit System.TestLibraries.Security.AccessControl."Permissions Mock" = X;
}
