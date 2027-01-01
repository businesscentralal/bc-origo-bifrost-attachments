namespace Origo.Bifrost.Attachments.Test;

using Microsoft.Foundation.Attachment;
using Microsoft.Purchases.Document;
using Microsoft.Purchases.History;
using Microsoft.Sales.Customer;
using Microsoft.Sales.Document;
using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.Utilities;

/// <summary>Regression tests for #349: capture details follow every attachment copy that Business Central makes.</summary>
codeunit 96233 "Storage Copy 349 Tests ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;
    RequiredTestIsolation = Function;

    var
        Assert: Codeunit System.TestLibraries.Utilities."Library Assert";
        LibraryERM: Codeunit "Library - ERM";
        LibraryInventory: Codeunit "Library - Inventory";
        LibraryPurchase: Codeunit "Library - Purchase";
        LibrarySales: Codeunit "Library - Sales";
        AttachmentMgt: Codeunit "Storage Attachment Mgt ori";
        StorageCode: Code[20];
        ContentTok: Label 'X349 attachment content', Locked = true;
        CaptionTok: Label 'X349 delivery note', Locked = true;
        FileNameTok: Label 'X349.txt', Locked = true;
        CapturedAtTok: Label '2026-12-11T08:30:00Z', Locked = true;

    [Test]
    procedure PurchaseInvoice_Local()
    begin
        PurchasePosting(false, false, false, false);
    end;

    [Test]
    procedure PurchaseInvoice_Offloaded()
    begin
        PurchasePosting(false, false, false, true);
    end;

    [Test]
    procedure PurchaseCreditMemo()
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
    procedure SalesInvoice()
    begin
        SalesPosting(false);
    end;

    [Test]
    procedure SalesCreditMemo()
    begin
        SalesPosting(true);
    end;

    [Test]
    procedure SalesQuote_ToOrder()
    begin
        SalesConversion(false, false, false);
    end;

    [Test]
    procedure SalesQuote_ToOrder_LineAttachment()
    begin
        SalesConversion(false, false, true);
    end;

    [Test]
    procedure SalesQuote_ToInvoice()
    begin
        SalesConversion(true, false, false);
    end;

    [Test]
    procedure SalesBlanketOrder_ToOrder()
    begin
        SalesConversion(false, true, true);
    end;

    [Test]
    procedure PurchaseQuote_ToOrder()
    begin
        PurchaseConversion(false);
    end;

    [Test]
    procedure PurchaseBlanketOrder_ToOrder_DeleteCopyFirst()
    begin
        PurchaseConversion(true);
    end;

    [Test]
    procedure CustomerRename_KeepsDetails()
    var
        Customer: Record Customer;
        Attachment: Record "Document Attachment";
        TempExpected: Record "Storage Attach. Meta ori" temporary;
        SourceId: Guid;
    begin
        // [GIVEN] A customer with a captured attachment.
        Initialize();
        CreateCustomer(Customer);
        AttachCaptured(Customer.RecordId().GetRecord(), Attachment, TempExpected);
        SourceId := Attachment.SystemId;
        // [WHEN] The customer is renamed.
        Customer.Rename('X349RENAMED');
        // [THEN] The attachment of the renamed customer has the details and the old row is gone.
        FindAttachment(Database::Customer, Customer."No.", Attachment);
        Assert.AreNotEqual(SourceId, Attachment.SystemId, 'Rename creates a new attachment row.');
        AssertDetails(Attachment, TempExpected);
        AssertListing(Attachment, TempExpected);
        AssertNoDetails(SourceId);
    end;

    [Test]
    procedure DeleteSourceFirst_CopyKeepsDetails()
    var
        Customer: Record Customer;
        Source: Record "Document Attachment";
        CopyAttachment: Record "Document Attachment";
        TempExpected: Record "Storage Attach. Meta ori" temporary;
    begin
        // [GIVEN] A captured attachment and its copy.
        Initialize();
        CreateCustomer(Customer);
        AttachCaptured(Customer.RecordId().GetRecord(), Source, TempExpected);
        CopyRow(Source, CopyAttachment);
        // [WHEN] The first attachment is deleted.
        Source.Delete(true);
        // [THEN] Only its own details are deleted.
        AssertNoDetails(Source.SystemId);
        AssertDetails(CopyAttachment, TempExpected);
        // [WHEN] The copy is deleted. [THEN] Its details are deleted too.
        CopyAttachment.Delete(true);
        AssertNoDetails(CopyAttachment.SystemId);
    end;

    [Test]
    procedure NoDetails_BehavesAsBefore()
    var
        Header: Record "Purchase Header";
        Attachment: Record "Document Attachment";
        TempNone: Record "Storage Attach. Meta ori" temporary;
        PostedNo: Code[20];
    begin
        // [GIVEN] An invoice with an attachment that has no capture details.
        Initialize();
        LibraryPurchase.CreatePurchaseInvoice(Header);
        AttachPlain(Header.RecordId().GetRecord(), Attachment);
        AssertNoDetails(Attachment.SystemId);
        // [WHEN] The invoice is posted.
        PostedNo := LibraryPurchase.PostPurchaseDocument(Header, true, true);
        // [THEN] The content is there, and no details were created.
        FindAttachment(Database::"Purch. Inv. Header", PostedNo, Attachment);
        AssertContent(Attachment);
        AssertNoDetails(Attachment.SystemId);
        AssertListing(Attachment, TempNone);
    end;

    [Test]
    procedure SameFileName_UnrelatedAttachmentsKeepOwnDetails()
    var
        Customer: Record Customer;
        Header: Record "Purchase Header";
        PlainHeader: Record "Purchase Header";
        Attachment: Record "Document Attachment";
        OtherAttachment: Record "Document Attachment";
        TempExpected: Record "Storage Attach. Meta ori" temporary;
        TempOther: Record "Storage Attach. Meta ori" temporary;
        PostedNo: Code[20];
        PlainPostedNo: Code[20];
    begin
        // [GIVEN] Three attachments with the same file name: two with different details and one without.
        Initialize();
        CreateCustomer(Customer);
        AttachCaptured(Customer.RecordId().GetRecord(), OtherAttachment, TempOther);
        ChangeCaption(OtherAttachment, TempOther, 'X349 other');
        LibraryPurchase.CreatePurchaseInvoice(Header);
        AttachCaptured(Header.RecordId().GetRecord(), Attachment, TempExpected);
        LibraryPurchase.CreatePurchaseInvoice(PlainHeader);
        AttachPlain(PlainHeader.RecordId().GetRecord(), Attachment);
        // [WHEN] Both invoices are posted.
        PostedNo := LibraryPurchase.PostPurchaseDocument(Header, true, true);
        PlainPostedNo := LibraryPurchase.PostPurchaseDocument(PlainHeader, true, true);
        // [THEN] No attachment takes the details of another.
        FindAttachment(Database::"Purch. Inv. Header", PostedNo, Attachment);
        AssertDetails(Attachment, TempExpected);
        FindAttachment(Database::"Purch. Inv. Header", PlainPostedNo, Attachment);
        AssertNoDetails(Attachment.SystemId);
        AssertDetails(OtherAttachment, TempOther);
    end;

    [Test]
    procedure SeveralSources_OnlyIdenticalDetailsAreCopied()
    var
        Customer: Record Customer;
        Source: Record "Document Attachment";
        SecondSource: Record "Document Attachment";
        CopyAttachment: Record "Document Attachment";
        TempExpected: Record "Storage Attach. Meta ori" temporary;
        TempChanged: Record "Storage Attach. Meta ori" temporary;
    begin
        // [GIVEN] Two attachments with the same ID and identical details.
        Initialize();
        CreateCustomer(Customer);
        AttachCaptured(Customer.RecordId().GetRecord(), Source, TempExpected);
        CopyRow(Source, SecondSource);
        // [WHEN] Another copy is made. [THEN] It gets the details.
        CopyRow(Source, CopyAttachment);
        AssertDetails(CopyAttachment, TempExpected);
        CopyAttachment.Delete(true);
        // [GIVEN] The details of the two differ.
        ChangeCaption(SecondSource, TempChanged, 'X349 changed');
        // [WHEN] Another copy is made. [THEN] The insert continues, and nothing is copied or changed.
        CopyRow(Source, CopyAttachment);
        AssertNoDetails(CopyAttachment.SystemId);
        AssertDetails(Source, TempExpected);
        AssertDetails(SecondSource, TempChanged);
    end;

    [Test]
    procedure Lookup_RefusesOtherFilesMissingSourceAndZeroID()
    var
        Customer: Record Customer;
        Source: Record "Document Attachment";
        Candidate: Record "Document Attachment";
        Meta: Record "Storage Attach. Meta ori";
        FoundMeta: Record "Storage Attach. Meta ori";
        TempExpected: Record "Storage Attach. Meta ori" temporary;
        Subscriber: Codeunit "Storage Attachment Subscr ori";
    begin
        Initialize();
        CreateCustomer(Customer);
        AttachCaptured(Customer.RecordId().GetRecord(), Source, TempExpected);
        Candidate := Source;
        Candidate.SystemId := CreateGuid();
        Assert.IsTrue(Subscriber.FindCaptureDetailsSource(Candidate, FoundMeta), 'The same ID, name and extension identify the source.');
        Assert.IsFalse(Subscriber.FindCaptureDetailsSource(Source, FoundMeta), 'An attachment is not a copy of itself.');
        Candidate."File Name" := 'X349 unrelated';
        Assert.IsFalse(Subscriber.FindCaptureDetailsSource(Candidate, FoundMeta), 'Another file name is not a copy.');
        Candidate."File Name" := Source."File Name";
        Candidate."File Extension" := 'pdf';
        Assert.IsFalse(Subscriber.FindCaptureDetailsSource(Candidate, FoundMeta), 'Another file extension is not a copy.');
        Candidate."File Extension" := Source."File Extension";
        // Details that were never backfilled have ID 0, and ID 0 never matches.
        Meta.Get(Source.SystemId);
        Meta."Attachment ID" := 0;
        Meta.Modify();
        Candidate.ID := 0;
        Assert.IsFalse(Subscriber.FindCaptureDetailsSource(Candidate, FoundMeta), 'ID 0 never matches.');
        // Details whose own attachment is gone are not a source.
        Candidate.ID := Source.ID;
        Meta.Delete();
        Meta."Attachment System Id" := CreateGuid();
        Meta."Attachment ID" := Source.ID;
        Clear(Meta.SystemId);
        Meta.Insert();
        Assert.IsFalse(Subscriber.FindCaptureDetailsSource(Candidate, FoundMeta), 'Details without an attachment are not a source.');
    end;

    [Test]
    procedure Upgrade_FillsIDAndAddsNoDetailsToOlderCopies()
    var
        Customer: Record Customer;
        Source: Record "Document Attachment";
        OlderCopy: Record "Document Attachment";
        NewCopy: Record "Document Attachment";
        Meta: Record "Storage Attach. Meta ori";
        Orphan: Record "Storage Attach. Meta ori";
        TempExpected: Record "Storage Attach. Meta ori" temporary;
        StorageUpgrade: Codeunit "Storage Link Upgrade ori";
    begin
        // [GIVEN] Details stored before the ID existed, an older copy without details, and details without an attachment.
        Initialize();
        CreateCustomer(Customer);
        AttachCaptured(Customer.RecordId().GetRecord(), Source, TempExpected);
        Meta.Get(Source.SystemId);
        Assert.AreEqual(Source.ID, Meta."Attachment ID", 'New details get the attachment ID.');
        Meta."Attachment ID" := 0;
        Meta.Modify();
        CopyRow(Source, OlderCopy);
        AssertNoDetails(OlderCopy.SystemId);
        Orphan."Attachment System Id" := CreateGuid();
        Orphan.Insert();
        // [WHEN] The company is upgraded, twice.
        StorageUpgrade.RunCompanyUpgrade();
        StorageUpgrade.RunCompanyUpgrade();
        // [THEN] The ID is filled, the older copy stays without details, and the orphan keeps 0.
        Meta.Get(Source.SystemId);
        Assert.AreEqual(Source.ID, Meta."Attachment ID", 'The upgrade fills the attachment ID.');
        AssertDetails(Source, TempExpected);
        AssertNoDetails(OlderCopy.SystemId);
        Orphan.Get(Orphan."Attachment System Id");
        Assert.AreEqual(0, Orphan."Attachment ID", 'Details without an attachment keep ID 0.');
        // [THEN] A copy made after the upgrade gets the details.
        CopyRow(Source, NewCopy);
        AssertDetails(NewCopy, TempExpected);
    end;

    [Test]
    procedure CreateForRecord_FromAttachmentIsNotACopy()
    var
        Customer: Record Customer;
        Source: Record "Document Attachment";
        NewAttachment: Record "Document Attachment";
        Meta: Record "Storage Attach. Meta ori";
        TempExpected: Record "Storage Attach. Meta ori" temporary;
        Request: JsonObject;
    begin
        // [GIVEN] A captured attachment.
        Initialize();
        CreateCustomer(Customer);
        AttachCaptured(Customer.RecordId().GetRecord(), Source, TempExpected);
        // [WHEN] A message type creates a new attachment from it without capture details. [THEN] It has none.
        Request.Add('sourceTarget', 'DocumentAttachment');
        Request.Add('sourceSystemId', Format(Source.SystemId, 0, 4));
        CreateForRecord(Customer.RecordId().GetRecord(), Request, NewAttachment);
        AssertNoDetails(NewAttachment.SystemId);
        // [WHEN] The request sends a caption only. [THEN] Only the caption is stored.
        Request.Add('caption', 'X349 own');
        CreateForRecord(Customer.RecordId().GetRecord(), Request, NewAttachment);
        Meta.Get(NewAttachment.SystemId);
        Assert.AreEqual('X349 own', Meta.Caption, 'The caption of the request is stored.');
        Assert.AreEqual(0, Meta.Kind.AsInteger(), 'The kind of the source is not copied.');
        Assert.AreEqual(0DT, Meta."Captured At", 'The capture time of the source is not copied.');
    end;

    [Test]
    procedure PostAndDelete_WithoutStorageRights()
    var
        Header: Record "Purchase Header";
        Customer: Record Customer;
        Attachment: Record "Document Attachment";
        Source: Record "Document Attachment";
        CopyAttachment: Record "Document Attachment";
        Meta: Record "Storage Attach. Meta ori";
        TempExpected: Record "Storage Attach. Meta ori" temporary;
        TempCustomerExpected: Record "Storage Attach. Meta ori" temporary;
        LowerPermissions: Codeunit "Library - Lower Permissions";
        PostedNo: Code[20];
        InvoiceAttachmentId: Guid;
    begin
        // [GIVEN] Captured attachments, and a user with full Business Central rights but no Bifrost storage rights.
        Initialize();
        LibraryPurchase.CreatePurchaseInvoice(Header);
        AttachCaptured(Header.RecordId().GetRecord(), Attachment, TempExpected);
        InvoiceAttachmentId := Attachment.SystemId;
        CreateCustomer(Customer);
        AttachCaptured(Customer.RecordId().GetRecord(), Source, TempCustomerExpected);
        CreateCopyCustomer();
        Commit();
        LowerPermissions.StartLoggingNAVPermissions();
        LowerPermissions.SetExactPermissionSet('D365 BUS FULL ACCESS');
        LowerPermissions.AddPermissionSet('Att349 Native ori');
        Assert.IsTrue(LowerPermissions.HasChangedPermissions(), 'The permissions of the user are active.');
        Assert.IsFalse(Meta.ReadPermission(), 'The user cannot read capture details directly.');
        Assert.IsFalse(Meta.WritePermission(), 'The user cannot create capture details directly.');
        // [WHEN] The user posts, and copies and deletes attachments outside posting.
        PostedNo := LibraryPurchase.PostPurchaseDocument(Header, true, true);
        CopyRow(Source, CopyAttachment);
        Source.Delete(true);
        // [THEN] Reading the details directly is still refused.
        asserterror Meta.Get(CopyAttachment.SystemId);
        LowerPermissions.StopLoggingNAVPermissions();
        // [THEN] The posted invoice has the details, and the invoice attachment left none.
        FindAttachment(Database::"Purch. Inv. Header", PostedNo, Attachment);
        AssertDetails(Attachment, TempExpected);
        AssertNoDetails(InvoiceAttachmentId);
    end;

    [Test]
    procedure CopyAndDelete_OutsidePosting_WithoutStorageRights()
    var
        Customer: Record Customer;
        Source: Record "Document Attachment";
        CopyAttachment: Record "Document Attachment";
        SecondCopy: Record "Document Attachment";
        Meta: Record "Storage Attach. Meta ori";
        TempExpected: Record "Storage Attach. Meta ori" temporary;
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        // [GIVEN] A captured attachment, and a user without Bifrost storage rights.
        Initialize();
        CreateCustomer(Customer);
        AttachCaptured(Customer.RecordId().GetRecord(), Source, TempExpected);
        CreateCopyCustomer();
        Commit();
        LowerPermissions.StartLoggingNAVPermissions();
        LowerPermissions.SetExactPermissionSet('D365 BUS FULL ACCESS');
        LowerPermissions.AddPermissionSet('Att349 Native ori');
        Assert.IsFalse(Meta.WritePermission(), 'The user cannot create capture details directly.');
        // [WHEN] The user copies the attachment, deletes the first one, and copies and deletes again.
        CopyRow(Source, CopyAttachment);
        Source.Delete(true);
        SecondCopy := CopyAttachment;
        Clear(SecondCopy.SystemId);
        SecondCopy."No." := Customer."No.";
        SecondCopy.Insert(true);
        CopyAttachment.Delete(true);
        LowerPermissions.StopLoggingNAVPermissions();
        // [THEN] The details followed the remaining copy only.
        AssertNoDetails(Source.SystemId);
        AssertNoDetails(CopyAttachment.SystemId);
        AssertDetails(SecondCopy, TempExpected);
    end;

    local procedure PurchasePosting(CreditMemo: Boolean; Order: Boolean; OnLine: Boolean; Offloaded: Boolean)
    var
        Header: Record "Purchase Header";
        Line: Record "Purchase Line";
        Receipt: Record "Purch. Rcpt. Header";
        Attachment: Record "Document Attachment";
        TempExpected: Record "Storage Attach. Meta ori" temporary;
        SourceId: Guid;
        SourceNo: Code[20];
        PostedNo: Code[20];
        TargetTable: Integer;
    begin
        // [GIVEN] A purchase document with a captured attachment on the header or on a line.
        Initialize();
        TargetTable := Database::"Purch. Inv. Header";
        if CreditMemo then begin
            LibraryPurchase.CreatePurchaseCreditMemo(Header);
            TargetTable := Database::"Purch. Cr. Memo Hdr.";
        end else
            if Order then
                LibraryPurchase.CreatePurchaseOrder(Header)
            else
                LibraryPurchase.CreatePurchaseInvoice(Header);
        SourceNo := Header."No.";
        if OnLine then begin
            Line.SetRange("Document Type", Header."Document Type");
            Line.SetRange("Document No.", Header."No.");
            Line.FindFirst();
            TargetTable := Database::"Purch. Inv. Line";
            AttachCaptured(Line.RecordId().GetRecord(), Attachment, TempExpected);
        end else
            AttachCaptured(Header.RecordId().GetRecord(), Attachment, TempExpected);
        if Offloaded then
            Offload(Attachment);
        AssertDetails(Attachment, TempExpected);
        if not OnLine then
            AssertListing(Attachment, TempExpected);
        SourceId := Attachment.SystemId;
        // [WHEN] The document is posted.
        PostedNo := LibraryPurchase.PostPurchaseDocument(Header, true, true);
        // [THEN] The posted attachment has the same details, and those of the first attachment are deleted with it.
        FindAttachment(TargetTable, PostedNo, Attachment);
        AssertDetails(Attachment, TempExpected);
        if not OnLine then
            AssertListing(Attachment, TempExpected);
        AssertContent(Attachment);
        Attachment.CalcFields("Offloaded ori");
        Assert.AreEqual(Offloaded, Attachment."Offloaded ori", 'The copy is stored like the first attachment.');
        AssertNoDetails(SourceId);
        if Order then begin
            Receipt.SetRange("Order No.", SourceNo);
            Receipt.FindFirst();
            FindAttachment(Database::"Purch. Rcpt. Header", Receipt."No.", Attachment);
            AssertDetails(Attachment, TempExpected);
        end;
    end;

    local procedure SalesPosting(CreditMemo: Boolean)
    var
        Header: Record "Sales Header";
        Attachment: Record "Document Attachment";
        TempExpected: Record "Storage Attach. Meta ori" temporary;
        SourceId: Guid;
        PostedNo: Code[20];
        TargetTable: Integer;
    begin
        // [GIVEN] A sales document with a captured attachment.
        Initialize();
        TargetTable := Database::Microsoft.Sales.History."Sales Invoice Header";
        if CreditMemo then begin
            LibrarySales.CreateSalesCreditMemo(Header);
            TargetTable := Database::Microsoft.Sales.History."Sales Cr.Memo Header";
        end else
            LibrarySales.CreateSalesInvoice(Header);
        AttachCaptured(Header.RecordId().GetRecord(), Attachment, TempExpected);
        SourceId := Attachment.SystemId;
        // [WHEN] The document is posted.
        PostedNo := LibrarySales.PostSalesDocument(Header, true, true);
        // [THEN] The posted attachment has the same details.
        FindAttachment(TargetTable, PostedNo, Attachment);
        AssertDetails(Attachment, TempExpected);
        AssertListing(Attachment, TempExpected);
        AssertNoDetails(SourceId);
    end;

    local procedure SalesConversion(ToInvoice: Boolean; Blanket: Boolean; OnLine: Boolean)
    var
        Header: Record "Sales Header";
        NewHeader: Record "Sales Header";
        Line: Record "Sales Line";
        Attachment: Record "Document Attachment";
        Source: Record "Document Attachment";
        TempExpected: Record "Storage Attach. Meta ori" temporary;
        QuoteToOrder: Codeunit "Sales-Quote to Order";
        QuoteToInvoice: Codeunit "Sales-Quote to Invoice";
        BlanketToOrder: Codeunit "Blanket Sales Order to Order";
        TargetTable: Integer;
    begin
        // [GIVEN] A sales quote or blanket order with a captured attachment. BC 29 copies no header attachments of a sales blanket order.
        Initialize();
        if Blanket then begin
            LibrarySales.CreateSalesHeader(Header, Header."Document Type"::"Blanket Order", '');
            LibrarySales.CreateSalesLine(Line, Header, Line.Type::Item, LibraryInventory.CreateItemNo(), 1);
            Line.Validate("Unit Price", 1);
            Line.Modify(true);
        end else
            LibrarySales.CreateSalesQuoteForCustomerNo(Header, '');
        TargetTable := Database::"Sales Header";
        if OnLine then begin
            Line.SetRange("Document Type", Header."Document Type");
            Line.SetRange("Document No.", Header."No.");
            Line.FindFirst();
            TargetTable := Database::"Sales Line";
            AttachCaptured(Line.RecordId().GetRecord(), Source, TempExpected);
        end else
            AttachCaptured(Header.RecordId().GetRecord(), Source, TempExpected);
        // [WHEN] An order or invoice is made from it.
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
        // [THEN] The copy has the same details. The blanket order keeps its own, the quote is deleted with its own.
        Attachment.Reset();
        Attachment.SetRange("Document Type", Attachment."Document Type"::Order);
        if ToInvoice then
            Attachment.SetRange("Document Type", Attachment."Document Type"::Invoice);
        FindAttachmentInFilter(TargetTable, NewHeader."No.", Attachment);
        AssertDetails(Attachment, TempExpected);
        if not OnLine then
            AssertListing(Attachment, TempExpected);
        if Blanket then
            AssertDetails(Source, TempExpected)
        else
            AssertNoDetails(Source.SystemId);
    end;

    local procedure PurchaseConversion(Blanket: Boolean)
    var
        Header: Record "Purchase Header";
        NewHeader: Record "Purchase Header";
        Line: Record "Purchase Line";
        Attachment: Record "Document Attachment";
        Source: Record "Document Attachment";
        TempExpected: Record "Storage Attach. Meta ori" temporary;
        QuoteToOrder: Codeunit "Purch.-Quote to Order";
        BlanketToOrder: Codeunit "Blanket Purch. Order to Order";
    begin
        // [GIVEN] A purchase quote or blanket order with a captured attachment.
        Initialize();
        if Blanket then begin
            LibraryPurchase.CreatePurchHeader(Header, Header."Document Type"::"Blanket Order", '');
            LibraryPurchase.CreatePurchaseLine(Line, Header, Line.Type::Item, LibraryInventory.CreateItemNo(), 1);
            Line.Validate("Direct Unit Cost", 1);
            Line.Modify(true);
        end else
            LibraryPurchase.CreatePurchaseQuote(Header);
        AttachCaptured(Header.RecordId().GetRecord(), Source, TempExpected);
        // [WHEN] An order is made from it.
        if Blanket then begin
            BlanketToOrder.Run(Header);
            BlanketToOrder.GetPurchOrderHeader(NewHeader);
        end else begin
            QuoteToOrder.Run(Header);
            QuoteToOrder.GetPurchOrderHeader(NewHeader);
        end;
        // [THEN] The order has the same details.
        Attachment.Reset();
        Attachment.SetRange("Document Type", Attachment."Document Type"::Order);
        FindAttachmentInFilter(Database::"Purchase Header", NewHeader."No.", Attachment);
        AssertDetails(Attachment, TempExpected);
        AssertListing(Attachment, TempExpected);
        if not Blanket then begin
            AssertNoDetails(Source.SystemId);
            exit;
        end;
        // [WHEN] The copy is deleted first. [THEN] The details of the blanket order attachment stay.
        Attachment.Delete(true);
        AssertNoDetails(Attachment.SystemId);
        AssertDetails(Source, TempExpected);
    end;

    local procedure Initialize()
    var
        Setup: Record "Storage Setup ori";
        External: Codeunit "Storage External 282 ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        LowerPermissions.StopLoggingNAVPermissions();
        StorageCode := CopyStr('X349' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(StorageCode));
        LibraryERM.SetAllowPostingFromTo(0D, 0D);
        External.Configure(false, false);
        Setup.Init();
        Setup.Code := StorageCode;
        Setup.Enabled := true;
        Setup."Storage Type" := Setup."Storage Type"::"External 282";
        Setup.Insert(true);
    end;

    local procedure CreateCustomer(var Customer: Record Customer)
    begin
        Customer.Init();
        Customer."No." := CopyStr('X349' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, MaxStrLen(Customer."No."));
        Customer.Insert(true);
    end;

    local procedure CreateCopyCustomer()
    var
        Customer: Record Customer;
    begin
        if Customer.Get('X349COPY') then
            exit;
        Customer.Init();
        Customer."No." := 'X349COPY';
        Customer.Insert(true);
    end;

    /// <summary>Attaches a file with all capture details. The sender is another user than the one who posts.</summary>
    local procedure AttachCaptured(HostRef: RecordRef; var Attachment: Record "Document Attachment"; var TempExpected: Record "Storage Attach. Meta ori" temporary)
    var
        Meta: Record "Storage Attach. Meta ori";
        Request: JsonObject;
    begin
        AddContent(Request);
        Request.Add('kind', 'document');
        Request.Add('capturedAt', CapturedAtTok);
        Request.Add('caption', CaptionTok);
        CreateForRecord(HostRef, Request, Attachment);
        Meta.Get(Attachment.SystemId);
        Meta."Captured By" := CreateGuid();
        Meta.Modify();
        Assert.AreEqual(Meta.Kind::Document, Meta.Kind, 'The fixture has a kind.');
        Assert.AreNotEqual(0DT, Meta."Captured At", 'The fixture has a capture time.');
        Assert.AreEqual(StrLen(ContentTok), Meta."Size Bytes", 'The fixture has a size.');
        TempExpected := Meta;
        TempExpected.Insert();
    end;

    local procedure AttachPlain(HostRef: RecordRef; var Attachment: Record "Document Attachment")
    var
        Request: JsonObject;
    begin
        AddContent(Request);
        CreateForRecord(HostRef, Request, Attachment);
    end;

    local procedure AddContent(var Request: JsonObject)
    var
        Base64Convert: Codeunit System.Text."Base64 Convert";
    begin
        Request.Add('fileName', FileNameTok);
        Request.Add('contentBase64', Base64Convert.ToBase64(ContentTok));
    end;

    local procedure CreateForRecord(HostRef: RecordRef; Request: JsonObject; var Attachment: Record "Document Attachment")
    var
        TempArgument: Record "Message Argument ori" temporary;
        Result: JsonObject;
        ValueToken: JsonToken;
    begin
        HostRef.Find('=');
        if not Request.Contains('tableId') then begin
            Request.Add('tableId', HostRef.Number());
            Request.Add('recordSystemId', Format(HostRef.Field(HostRef.SystemIdNo()).Value, 0, 4));
        end;
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(Request);
        Assert.IsTrue(AttachmentMgt.CreateForRecord(TempArgument, Result), 'CreateForRecord succeeds.');
        Result.Get('systemId', ValueToken);
        Attachment.GetBySystemId(ValueToken.AsValue().AsText());
    end;

    local procedure ChangeCaption(Attachment: Record "Document Attachment"; var TempExpected: Record "Storage Attach. Meta ori" temporary; NewCaption: Text[250])
    var
        Meta: Record "Storage Attach. Meta ori";
    begin
        Meta.Get(Attachment.SystemId);
        Meta.Caption := NewCaption;
        Meta.Modify();
        TempExpected.DeleteAll();
        TempExpected := Meta;
        TempExpected.Insert();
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

    /// <summary>Copies the row the way Business Central does: all fields, the ID included, on another record.</summary>
    local procedure CopyRow(Source: Record "Document Attachment"; var CopyAttachment: Record "Document Attachment")
    var
        CopyNo: Integer;
    begin
        CreateCopyCustomer();
        CopyAttachment.Reset();
        CopyAttachment := Source;
        Clear(CopyAttachment.SystemId);
        CopyAttachment."No." := 'X349COPY';
        while CopyAttachment.Find('=') do begin
            CopyNo += 1;
            CopyAttachment := Source;
            CopyAttachment."Line No." := CopyNo;
            CopyAttachment."No." := 'X349COPY';
        end;
        Clear(CopyAttachment.SystemId);
        CopyAttachment.Insert(true);
    end;

    local procedure FindAttachment(TableId: Integer; DocumentNo: Code[20]; var Attachment: Record "Document Attachment")
    begin
        Attachment.Reset();
        FindAttachmentInFilter(TableId, DocumentNo, Attachment);
    end;

    /// <summary>A quote or blanket order can have the same number as the new order, so the caller filters on the document type.</summary>
    local procedure FindAttachmentInFilter(TableId: Integer; DocumentNo: Code[20]; var Attachment: Record "Document Attachment")
    begin
        Attachment.SetRange("Table ID", TableId);
        Attachment.SetRange("No.", DocumentNo);
        Assert.AreEqual(1, Attachment.Count(), 'Business Central makes one copy of the attachment.');
        Attachment.FindFirst();
    end;

    local procedure AssertDetails(Attachment: Record "Document Attachment"; var TempExpected: Record "Storage Attach. Meta ori" temporary)
    var
        Meta: Record "Storage Attach. Meta ori";
    begin
        Assert.IsTrue(Meta.Get(Attachment.SystemId), 'The attachment must have capture details.');
        Assert.AreEqual(TempExpected.Kind, Meta.Kind, 'The kind is unchanged.');
        Assert.AreEqual(TempExpected.Caption, Meta.Caption, 'The caption is unchanged.');
        Assert.AreEqual(TempExpected."Captured At", Meta."Captured At", 'The capture time is unchanged.');
        Assert.AreEqual(TempExpected."Captured By", Meta."Captured By", 'The sender is unchanged.');
        Assert.AreEqual(TempExpected."Size Bytes", Meta."Size Bytes", 'The size is unchanged.');
    end;

    local procedure AssertNoDetails(AttachmentSystemId: Guid)
    var
        Meta: Record "Storage Attach. Meta ori";
    begin
        Assert.IsFalse(Meta.Get(AttachmentSystemId), 'The attachment must not have capture details.');
    end;

    /// <summary>Storage.Attachment.ListForRecord answers the expected details; an empty TempExpected means none.</summary>
    local procedure AssertListing(Attachment: Record "Document Attachment"; var TempExpected: Record "Storage Attach. Meta ori" temporary)
    var
        TempArgument: Record "Message Argument ori" temporary;
        DocumentAttachmentMgmt: Codeunit "Document Attachment Mgmt";
        HostRef: RecordRef;
        Request: JsonObject;
        Result: JsonObject;
        Row: JsonObject;
        RowsToken: JsonToken;
        RowToken: JsonToken;
    begin
        Assert.IsTrue(DocumentAttachmentMgmt.GetRefTable(HostRef, Attachment), 'The attachment has a host record.');
        Request.Add('tableId', Attachment."Table ID");
        Request.Add('recordSystemId', Format(HostRef.Field(HostRef.SystemIdNo()).Value, 0, 4));
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(Request);
        Assert.IsTrue(AttachmentMgt.ListForRecord(TempArgument, Result), 'ListForRecord succeeds.');
        Result.Get('attachments', RowsToken);
        Assert.AreEqual(1, RowsToken.AsArray().Count(), 'The record has one attachment.');
        RowsToken.AsArray().Get(0, RowToken);
        Row := RowToken.AsObject();
        Assert.AreEqual(Format(Attachment.SystemId, 0, 4), ValueOf(Row, 'systemId').AsText(), 'The attachment is listed.');
        Assert.AreEqual(StrLen(ContentTok), ValueOf(Row, 'sizeBytes').AsInteger(), 'sizeBytes is unchanged.');
        if TempExpected.IsEmpty() then begin
            Assert.AreEqual('', ValueOf(Row, 'kind').AsText(), 'kind is empty.');
            Assert.AreEqual('', ValueOf(Row, 'caption').AsText(), 'caption is empty.');
            Assert.IsTrue(ValueOf(Row, 'capturedAt').IsNull(), 'capturedAt is null.');
            exit;
        end;
        Assert.AreEqual('document', LowerCase(ValueOf(Row, 'kind').AsText()), 'kind is unchanged.');
        Assert.AreEqual(TempExpected.Caption, ValueOf(Row, 'caption').AsText(), 'caption is unchanged.');
        Assert.AreEqual(Format(TempExpected."Captured At", 0, 9), ValueOf(Row, 'capturedAt').AsText(), 'capturedAt is unchanged.');
        Assert.AreEqual(Format(TempExpected."Captured By", 0, 4), ValueOf(Row, 'capturedById').AsText(), 'capturedById is unchanged.');
    end;

    local procedure ValueOf(Row: JsonObject; KeyName: Text): JsonValue
    var
        ValueToken: JsonToken;
    begin
        Assert.IsTrue(Row.Get(KeyName, ValueToken), 'The row has the key ' + KeyName + '.');
        exit(ValueToken.AsValue());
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
        Assert.AreEqual(ContentTok, Content, 'The attachment retains its content.');
    end;
}
