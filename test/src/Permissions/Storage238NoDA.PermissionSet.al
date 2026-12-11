namespace Origo.Bifrost.Attachments.Test;

using Microsoft.Sales.Customer;

/// <summary>#238: Customer read only, so Document Attachment read is missing.</summary>
permissionset 96288 "Storage238 NoDA ori"
{
    Assignable = true;
    Access = Internal;

    Permissions =
        tabledata Customer = R;
}
