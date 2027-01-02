namespace Origo.Bifrost.Attachments.Test;

using Microsoft.Bank.Payment;
using Microsoft.Finance.GeneralLedger.Journal;
using System.IO;

/// <summary>#369: payment export prerequisites without any journal template read permission.</summary>
permissionset 96241 "Att369 Batch ori"
{
    Assignable = true;
    Access = Internal;

    Permissions =
        tabledata "Gen. Journal Line" = RIMD,
        tabledata "Data Exch." = RIMD,
        tabledata "Credit Transfer Register" = RIMD,
        tabledata "Gen. Journal Batch" = R;
}
