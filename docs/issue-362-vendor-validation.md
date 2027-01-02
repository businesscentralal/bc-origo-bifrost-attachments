# Incoming document vendor validation (#362)

`Storage.Attachment.CreateLinked` and `Storage.Upload.CommitToRecord` with
`target: IncomingDocument` check every non-empty `vendorNo` before their first write,
including when `incomingDocumentEntryNo` identifies an existing document.

The caller must have read permission on Vendor. Otherwise the response is
`PermissionDenied` on `vendorNo`. If the number is not found, the response is
`RecordNotFound`, naming `vendorNo` and its received value, with a translated next
step to check the record using `Data.Records.Get`. Multiple invalid parameters
are reported together as `MultipleErrors`.

Neither refusal creates or changes an incoming document, attachment or storage link.
CreateLinked leaves the stored file untouched. A refused CommitToRecord leaves the
upload Open with all its chunks, so the same uploadId can be retried with a valid
vendor number.

Omitted and empty vendor numbers leave the document vendor unchanged and require
no Vendor access. Numbers longer than 20 characters remain InvalidParameterFormat.
Existing blocked vendors are accepted: this check validates existence only.
CommitToRecord with target DocumentAttachment ignores vendorNo.

Tests in codeunits 96237 and 96218 exercise both public message entry points,
existing documents, corrected retries, boundary values, combined errors and
restricted users. The help errors and parameters remain English in both locales;
refusals and next steps use the caller's language.
