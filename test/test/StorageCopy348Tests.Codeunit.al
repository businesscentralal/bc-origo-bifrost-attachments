namespace Origo.Bifrost.Attachments.Test;

using Microsoft.EServices.EDocument;
using Microsoft.Foundation.Attachment;
using Microsoft.Purchases.Document;
using Microsoft.Purchases.History;
using Microsoft.Sales.Customer;
using Microsoft.Sales.Document;
using Microsoft.Sales.History;
using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.Utilities;

/// <summary>Regression tests for #348: BC copies keep independent links to offloaded content.</summary>
codeunit 96231 "Storage Copy 348 Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;
    RequiredTestIsolation = Function;

    var
        Assert: Codeunit System.TestLibraries.Utilities."Library Assert";
        LibraryERM: Codeunit "Library - ERM";
        LibraryInventory: Codeunit "Library - Inventory";
        LibraryPurchase: Codeunit "Library - Purchase";
        LibrarySales: Codeunit "Library - Sales";
        AttachmentMgt: Codeunit "Storage Attachment Mgt ori";
        StorageCode: Code[20];
        ContentTok: Label 'X348 attachment content', Locked = true;

    [Test]
    procedure PurchaseInvoice_Mock()
    begin
        PurchasePosting(false, false, false, true);
    end;

    [Test]
    procedure PurchaseInvoice_External()
    begin
        PurchasePosting(false, false, false, false);
    end;

    [Test]
    procedure PurchaseCreditMemo_External()
    begin
        PurchasePosting(true, false, false, false);
    end;

    [Test]
    procedure PurchaseOrder_ReceiptAndInvoice()
    begin
        PurchasePosting(false, true, false, false);
    end;

    [Test]
    procedure PurchaseInvoice_LineAttachment()
    begin
        PurchasePosting(false, false, true, false);
    end;

    [Test]
    procedure SalesInvoice_External()
    begin
        SalesPosting(false);
    end;

    [Test]
    procedure SalesCreditMemo_External()
    begin
        SalesPosting(true);
    end;

    [Test]
    [HandlerFunctions('ConfirmYes,IgnoreMessage')]
    procedure SalesQuote_ToOrder()
    begin
        SalesConversion(false, false);
    end;

    [Test]
    [HandlerFunctions('ConfirmYes,IgnoreMessage')]
    procedure SalesQuote_ToInvoice()
    begin
        SalesConversion(true, false);
    end;

    [Test]
    [HandlerFunctions('ConfirmYes,IgnoreMessage')]
    procedure SalesBlanketOrder_ToOrder()
    begin
        SalesConversion(false, true);
    end;

    [Test]
    [HandlerFunctions('ConfirmYes,IgnoreMessage')]
    procedure PurchaseQuote_ToOrder()
    begin
        PurchaseConversion(false);
    end;

    [Test]
    [HandlerFunctions('ConfirmYes,IgnoreMessage')]
    procedure PurchaseBlanketOrder_ToOrder()
    begin
        PurchaseConversion(true);
    end;

    [Test]
    procedure CustomerRename_KeepsContent()
    var
        Customer: Record Customer;
        Attachment: Record "Document Attachment";
        SourceId: Guid;
    begin
        Initialize(false);
        CreateCustomerAttachment(Customer, Attachment);
        Offload(Attachment);
        SourceId := Attachment.SystemId;
        Customer.Rename('X348RENAMED');
        FindAttachment(Database::Customer, Customer."No.", Attachment);
        Assert.AreNotEqual(SourceId, Attachment.SystemId, 'Rename must create an independent attachment.');
        AssertOffloaded(Attachment);
        Restore(Attachment);
    end;

    [Test]
    procedure DeleteSourceFirst_Mock()
    begin
        SharedDelete(true, true, false);
    end;

    [Test]
    procedure DeleteCopyFirst_Mock()
    begin
        SharedDelete(false, true, false);
    end;

    [Test]
    procedure DeleteSourceFirst_External()
    begin
        SharedDelete(true, false, false);
    end;

    [Test]
    procedure DeleteCopyFirst_External()
    begin
        SharedDelete(false, false, false);
    end;

    [Test]
    procedure PreExistingFile_Mock()
    begin
        SharedDelete(true, true, true);
    end;

    [Test]
    procedure PreExistingFile_External()
    begin
        SharedDelete(false, false, true);
    end;

    [Test]
    procedure RestoreShared_BothOrders()
    var
        Source: Record "Document Attachment";
        CopyAttachment: Record "Document Attachment";
        Customer: Record Customer;
        Link: Record "Storage Attachment Link ori";
        Path: Text;
    begin
        Initialize(false);
        CreateCustomerAttachment(Customer, Source);
        Offload(Source);
        CopyRow(Source, CopyAttachment);
        Link.Get(Database::"Document Attachment", Source.SystemId);
        Path := Link."Storage Path";
        Restore(Source);
        Assert.IsTrue(FileExists(Path), 'Restoring the source keeps shared content.');
        AssertOffloaded(CopyAttachment);
        Restore(CopyAttachment);
        Assert.IsFalse(FileExists(Path), 'The last restore removes a file created by Bifrost.');
    end;

    [Test]
    procedure ExternalDeleteRefusal_RemovesLinkKeepsFile()
    var
        Customer: Record Customer;
        Attachment: Record "Document Attachment";
        Link: Record "Storage Attachment Link ori";
        External: Codeunit "Storage External 282 ori";
        Path: Text;
    begin
        Initialize(false);
        CreateCustomerAttachment(Customer, Attachment);
        Offload(Attachment);
        Link.Get(Database::"Document Attachment", Attachment.SystemId);
        Path := Link."Storage Path";
        External.Configure(true, false);
        Attachment.Delete(true);
        External.Configure(false, false);
        Assert.IsFalse(Link.Get(Database::"Document Attachment", Attachment.SystemId), 'Deletion removes its link even when the provider refuses.');
        Assert.IsTrue(FileExists(Path), 'Provider refusal leaves the file in storage.');
    end;

    [Test]
    procedure MissingMockFile_DeletionSucceeds()
    var
        Customer: Record Customer;
        Attachment: Record "Document Attachment";
        Link: Record "Storage Attachment Link ori";
        Setup: Record "Storage Setup ori";
        Connector: Interface "Storage Connector ori";
    begin
        Initialize(true);
        CreateCustomerAttachment(Customer, Attachment);
        Offload(Attachment);
        Link.Get(Database::"Document Attachment", Attachment.SystemId);
        Setup.Get(StorageCode);
        Connector := Setup."Storage Type";
        Connector.DeleteFile(Setup, Link."Storage Path");
        Attachment.Delete(true);
        Assert.IsFalse(Link.Get(Database::"Document Attachment", Attachment.SystemId), 'A missing Mock file must not prevent link cleanup.');
    end;

    [Test]
    procedure MissingConnection_DeletionSucceeds()
    var
        Customer: Record Customer;
        Attachment: Record "Document Attachment";
        Link: Record "Storage Attachment Link ori";
        Setup: Record "Storage Setup ori";
    begin
        Initialize(true);
        CreateCustomerAttachment(Customer, Attachment);
        Offload(Attachment);
        Setup.Get(StorageCode);
        Setup.Delete(false);
        Attachment.Delete(true);
        Assert.IsFalse(Link.Get(Database::"Document Attachment", Attachment.SystemId), 'A missing connection must not prevent link cleanup.');
    end;

    [Test]
    procedure AttachmentID_BackfillAndNoGuess()
    var
        Customer: Record Customer;
        Attachment: Record "Document Attachment";
        CopyAttachment: Record "Document Attachment";
        Link: Record "Storage Attachment Link ori";
        OtherLink: Record "Storage Attachment Link ori";
        Subscriber: Codeunit "Storage Attachment Subscr ori";
    begin
        Initialize(false);
        CreateCustomerAttachment(Customer, Attachment);
        Offload(Attachment);
        Link.Get(Database::"Document Attachment", Attachment.SystemId);
        Assert.AreEqual(Attachment.ID, Link."Attachment ID", 'New links index the attachment ID.');
        Link."Attachment ID" := 0;
        Link.Modify();
        Link.BackfillAttachmentIDs();
        Link.Get(Database::"Document Attachment", Attachment.SystemId);
        Assert.AreEqual(Attachment.ID, Link."Attachment ID", 'Upgrade fills the existing attachment ID.');
        CopyAttachment := Attachment;
        Clear(CopyAttachment.SystemId);
        CopyAttachment."No." := 'X348COPY';
        Assert.IsTrue(Subscriber.FindCopySource(CopyAttachment, OtherLink), 'A matching ID and name identifies the source.');
        CopyAttachment."File Name" := 'Xunrelated';
        Assert.IsFalse(Subscriber.FindCopySource(CopyAttachment, OtherLink), 'A different file name must not claim the link.');
        CopyAttachment."File Name" := Attachment."File Name";
        OtherLink := Link;
        OtherLink."Record System Id" := CreateGuid();
        OtherLink."Storage Path" := 'Xambiguous.txt';
        Clear(OtherLink.SystemId);
        OtherLink.Insert(false);
        Assert.IsFalse(Subscriber.FindCopySource(CopyAttachment, OtherLink), 'Different stored files with the same ID and name are ambiguous.');
        Link.Get(Database::"Document Attachment", Attachment.SystemId);
        Assert.IsFalse(Link."Created Storage File", 'Ambiguity must preserve source files.');
    end;

    [Test]
    procedure IncomingLink_AlsoProtectsSharedFile()
    var
        Customer: Record Customer;
        Source: Record "Document Attachment";
        Incoming: Record "Incoming Document";
        IncomingAttachment: Record "Incoming Document Attachment";
        Link: Record "Storage Attachment Link ori";
        Blob: Codeunit "Temp Blob";
        Stream: InStream;
        Output: OutStream;
        Path: Text;
        EntryNo: Integer;
    begin
        Initialize(false);
        CreateCustomerAttachment(Customer, Source);
        Offload(Source);
        Link.Get(Database::"Document Attachment", Source.SystemId);
        Path := Link."Storage Path";
        EntryNo := Incoming.CreateIncomingDocument('X348 shared incoming link', '');
        Incoming.Get(EntryNo);
        Blob.CreateOutStream(Output);
        Output.WriteText(ContentTok);
        Blob.CreateInStream(Stream);
        Incoming.AddAttachmentFromStream(IncomingAttachment, 'X348', 'txt', Stream);
        Clear(IncomingAttachment.Content);
        IncomingAttachment.Modify();
        Link."Table ID" := Database::"Incoming Document Attachment";
        Link."Record System Id" := IncomingAttachment.SystemId;
        Link."Inc. Doc. Entry No." := IncomingAttachment."Incoming Document Entry No.";
        Link."Inc. Doc. Line No." := IncomingAttachment."Line No.";
        Clear(Link.SystemId);
        Link.Insert(true);
        Source.Delete(true);
        Assert.IsTrue(FileExists(Path), 'An incoming document link protects the same file.');
        Clear(Blob);
        Assert.IsTrue(IncomingAttachment.GetContent(Blob), 'The incoming attachment remains readable.');
        Assert.AreEqual(StrLen(ContentTok), Blob.Length(), 'The incoming attachment retains its size.');
        IncomingAttachment.Delete(true);
        Assert.IsFalse(FileExists(Path), 'The last incoming link removes the owned file.');
    end;

    [Test]
    procedure ContentCheck_OnlyOffloadedCopies()
    var
        Customer: Record Customer;
        Attachment: Record "Document Attachment";
        CopyAttachment: Record "Document Attachment";
        Subscriber: Codeunit "Storage Attachment Subscr ori";
        Handled: Boolean;
    begin
        Initialize(false);
        CreateCustomerAttachment(Customer, Attachment);
        Subscriber.AllowOffloadedCopy(Attachment, Handled);
        Assert.IsFalse(Handled, 'Local attachment keeps the base content check.');
        Offload(Attachment);
        CopyAttachment := Attachment;
        Clear(CopyAttachment.SystemId);
        CopyAttachment."No." := 'X348COPY';
        Subscriber.AllowOffloadedCopy(CopyAttachment, Handled);
        Assert.IsTrue(Handled, 'Bifrost permits the copy without the Microsoft external-storage subscriber.');
        Handled := false;
        CopyAttachment.ID := 0;
        Subscriber.AllowOffloadedCopy(CopyAttachment, Handled);
        Assert.IsFalse(Handled, 'An unidentified empty attachment must not bypass validation.');
    end;

    [Test]
    procedure SharedFile_AliasConnectionCanonicalPath()
    var
        Customer: Record Customer;
        Source: Record "Document Attachment";
        CopyAttachment: Record "Document Attachment";
        Setup: Record "Storage Setup ori";
        AliasSetup: Record "Storage Setup ori";
        Link: Record "Storage Attachment Link ori";
    begin
        Initialize(false);
        CreateCustomerAttachment(Customer, Source);
        Offload(Source);
        CopyRow(Source, CopyAttachment);
        Setup.Get(StorageCode);
        AliasSetup := Setup;
        AliasSetup.Code := 'X348ALIAS';
        AliasSetup."Base Path" := 'bifrost-attachments';
        Clear(AliasSetup.SystemId);
        AliasSetup.Insert(true);
        Link.Get(Database::"Document Attachment", CopyAttachment.SystemId);
        Link."Storage Code" := AliasSetup.Code;
        Link."Storage Path" := CopyStr('/' + CopyStr(Link."Storage Path", StrLen(AliasSetup."Base Path") + 2) + '/', 1, MaxStrLen(Link."Storage Path"));
        Link.Modify();
        AttachmentMgt.SetNativeExternalStorageFields(CopyAttachment.SystemId, Link."Storage Code", Link."Storage Path");
        Source.Delete(true);
        AssertOffloaded(CopyAttachment);
        Restore(CopyAttachment);
        Assert.IsFalse(FileExists('bifrost-attachments/1173/' + Format(Source.SystemId, 0, 4) + '/X348.txt'), 'The last alias link owns the same canonical file.');
    end;

    [Test]
    procedure CopyAndRestore_WithRestrictedStorageRights()
    var
        Customer: Record Customer;
        Source: Record "Document Attachment";
        CopyAttachment: Record "Document Attachment";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        Initialize(true);
        CreateCustomerAttachment(Customer, Source);
        Offload(Source);
        CopyRow(Source, CopyAttachment);
        Commit();
        LowerPermissions.StartLoggingNAVPermissions();
        LowerPermissions.SetExactPermissionSet('Storage79 Test ori');
        LowerPermissions.AddPermissionSet('BIFROST API ori');
        LowerPermissions.AddPermissionSet('BIFROST Attach ori');
        LowerPermissions.AddPermissionSet('Storage79 Source ori');
        LowerPermissions.AddPermissionSet('Storage79 Target ori');
        Assert.IsTrue(LowerPermissions.HasChangedPermissions(), 'Restricted permissions must be active.');
        Assert.IsFalse(Customer.WritePermission(), 'The actor must not inherit broad customer write rights.');
        Source.Delete(true);
        AssertOffloaded(CopyAttachment);
        Restore(CopyAttachment);
        LowerPermissions.StopLoggingNAVPermissions();
    end;

    [Test]
    procedure LocalControl_PostedWithoutOffload()
    var
        Header: Record "Purchase Header";
        Attachment: Record "Document Attachment";
        RecRef: RecordRef;
        PostedNo: Code[20];
    begin
        Initialize(false);
        LibraryPurchase.CreatePurchaseInvoice(Header);
        RecRef.GetTable(Header);
        Attach(RecRef, Attachment);
        PostedNo := LibraryPurchase.PostPurchaseDocument(Header, true, true);
        FindAttachment(Database::"Purch. Inv. Header", PostedNo, Attachment);
        AssertContent(Attachment);
        Attachment.CalcFields("Offloaded ori");
        Assert.IsFalse(Attachment."Offloaded ori", 'Local control stays local.');
    end;

    local procedure PurchasePosting(CreditMemo: Boolean; Order: Boolean; OnLine: Boolean; UseMock: Boolean)
    var
        Header: Record "Purchase Header";
        Line: Record "Purchase Line";
        Receipt: Record "Purch. Rcpt. Header";
        Attachment: Record "Document Attachment";
        RecRef: RecordRef;
        SourceId: Guid;
        SourceNo: Code[20];
        PostedNo: Code[20];
        TargetTable: Integer;
    begin
        // [GIVEN] A self-contained purchase document and offloaded header or line attachment.
        Initialize(UseMock);
        if CreditMemo then
            LibraryPurchase.CreatePurchaseCreditMemo(Header)
        else
            if Order then
                LibraryPurchase.CreatePurchaseOrder(Header)
            else
                LibraryPurchase.CreatePurchaseInvoice(Header);
        SourceNo := Header."No.";
        RecRef.GetTable(Header);
        if OnLine then begin
            Line.SetRange("Document Type", Header."Document Type");
            Line.SetRange("Document No.", Header."No.");
            Line.FindFirst();
            RecRef.GetTable(Line);
        end;
        Attach(RecRef, Attachment);
        Offload(Attachment);
        SourceId := Attachment.SystemId;
        // [WHEN] BC posts the document, creating its normal attachment copies.
        PostedNo := LibraryPurchase.PostPurchaseDocument(Header, true, true);
        TargetTable := Database::"Purch. Inv. Header";
        if CreditMemo then
            TargetTable := Database::"Purch. Cr. Memo Hdr.";
        if OnLine then
            TargetTable := Database::"Purch. Inv. Line";
        FindAttachment(TargetTable, PostedNo, Attachment);
        // [THEN] Content, offloaded state, metadata and restore survive source deletion.
        Assert.IsFalse(Header.Get(Header."Document Type", SourceNo), 'The original purchase document is deleted.');
        Assert.AreNotEqual(SourceId, Attachment.SystemId, 'The posted attachment has its own identity.');
        AssertOffloaded(Attachment);
        if Order then begin
            Receipt.SetRange("Order No.", SourceNo);
            Receipt.FindFirst();
            FindAttachment(Database::"Purch. Rcpt. Header", Receipt."No.", Attachment);
            AssertOffloaded(Attachment);
        end;
        Restore(Attachment);
    end;

    local procedure SalesPosting(CreditMemo: Boolean)
    var
        Header: Record "Sales Header";
        Attachment: Record "Document Attachment";
        RecRef: RecordRef;
        PostedNo: Code[20];
        TargetTable: Integer;
    begin
        Initialize(false);
        if CreditMemo then
            LibrarySales.CreateSalesCreditMemo(Header)
        else
            LibrarySales.CreateSalesInvoice(Header);
        RecRef.GetTable(Header);
        Attach(RecRef, Attachment);
        Offload(Attachment);
        PostedNo := LibrarySales.PostSalesDocument(Header, true, true);
        TargetTable := Database::"Sales Invoice Header";
        if CreditMemo then
            TargetTable := Database::"Sales Cr.Memo Header";
        FindAttachment(TargetTable, PostedNo, Attachment);
        AssertOffloaded(Attachment);
        Restore(Attachment);
    end;

    local procedure SalesConversion(ToInvoice: Boolean; Blanket: Boolean)
    var
        Header: Record "Sales Header";
        NewHeader: Record "Sales Header";
        Line: Record "Sales Line";
        Attachment: Record "Document Attachment";
        Source: Record "Document Attachment";
        QuoteToOrder: Codeunit "Sales-Quote to Order";
        QuoteToInvoice: Codeunit "Sales-Quote to Invoice";
        BlanketToOrder: Codeunit "Blanket Sales Order to Order";
        RecRef: RecordRef;
    begin
        Initialize(false);
        if Blanket then begin
            LibrarySales.CreateSalesHeader(Header, Header."Document Type"::"Blanket Order", '');
            LibrarySales.CreateSalesLine(Line, Header, Line.Type::Item, LibraryInventory.CreateItemNo(), 1);
            Line.Validate("Unit Price", 1);
            Line.Modify(true);
        end else
            LibrarySales.CreateSalesQuoteForCustomerNo(Header, '');
        RecRef.GetTable(Header);
        Attach(RecRef, Attachment);
        Offload(Attachment);
        Source := Attachment;
        if Blanket then begin
            BlanketToOrder.Run(Header);
            BlanketToOrder.GetSalesOrderHeader(NewHeader);
        end else
            if ToInvoice then begin
                QuoteToInvoice.Run(Header);
                QuoteToInvoice.GetSalesInvoiceHeader(NewHeader);
            end else begin
                QuoteToOrder.Run(Header);
                QuoteToOrder.GetSalesOrderHeader(NewHeader);
            end;
        FindAttachment(Database::"Sales Header", NewHeader."No.", Attachment);
        AssertOffloaded(Attachment);
        if Blanket then
            AssertOffloaded(Source)
        else
            Assert.IsFalse(Source.GetBySystemId(Source.SystemId), 'The quote attachment is deleted.');
    end;

    local procedure PurchaseConversion(Blanket: Boolean)
    var
        Header: Record "Purchase Header";
        NewHeader: Record "Purchase Header";
        Line: Record "Purchase Line";
        Attachment: Record "Document Attachment";
        Source: Record "Document Attachment";
        QuoteToOrder: Codeunit "Purch.-Quote to Order";
        BlanketToOrder: Codeunit "Blanket Purch. Order to Order";
        RecRef: RecordRef;
    begin
        Initialize(false);
        if Blanket then begin
            LibraryPurchase.CreatePurchHeader(Header, Header."Document Type"::"Blanket Order", '');
            LibraryPurchase.CreatePurchaseLine(Line, Header, Line.Type::Item, LibraryInventory.CreateItemNo(), 1);
            Line.Validate("Direct Unit Cost", 1);
            Line.Modify(true);
        end else
            LibraryPurchase.CreatePurchaseQuote(Header);
        RecRef.GetTable(Header);
        Attach(RecRef, Attachment);
        Offload(Attachment);
        Source := Attachment;
        if Blanket then begin
            BlanketToOrder.Run(Header);
            BlanketToOrder.GetPurchOrderHeader(NewHeader);
        end else begin
            QuoteToOrder.Run(Header);
            QuoteToOrder.GetPurchOrderHeader(NewHeader);
        end;
        FindAttachment(Database::"Purchase Header", NewHeader."No.", Attachment);
        AssertOffloaded(Attachment);
        if Blanket then
            AssertOffloaded(Source)
        else
            Assert.IsFalse(Source.GetBySystemId(Source.SystemId), 'The quote attachment is deleted.');
    end;

    local procedure SharedDelete(SourceFirst: Boolean; UseMock: Boolean; PreExisting: Boolean)
    var
        Customer: Record Customer;
        Source: Record "Document Attachment";
        CopyAttachment: Record "Document Attachment";
        Link: Record "Storage Attachment Link ori";
        Path: Text;
    begin
        Initialize(UseMock);
        CreateCustomerAttachment(Customer, Source);
        if PreExisting then
            OffloadExisting(Source)
        else
            Offload(Source);
        Link.Get(Database::"Document Attachment", Source.SystemId);
        Path := Link."Storage Path";
        Assert.AreEqual(not PreExisting, Link."Created Storage File", 'Only a newly created file is owned.');
        CopyRow(Source, CopyAttachment);
        if SourceFirst then begin
            Source.Delete(true);
            AssertOffloaded(CopyAttachment);
            CopyAttachment.Delete(true);
        end else begin
            CopyAttachment.Delete(true);
            AssertOffloaded(Source);
            Source.Delete(true);
        end;
        Assert.AreEqual(PreExisting, FileExists(Path), 'Only the last link may delete a file created by Bifrost.');
        Link.SetRange("Storage Code", StorageCode);
        Assert.IsTrue(Link.IsEmpty(), 'Both attachments remove their own links.');
    end;

    local procedure Initialize(UseMock: Boolean)
    var
        Setup: Record "Storage Setup ori";
        MockState: Codeunit "Storage Mock State";
        External: Codeunit "Storage External 282 ori";
    begin
        StorageCode := CopyStr('X348' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(StorageCode));
        LibraryERM.SetAllowPostingFromTo(0D, 0D);
        MockState.Reset();
        External.Configure(false, false);
        Setup.Init();
        Setup.Code := StorageCode;
        Setup.Enabled := true;
        Setup."Storage Type" := Setup."Storage Type"::"External 282";
        if UseMock then
            Setup."Storage Type" := Setup."Storage Type"::Mock;
        Setup.Insert(true);
    end;

    local procedure CreateCustomerAttachment(var Customer: Record Customer; var Attachment: Record "Document Attachment")
    var
        RecRef: RecordRef;
    begin
        Customer.Init();
        Customer."No." := CopyStr('X348' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(Customer."No."));
        Customer.Insert(true);
        RecRef.GetTable(Customer);
        Attach(RecRef, Attachment);
    end;

    local procedure Attach(RecRef: RecordRef; var Attachment: Record "Document Attachment")
    var
        Blob: Codeunit "Temp Blob";
        Stream: OutStream;
    begin
        Blob.CreateOutStream(Stream);
        Stream.WriteText(ContentTok);
        Attachment.SaveAttachment(RecRef, 'X348.txt', Blob);
        Attachment.SetRange("Table ID", RecRef.Number());
        Attachment.FindLast();
    end;

    local procedure Offload(var Attachment: Record "Document Attachment")
    var
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
        Result: JsonObject;
    begin
        Request.Add('target', 'DocumentAttachment');
        Request.Add('systemId', Format(Attachment.SystemId, 0, 4));
        Request.Add('storageCode', StorageCode);
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(Request);
        Assert.IsTrue(AttachmentMgt.Offload(TempArgument, Result), 'Offload succeeds.');
        Attachment.GetBySystemId(Attachment.SystemId);
    end;

    local procedure OffloadExisting(var Attachment: Record "Document Attachment")
    var
        TempTempArgument: Record "Message Argument ori" temporary;
        Setup: Record "Storage Setup ori";
        Blob: Codeunit "Temp Blob";
        Connector: Interface "Storage Connector ori";
        Stream: OutStream;
        Request: JsonObject;
        Result: JsonObject;
    begin
        Setup.Get(StorageCode);
        Connector := Setup."Storage Type";
        Blob.CreateOutStream(Stream);
        Stream.WriteText(ContentTok);
        Connector.CreateFile(Setup, 'X348pre/X348.txt', Blob);
        Request.Add('target', 'DocumentAttachment');
        Request.Add('systemId', Format(Attachment.SystemId, 0, 4));
        Request.Add('storageCode', StorageCode);
        Request.Add('folderPath', 'X348pre');
        Request.Add('overwrite', true);
        TempTempArgument.SetRequestJson(Request);
        Assert.IsTrue(AttachmentMgt.Offload(TempTempArgument, Result), 'Explicitly overwriting a pre-existing file succeeds.');
        Attachment.GetBySystemId(Attachment.SystemId);
    end;

    local procedure Restore(var Attachment: Record "Document Attachment")
    var
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
        Result: JsonObject;
    begin
        Request.Add('target', 'DocumentAttachment');
        Request.Add('systemId', Format(Attachment.SystemId, 0, 4));
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(Request);
        Assert.IsTrue(AttachmentMgt.Restore(TempArgument, Result), 'Restore succeeds.');
        Attachment.GetBySystemId(Attachment.SystemId);
        Attachment.CalcFields("Offloaded ori");
        Assert.IsFalse(Attachment."Offloaded ori", 'Restore removes its link.');
        AssertContent(Attachment);
    end;

    local procedure CopyRow(Source: Record "Document Attachment"; var CopyAttachment: Record "Document Attachment")
    var
        Customer: Record Customer;
    begin
        if (Source."Table ID" = Database::Customer) and not Customer.Get('X348COPY') then begin
            Customer.Init();
            Customer."No." := 'X348COPY';
            Customer.Insert(true);
        end;
        CopyAttachment := Source;
        Clear(CopyAttachment.SystemId);
        CopyAttachment."No." := 'X348COPY';
        CopyAttachment.Insert(true);
    end;

    local procedure FindAttachment(TableId: Integer; DocumentNo: Code[20]; var Attachment: Record "Document Attachment")
    begin
        Attachment.Reset();
        Attachment.SetRange("Table ID", TableId);
        Attachment.SetRange("No.", DocumentNo);
        Assert.IsTrue(Attachment.FindFirst(), 'BC must retain the copied attachment.');
    end;

    local procedure AssertOffloaded(var Attachment: Record "Document Attachment")
    var
        Link: Record "Storage Attachment Link ori";
    begin
        Attachment.GetBySystemId(Attachment.SystemId);
        Attachment.CalcFields("Offloaded ori");
        Assert.IsTrue(Attachment."Offloaded ori", 'The copy remains offloaded.');
        Link.Get(Database::"Document Attachment", Attachment.SystemId);
        Assert.AreEqual(StrLen(ContentTok), Link."Content Size", 'The copied link retains its size.');
        Assert.AreEqual(Attachment.ID, Link."Attachment ID", 'The copied ID remains indexed.');
        AssertContent(Attachment);
        if Attachment."Table ID" in [Database::Customer, Database::"Purch. Inv. Header", Database::"Purch. Cr. Memo Hdr.", Database::"Sales Invoice Header", Database::"Sales Cr.Memo Header", Database::"Sales Header", Database::"Purchase Header"] then
            AssertListing(Attachment);
    end;

    local procedure AssertContent(var Attachment: Record "Document Attachment")
    var
        Blob: Codeunit "Temp Blob";
        Stream: InStream;
        Content: Text;
    begin
        Attachment.GetAsTempBlob(Blob);
        Blob.CreateInStream(Stream);
        Stream.ReadText(Content);
        Assert.AreEqual(ContentTok, Content, 'The attachment retains the original bytes.');
    end;

    local procedure AssertListing(Attachment: Record "Document Attachment")
    var
        TempArgument: Record "Message Argument ori" temporary;
        DocumentAttachmentMgmt: Codeunit "Document Attachment Mgmt";
        RecRef: RecordRef;
        Request: JsonObject;
        Result: JsonObject;
        Row: JsonObject;
        RowsToken: JsonToken;
        RowToken: JsonToken;
        ValueToken: JsonToken;
        Found: Boolean;
    begin
        Assert.IsTrue(DocumentAttachmentMgmt.GetRefTable(RecRef, Attachment), 'The attachment has a host record.');
        Request.Add('tableId', Attachment."Table ID");
        Request.Add('recordSystemId', Format(RecRef.Field(RecRef.SystemIdNo()).Value, 0, 4));
        RecRef.Close();
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(Request);
        Assert.IsTrue(AttachmentMgt.ListForRecord(TempArgument, Result), 'ListForRecord succeeds for the copied attachment.');
        Result.Get('attachments', RowsToken);
        foreach RowToken in RowsToken.AsArray() do begin
            Row := RowToken.AsObject();
            Row.Get('systemId', ValueToken);
            if ValueToken.AsValue().AsText() = Format(Attachment.SystemId, 0, 4) then begin
                Found := true;
                Row.Get('offloaded', ValueToken);
                Assert.IsTrue(ValueToken.AsValue().AsBoolean(), 'ListForRecord reports offloaded true.');
                Row.Get('sizeBytes', ValueToken);
                Assert.AreEqual(StrLen(ContentTok), ValueToken.AsValue().AsInteger(), 'ListForRecord retains the copied size.');
            end;
        end;
        Assert.IsTrue(Found, 'ListForRecord contains the copy.');
    end;

    local procedure FileExists(Path: Text): Boolean
    var
        Setup: Record "Storage Setup ori";
        Connector: Interface "Storage Connector ori";
    begin
        Setup.Get(StorageCode);
        Connector := Setup."Storage Type";
        exit(Connector.FileExists(Setup, Path));
    end;

    [ConfirmHandler]
    procedure ConfirmYes(Question: Text[1024]; var Reply: Boolean)
    begin
        Reply := true;
    end;

    [MessageHandler]
    procedure IgnoreMessage(Message: Text[1024])
    begin
    end;
}
