namespace Origo.Bifrost.Attachments.Test;

/// <summary>Execution rights for the issue 341 concurrency and rollback test helpers.</summary>
permissionset 96299 "Att341 Test ori"
{
    Assignable = true;
    Permissions = codeunit "DataExch Delete341 Tests ori" = X,
                  codeunit "DataExch Delete341 Sess ori" = X,
                  codeunit "DataExch Delete341 Call ori" = X;
}
