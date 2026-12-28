namespace Origo.Bifrost.Attachments.Test;

using Microsoft.EServices.EDocument;
using Microsoft.Foundation.Attachment;
using Microsoft.Sales.Customer;
using Origo.Bifrost.Attachments;

/// <summary>Story 314 isolates missing Storage Setup read; other storage and attachment prerequisites remain granted.</summary>
permissionset 96251 "Storage314 NoSet ori"
{
    Access = Internal;
    Assignable = true;

    Permissions =
        codeunit "Storage Permission 314 ori" = X,
        tabledata Customer = R,
        tabledata "Document Attachment" = RIMD,
        tabledata "Incoming Document" = RIMD,
        tabledata "Incoming Document Attachment" = RIMD,
        tabledata "Storage Attachment Link ori" = RIMD,
        tabledata "Storage Attach. Meta ori" = RIMD,
        tabledata "Storage Upload Session ori" = RIMD,
        tabledata "Storage Upload Chunk ori" = RIMD;
}
