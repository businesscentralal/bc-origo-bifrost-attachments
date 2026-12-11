namespace Origo.Bifrost.Attachments.Test;

using Origo.Bifrost;

/// <summary>
/// #238 AC20/AC22 actor: Foundation's API role without User and Tenant Media read. BIFROST API ori includes LOGIN,
/// which grants both; this set excludes them so the guarded fallbacks of Storage.Attachment.ListForRecord can be proven.
/// </summary>
permissionset 96290 "Storage238 NoUsr ori"
{
    Assignable = true;
    Access = Internal;
    IncludedPermissionSets = "BIFROST API ori";
    ExcludedPermissionSets = "Storage238 Deny ori";
}
