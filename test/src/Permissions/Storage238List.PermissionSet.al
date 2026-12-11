namespace Origo.Bifrost.Attachments.Test;

using Microsoft.Foundation.Attachment;
using Microsoft.Sales.Customer;

/// <summary>#238 list prerequisites: read the host Customer and Document Attachment. No User and no Tenant Media read.</summary>
permissionset 96287 "Storage238 List ori"
{
    Assignable = true;
    Access = Internal;

    Permissions =
        tabledata Customer = R,
        tabledata "Document Attachment" = R;
}
