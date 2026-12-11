namespace Origo.Bifrost.Attachments;

/// <summary>
/// Capture metadata of one document attachment created through
/// <c>Storage.Attachment.CreateForRecord</c> or <c>Storage.Upload.CommitToRecord</c> (#238): kind,
/// capture time, the user who sent it, a caption and the content size known at create. Keyed by
/// the <c>Document Attachment</c> SystemId; a row exists only when the caller sent at least one of
/// <c>kind</c>, <c>capturedAt</c> or <c>caption</c>. No location is stored (Gunnar 07.12.2026, D3).
/// The row is deleted with its attachment by <c>Storage Attachment Subscr ori</c>.
/// </summary>
table 10035140 "Storage Attach. Meta ori"
{
    Extensible = false;
    Caption = 'Bifrost Storage Attachment Metadata', Comment = 'is-IS=Lýsigögn viðhengis Bifröst geymslu';
    DataClassification = CustomerContent;
    Access = Internal;

    fields
    {
        field(1; "Attachment System Id"; Guid)
        {
            Caption = 'Attachment System Id', Comment = 'is-IS=Kerfiskenni viðhengis';
            ToolTip = 'Specifies the SystemId of the document attachment the metadata belongs to.', Comment = 'is-IS=Tilgreinir kerfiskenni fylgiskjalsins sem lýsigögnin tilheyra.';
        }
        field(2; Kind; Enum "Storage Capture Kind ori")
        {
            Caption = 'Kind', Comment = 'is-IS=Tegund';
            ToolTip = 'Specifies what the attachment is: photo, signature, document or voice note.', Comment = 'is-IS=Tilgreinir hvað viðhengið er: ljósmynd, undirskrift, skjal eða raddskilaboð.';
        }
        field(3; "Captured At"; DateTime)
        {
            Caption = 'Captured At', Comment = 'is-IS=Tekið upp';
            ToolTip = 'Specifies when the client captured the file, as sent by the client.', Comment = 'is-IS=Tilgreinir hvenær biðlarinn tók skrána upp, eins og biðlarinn sendi.';
        }
        field(4; "Captured By"; Guid)
        {
            Caption = 'Captured By', Comment = 'is-IS=Tekið upp af';
            ToolTip = 'Specifies the user who sent the attachment.', Comment = 'is-IS=Tilgreinir notandann sem sendi viðhengið.';
            DataClassification = EndUserIdentifiableInformation;
        }
        field(5; Caption; Text[250])
        {
            Caption = 'Caption', Comment = 'is-IS=Myndatexti';
            ToolTip = 'Specifies the short caption sent with the attachment.', Comment = 'is-IS=Tilgreinir stutta myndatextann sem var sendur með viðhenginu.';
        }
        field(6; "Size Bytes"; Integer)
        {
            Caption = 'Size Bytes', Comment = 'is-IS=Stærð í bætum';
            ToolTip = 'Specifies the content length in bytes known when the attachment was created.', Comment = 'is-IS=Tilgreinir lengd innihalds í bætum þegar viðhengið var stofnað.';
        }
    }

    keys
    {
        key(PK; "Attachment System Id")
        {
            Clustered = true;
        }
        key(CapturedAt; "Captured At")
        {
        }
    }
}
