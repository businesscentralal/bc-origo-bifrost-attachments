namespace Origo.Bifrost.Attachments.Test;

using Microsoft.EServices.EDocument;
using Microsoft.Foundation.Attachment;
using Microsoft.Sales.Customer;
using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.TestLibraries.Utilities;

/// <summary>Issue 346: external linked moves survive listener and caller failures.</summary>
codeunit 96230 "Storage Move 346 Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Fixture: Codeunit "DataExch Fixture ori";
        Assert: Codeunit "Library Assert";
        Listener: Codeunit "Storage Event Listener301 ori";
        MockState: Codeunit "Storage Mock State";
        Response: JsonObject;
        AttachmentId: Guid;
        AttachmentTable: Integer;
        SourcePath: Text;
        TargetPath: Text;
        CallerFailedErr: Label 'X346 caller failed after move.', Locked = true;

    /// <summary>AC1/2: a failed listener cannot restore the old incoming attachment link.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC01_AC02_LinkedListenerFailure()
    begin
        // #346 AC1/2 | Time: none | Risk: external files do not roll back with links.
        Initialize(true, false);
        BindFailingListener();
        asserterror MoveAndFail(false);
        AssertPath(TargetPath);
        Assert.ExpectedError(CallerFailedErr);
        AssertEventError();
        Listener.AssertFailures(1);
        Cleanup();
    end;

    /// <summary>AC2: native Document Attachment storage fields also survive a listener failure.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC02_NativeAttachmentListenerFailure()
    var
        Attachment: RecordRef;
        PathField: FieldRef;
    begin
        // #346 AC2 | Time: none | Risk: native and Bifrost paths must stay together.
        Initialize(true, true);
        BindFailingListener();
        asserterror MoveAndFail(false);
        AssertPath(TargetPath);
        Attachment.Open(Database::"Document Attachment");
        Assert.IsTrue(Attachment.GetBySystemId(AttachmentId), 'Native attachment remains.');
        Assert.IsTrue(Attachment.FieldExist(8752), 'Native external file path is installed.');
        PathField := Attachment.Field(8752);
        Assert.AreEqual('X346:' + TargetPath, Format(PathField.Value), 'Native path follows the moved file.');
        Attachment.Close();
        AssertEventError();
        Listener.AssertFailures(1);
        Cleanup();
    end;

    /// <summary>AC2: Omit Commit still commits linked moves, including earlier caller writes.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC02_OmitCommitCallerFailure()
    var
        Setup: Record "Storage Setup ori";
    begin
        // #346 clarification 1/3 | Time: none | Risk: Omit Commit cannot undo a final external move.
        Initialize(true, false);
        Setup.Get('X346');
        Setup.Description := 'X346 earlier caller write';
        Setup.Modify();
        asserterror MoveAndFail(true);
        Assert.ExpectedError(CallerFailedErr);
        AssertPath(TargetPath);
        Setup.Get('X346');
        Assert.AreEqual('X346 earlier caller write', Setup.Description, 'The commit saves earlier caller work too.');
        Cleanup();
    end;

    /// <summary>AC2: an unlinked move never commits an earlier caller write.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC02_UnlinkedCallerRollback()
    var
        Setup: Record "Storage Setup ori";
    begin
        // #346 clarification 3 | Time: none | Risk: unlinked moves must retain caller rollback ownership.
        Initialize(false, false);
        Setup.Get('X346');
        Setup.Description := 'X346 rolled back';
        Setup.Modify();
        asserterror MoveAndFail(true);
        Assert.ExpectedError(CallerFailedErr);
        Setup.Get('X346');
        Assert.AreEqual('', Setup.Description, 'An unlinked move makes no commit.');
        Assert.IsTrue(MockState.HasFile(TargetPath), 'External move remains outside the database transaction.');
        Cleanup();
    end;

    /// <summary>AC2: unlinked moves return the isolated listener error too.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC02_UnlinkedIsolatedListener()
    begin
        // #346 clarification 2 | Time: none | Risk: an unlinked move has the same isolated response contract.
        Initialize(false, false);
        BindFailingListener();
        Response := Move(false);
        AssertEventError();
        Listener.AssertFailures(1);
        Assert.IsTrue(MockState.HasFile(TargetPath), 'Unlinked file moved.');
        Cleanup();
    end;

    /// <summary>AC2: Ignore keeps the documented limit: listener error and rolled-back links.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC02_CommitIgnoreLimit()
    begin
        // #346 clarification 1 | Time: none | Risk: Ignore prevents isolation after the external move.
        Initialize(true, false);
        BindFailingListener();
        asserterror MoveIgnoringCommit();
        AssertPath(SourcePath);
        Listener.AssertFailures(1);
        Assert.IsTrue(MockState.HasFile(TargetPath), 'Ignore cannot roll back the external move.');
        Cleanup();
    end;

    /// <summary>AC2: Error rejects the commit after the external move, before reporting.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC02_CommitErrorLimit()
    begin
        // #346 clarification 1 | Time: none | Risk: Error disallows the required post-move commit.
        Initialize(true, false);
        UnbindSubscription(Listener);
        BindSubscription(Listener);
        asserterror MoveForbiddingCommit();
        AssertPath(SourcePath);
        Listener.AssertFileCount(0);
        Assert.IsTrue(MockState.HasFile(TargetPath), 'The connector completed before CommitBehavior rejected commit.');
        Cleanup();
    end;

    /// <summary>AC3: failure before copying preserves source and links without committing caller writes.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC03_FailureBeforeCopy()
    begin
        CheckConnectorFailure(false);
    end;

    /// <summary>AC3: failure after copying preserves source and links; an extra target is permitted.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC03_FailureAfterCopy()
    begin
        CheckConnectorFailure(true);
    end;

    /// <summary>AC2: the advertised attachment/API roles can complete a linked move without listener errors.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AC02_RestrictedSuccessfulMove()
    var
        Customer: Record Customer;
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Data: JsonObject;
    begin
        // #346 AC2 | Time: none | Risk: protective commit must work with the actual feature roles.
        Initialize(true, false);
        LowerPermissions.StartLoggingNAVPermissions();
        LowerPermissions.SetExactPermissionSet('Storage Iface ori');
        LowerPermissions.AddPermissionSet('Att301 Test ori');
        Assert.IsTrue(LowerPermissions.HasChangedPermissions(), 'Restricted permissions are enforced.');
        Assert.IsFalse(Customer.WritePermission(), 'The move actor cannot write customer records.');
        Response := Move(false);
        LowerPermissions.StopLoggingNAVPermissions();
        AssertPath(TargetPath);
        Assert.AreEqual('Success', Fixture.ReadText(Response, 'status'), 'Restricted linked move succeeds.');
        Data := Fixture.Data(Response);
        Assert.IsFalse(Data.Contains('eventError'), 'Successful reporting omits eventError.');
        Assert.IsFalse(MockState.HasFile(SourcePath), 'Successful move removes source.');
        Assert.IsTrue(MockState.HasFile(TargetPath), 'Successful move retains target.');
        Cleanup();
    end;

    local procedure CheckConnectorFailure(AfterCopy: Boolean)
    var
        Setup: Record "Storage Setup ori";
    begin
        // #346 AC3 | Time: none | Risk: no commit may follow a connector error.
        Initialize(true, false);
        Setup.Get('X346');
        Setup.Description := 'X346 rolled back';
        Setup.Modify();
        if AfterCopy then
            MockState.FailMoveAfterCopy()
        else
            MockState.FailNextWrite();
        asserterror Move(true);
        AssertPath(SourcePath);
        Assert.IsTrue(MockState.HasFile(SourcePath), 'Failed move retains source bytes.');
        Assert.AreEqual(AfterCopy, MockState.HasFile(TargetPath), 'Only failure after copy may leave a target.');
        Setup.Get('X346');
        Assert.AreEqual('', Setup.Description, 'A failed connector never reaches the commit.');
        Cleanup();
    end;

    local procedure MoveAndFail(OmitCommit: Boolean)
    begin
        Response := Move(OmitCommit);
        Error(CallerFailedErr);
    end;

    [CommitBehavior(CommitBehavior::Ignore)]
    local procedure MoveIgnoringCommit()
    begin
        Response := Move(true);
    end;

    [CommitBehavior(CommitBehavior::Error)]
    local procedure MoveForbiddingCommit()
    begin
        Response := Move(true);
    end;

    local procedure Move(OmitCommit: Boolean): JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        Confirmation: Codeunit "Storage Test Confirmation ori";
        Request: JsonObject;
    begin
        Request.Add('storageCode', 'X346');
        Request.Add('sourcePath', SourcePath);
        Request.Add('targetPath', TargetPath);
        exit(Confirmation.Dispatch(Dispatcher, "Message Type ori"::"Storage.File.Move", Request, 0, not OmitCommit));
    end;

    local procedure Initialize(Linked: Boolean; Native: Boolean)
    var
        Setup: Record "Storage Setup ori";
        Customer: Record Customer;
        Request: JsonObject;
        Result: JsonObject;
    begin
        Cleanup();
        SourcePath := 'X346/source.txt';
        TargetPath := 'X346/target.txt';
        Setup.Code := 'X346';
        Setup."Storage Type" := Setup."Storage Type"::"Test Mock";
        Setup.Enabled := true;
        Setup.Insert();
        MockState.PutFile(SourcePath, Fixture.Encode('X346 content'));
        Clear(AttachmentId);
        if Linked then begin
            Request.Add('storageCode', Setup.Code);
            Request.Add('path', SourcePath);
            Request.Add('fileName', 'X346.txt');
            if Native then begin
                Customer."No." := 'X346';
                Customer.Insert();
                Request.Add('tableId', Database::Customer);
                Request.Add('recordSystemId', Format(Customer.SystemId, 0, 4));
                Result := Fixture.Dispatch("Message Type ori"::"Storage.Attachment.CreateForRecord", Request);
                AttachmentTable := Database::"Document Attachment";
            end else begin
                Result := Fixture.Dispatch("Message Type ori"::"Storage.Attachment.CreateLinked", Request);
                AttachmentTable := Database::"Incoming Document Attachment";
            end;
            Assert.AreEqual('Success', Fixture.ReadText(Result, 'status'), 'Linked fixture created.');
            Result := Fixture.Data(Result);
            Evaluate(AttachmentId, Fixture.ReadText(Result, 'systemId'));
        end;
        Listener.Reset();
        Clear(Response);
        Commit();
    end;

    local procedure BindFailingListener()
    begin
        Listener.SetFailure();
        UnbindSubscription(Listener);
        BindSubscription(Listener);
    end;

    local procedure AssertPath(Expected: Text)
    var
        Link: Record "Storage Attachment Link ori";
    begin
        Link.Get(AttachmentTable, AttachmentId);
        Assert.AreEqual(Expected, Link."Storage Path", 'Attachment link must match the completed external move.');
    end;

    local procedure AssertEventError()
    var
        Data: JsonObject;
    begin
        Assert.AreEqual('Success', Fixture.ReadText(Response, 'status'), 'The completed move returns success.');
        Data := Fixture.Data(Response);
        Assert.AreNotEqual('', Fixture.ReadText(Data, 'eventError'), 'Failed isolated listener always returns eventError.');
        Assert.IsFalse(MockState.HasFile(SourcePath), 'Source no longer exists.');
        Assert.IsTrue(MockState.HasFile(TargetPath), 'Target contains the moved file.');
    end;

    local procedure Cleanup()
    var
        Customer: Record Customer;
    begin
        UnbindSubscription(Listener);
        Fixture.CleanupStorage('X346');
        if Customer.Get('X346') then
            Customer.Delete();
        MockState.Reset();
        Commit();
    end;
}
