namespace Origo.Bifrost.Attachments.Test;

using Microsoft.EServices.EDocument;
using Microsoft.Sales.Customer;

/// <summary>
/// #321: a user who reads Customer and may change Incoming Document, and has no object of the Attachments app.
/// Used on top of Foundation's BIFROST DashView ori or BIFROST API ori, which this app does not extend.
/// </summary>
permissionset 96297 "Att321 Reader ori"
{
    Assignable = true;
    Access = Internal;

    Permissions =
        // Execute on table objects only, for Foundation's and Business Central's own triggers. It gives no data and no codeunit.
        table * = X,
        tabledata Customer = R,
        tabledata "Incoming Document" = RM,
        codeunit "Library - Lower Permissions" = X,
        codeunit System.TestLibraries.Utilities."Library Assert" = X,
        codeunit System.TestLibraries.Security.AccessControl."Permissions Mock" = X;
}
