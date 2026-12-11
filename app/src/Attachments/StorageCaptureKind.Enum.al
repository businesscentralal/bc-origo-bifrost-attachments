namespace Origo.Bifrost.Attachments;

/// <summary>
/// What a chat client captured for a document attachment (#238). Stored in
/// <c>Storage Attach. Meta ori</c> and sent as the optional <c>kind</c> key of
/// <c>Storage.Attachment.CreateForRecord</c> and <c>Storage.Upload.CommitToRecord</c>.
/// The blank value means the caller did not say.
/// </summary>
enum 10035138 "Storage Capture Kind ori"
{
    Extensible = false;
    Access = Internal;
    Caption = 'Bifrost Storage Capture Kind', Comment = 'is-IS=Tegund upptöku Bifröst geymslu';

    value(0; " ")
    {
        Caption = ' ', Locked = true;
    }
    value(1; photo)
    {
        Caption = 'Photo', Comment = 'is-IS=Ljósmynd';
    }
    value(2; signature)
    {
        Caption = 'Signature', Comment = 'is-IS=Undirskrift';
    }
    value(3; document)
    {
        Caption = 'Document', Comment = 'is-IS=Skjal';
    }
    value(4; voiceNote)
    {
        Caption = 'Voice Note', Comment = 'is-IS=Raddskilaboð';
    }
}
