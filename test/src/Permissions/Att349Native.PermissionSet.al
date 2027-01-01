namespace Origo.Bifrost.Attachments.Test;

using Origo.Bifrost.Attachments;

/// <summary>Story 349: execution support for native BC users, without rights to capture details or storage tables.</summary>
permissionset 96239 "Att349 Native ori"
{
    Assignable = true;
    Access = Internal;

    Permissions =
        codeunit "Storage Copy 349 Tests ori" = X,
        codeunit "Storage Attachment Mgt ori" = X,
        codeunit "Storage Attachment Subscr ori" = X,
        codeunit "Library - Purchase" = X,
        codeunit "Library - Lower Permissions" = X,
        codeunit System.TestLibraries.Utilities."Library Assert" = X,
        codeunit System.TestLibraries.Security.AccessControl."Permissions Mock" = X;
}
