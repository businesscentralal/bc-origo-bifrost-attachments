namespace Origo.Bifrost.Attachments;

/// <summary>Optional connector capability reporting whether the most recent listing reached its end.</summary>
interface "Storage Listing ori"
{
    /// <summary>Returns true when the connector stopped before exhausting its listing.</summary>
    /// <returns>Whether additional provider entries may exist.</returns>
    procedure ListingTruncated(): Boolean
}
