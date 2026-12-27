namespace Origo.Bifrost.Attachments.Test;

using Origo.Bifrost;
using Origo.Bifrost.Attachments;
using System.IO;

/// <summary>Issue 122: import storage references (refused when unknown since #24) and safe directory refusals.</summary>
codeunit 96228 "Storage Refusal122 Tests ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    var
        LibraryAssert: Codeunit System.TestLibraries.Utilities."Library Assert";

    /// <summary>AC01: since #24 Import.Run reads the stored file, so an unknown storageCode is refused and no entry is created.</summary>
    [Test]
    procedure Scenario_AC01_UnknownReferences_RefusedWithoutEntry1033()
    begin
        AssertUnknownStorageRefused(1033, 'storage connection');
    end;

    /// <summary>The unknown-storage refusal is localized on the queue path.</summary>
    [Test]
    procedure Scenario_AC01_UnknownReferences_RefusedWithoutEntry1039()
    begin
        AssertUnknownStorageRefused(1039, 'geymslutenging');
    end;

    /// <summary>The import contract names its two sources and promises the stored file stays unchanged (#24).</summary>
    [Test]
    procedure Scenario_AC01_Contract_ExplainsUnvalidatedReferences()
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
        Parameters: JsonArray;
        ParametersText: Text;
    begin
        // [GIVEN] The import operation, which reads the file since #24.
        // [WHEN] Its public parameters are described.
        Parameters := ContractParts.GetParameters('DataExchange.Import.Run');
        Parameters.WriteTo(ParametersText);
        // [THEN] All three sources are explained and the stored file is promised to stay unchanged.
        LibraryAssert.IsTrue(ParametersText.Contains('Required with path; omit for contentBase64 or stagingId'), 'Explain the storage source.');
        LibraryAssert.IsTrue(ParametersText.Contains('stays unchanged'), 'Promise the stored file is only read.');
        LibraryAssert.IsTrue(ParametersText.Contains('Foundation Blob Staging id'), 'Explain the staging source.');
        LibraryAssert.IsTrue(ParametersText.Contains('at most 1 MB'), 'Explain the inline limit.');
    end;

    /// <summary>A file prevents deleting its parent, with a typed refusal and unchanged content.</summary>
    [Test]
    procedure Scenario_AC02_FileChild_RefusesAndPreservesContent()
    var
        StorageSetup: Record "Storage Setup ori";
        MockState: Codeunit "Storage Mock State";
    begin
        // [GIVEN] An isolated connector containing a directory and a file.
        Initialize(StorageSetup);
        MockState.AddDirectory('X122');
        MockState.PutFile('X122/Xfile.txt', 'WE==');
        // [WHEN] The real directory operation is attempted in English and in Icelandic.
        // [THEN] The named precondition refusal preserves both directory and content.
        AssertDirectoryNotEmptyRefused(StorageSetup, 'X122');
        LibraryAssert.IsTrue(MockState.HasDirectory('X122'), 'Refusal must preserve the parent.');
        LibraryAssert.AreEqual('WE==', MockState.GetFileContent('X122/Xfile.txt'), 'Refusal must preserve the file bytes.');
    end;

    /// <summary>A subdirectory prevents deleting its parent even when no files exist.</summary>
    [Test]
    procedure Scenario_AC02_DirectoryChild_RefusesAndPreservesTree()
    var
        StorageSetup: Record "Storage Setup ori";
        MockState: Codeunit "Storage Mock State";
    begin
        // [GIVEN] A directory with an empty subdirectory.
        Initialize(StorageSetup);
        MockState.AddDirectory('X122');
        MockState.AddDirectory('X122/Xchild');
        // [WHEN] The parent is deleted in English and in Icelandic.
        // [THEN] An empty child directory still makes the parent non-empty.
        AssertDirectoryNotEmptyRefused(StorageSetup, 'X122');
        LibraryAssert.IsTrue(MockState.HasDirectory('X122'), 'The parent must survive.');
        LibraryAssert.IsTrue(MockState.HasDirectory('X122/Xchild'), 'The child must survive.');
    end;

    /// <summary>The emptiness check uses the same configured base path as deletion.</summary>
    [Test]
    procedure Scenario_AC02_BasePath_RefusesNestedFile()
    var
        StorageSetup: Record "Storage Setup ori";
        MockState: Codeunit "Storage Mock State";
    begin
        // [GIVEN] Files below a configured base path, with an outer-slash request spelling.
        Initialize(StorageSetup);
        StorageSetup."Base Path" := 'Xbase';
        StorageSetup.Modify();
        MockState.AddDirectory('Xbase/X122');
        MockState.PutFile('Xbase/X122/Xfile.txt', 'WE==');
        // [WHEN] The relative directory is deleted in English and in Icelandic.
        // [THEN] Preflight and provider address the same directory.
        AssertDirectoryNotEmptyRefused(StorageSetup, '/X122/');
        LibraryAssert.IsTrue(MockState.HasFile('Xbase/X122/Xfile.txt'), 'The base-path file must survive.');
    end;

    /// <summary>An unrelated sibling does not prevent deleting an empty directory.</summary>
    [Test]
    procedure Scenario_AC02_EmptyDirectory_DeletesOnlyTarget()
    var
        StorageSetup: Record "Storage Setup ori";
        MockState: Codeunit "Storage Mock State";
        Response: JsonObject;
    begin
        // [GIVEN] An empty directory and a similarly named sibling containing a file.
        Initialize(StorageSetup);
        MockState.AddDirectory('X122');
        MockState.AddDirectory('X122other');
        MockState.PutFile('X122other/Xfile.txt', 'WE==');
        // [WHEN] Only the empty directory is deleted.
        Response := DeleteDirectory(StorageSetup, 'X122');
        // [THEN] The operation succeeds and preserves the sibling.
        LibraryAssert.AreEqual('Success', TextProperty(Response, 'status'), 'Empty directory delete must still succeed.');
        LibraryAssert.IsFalse(MockState.HasDirectory('X122'), 'The empty target must be deleted.');
        LibraryAssert.IsTrue(MockState.HasFile('X122other/Xfile.txt'), 'An unrelated sibling must survive.');
    end;

    /// <summary>The shared contract documents the exact error code returned by the operation.</summary>
    [Test]
    procedure Scenario_AC02_Contract_ListsNonEmptyPrecondition()
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
        Errors: JsonArray;
        ErrorsText: Text;
    begin
        // [GIVEN] The shipped directory delete contract.
        // [WHEN] Its errors chapter is described.
        Errors := ContractParts.GetErrors('Storage.Directory.Delete');
        Errors.WriteTo(ErrorsText);
        // [THEN] The specific precondition and recovery are discoverable.
        LibraryAssert.IsTrue(ErrorsText.Contains('PreconditionFailed'), 'Document the returned error code.');
        LibraryAssert.IsTrue(ErrorsText.Contains('The directory is not empty.'), 'Document the non-empty condition.');
        LibraryAssert.IsTrue(ErrorsText.Contains('subdirectories'), 'Explain how to resolve the precondition.');
    end;

    /// <summary>Every type that takes a storageCode documents the unknown and disabled connection refusals (#122, #125).</summary>
    [Test]
    procedure Scenario_Contract_ListsStorageCodeAndRootRefusals()
    var
        ContractParts: Codeunit "Storage Contract Parts ori";
        ErrorsText: Text;
        MessageType: Text;
        MessageTypes: List of [Text];
    begin
        // [GIVEN] The shipped contracts of the types that resolve a storage connection.
        MessageTypes.AddRange('Storage.File.Get', 'Storage.Directory.Delete', 'Storage.Attachment.Offload', 'Storage.Upload.Begin');
        foreach MessageType in MessageTypes do begin
            // [WHEN] Their errors chapter is described.
            ContractParts.GetErrors(MessageType).WriteTo(ErrorsText);
            // [THEN] The unknown code and the disabled connection are listed with their codes.
            LibraryAssert.IsTrue(ErrorsText.Contains('RecordNotFound'), MessageType + ': unknown storageCode.');
            LibraryAssert.IsTrue(ErrorsText.Contains('The storage connection is disabled.'), MessageType + ': disabled connection.');
        end;
        // [THEN] Only Directory.Delete lists the root refusal; Account.List lists no storageCode errors.
        ContractParts.GetErrors('Storage.Directory.Delete').WriteTo(ErrorsText);
        LibraryAssert.IsTrue(ErrorsText.Contains('The path names the connection root.'), 'Directory.Delete: root refusal.');
        ContractParts.GetErrors('Storage.Account.List').WriteTo(ErrorsText);
        LibraryAssert.IsFalse(ErrorsText.Contains('RecordNotFound'), 'Account.List takes no storageCode.');
    end;

    /// <summary>The non-empty refusal is localized without exposing native connector text.</summary>
    [Test]
    procedure Scenario_AC02_NonEmptyDirectory_Localizes1039()
    var
        StorageSetup: Record "Storage Setup ori";
        MockState: Codeunit "Storage Mock State";
        Response: JsonObject;
        ResponseText: Text;
        PreviousLanguage: Integer;
        Succeeded: Boolean;
    begin
        // [GIVEN] A non-empty directory and Icelandic as the operation language.
        Initialize(StorageSetup);
        MockState.AddDirectory('X122');
        MockState.PutFile('X122/Xfile.txt', 'WE==');
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1039);
        // [WHEN] The action is attempted; restore session language even on a native error.
        Succeeded := TryDeleteDirectory(StorageSetup, 'X122', Response);
        GlobalLanguage(PreviousLanguage);
        // [THEN] The stable code has translated explanatory details and preserves data.
        LibraryAssert.IsTrue(Succeeded, 'The non-empty refusal must return a structured response.');
        LibraryAssert.AreEqual('PreconditionFailed', TextProperty(Response, 'code'), 'The stable code is language-independent.');
        Response.WriteTo(ResponseText);
        LibraryAssert.IsTrue(ResponseText.Contains('ekki tóm'), 'Translate the non-empty explanation.');
        LibraryAssert.IsTrue(ResponseText.Contains('undirmöppur'), 'Translate the recovery step.');
        LibraryAssert.IsTrue(MockState.HasFile('X122/Xfile.txt'), 'Localized refusal must preserve content.');
    end;

    /// <summary>Pure path validation does not look up an opaque registered account.</summary>
    [Test]
    procedure Scenario_AC02_Path_DoesNotReadAccount()
    var
        StorageSetup: Record "Storage Setup ori";
        TempArgument: Record "Message Argument ori" temporary;
        Reader: Codeunit "Storage Request Reader ori";
        Path: Text;
    begin
        // [GIVEN] A connection with an account identifier that has never been registered.
        StorageSetup."Storage Type" := StorageSetup."Storage Type"::"External File Storage";
        StorageSetup."File Account Id" := CreateGuid();
        StorageSetup."Base Path" := 'Xbase';
        Path := 'X122/Xfile.txt';
        // [WHEN] The reader validates only the request address.
        LibraryAssert.IsTrue(Reader.CheckStoragePath(TempArgument, StorageSetup, 'path', Path, false), 'Syntax validation must not access an account.');
        // [THEN] No account permission or registration error replaces valid syntax.
        LibraryAssert.IsFalse(TempArgument.HasCollectedErrors(), 'A pure path check must not collect account errors.');
        LibraryAssert.AreEqual('X122/Xfile.txt', Path, 'The relative path must retain its spelling.');
    end;

    /// <summary>The combined address respects the app storage field capacity exactly.</summary>
    [Test]
    procedure Scenario_AC02_Path_RejectsOverlongBase()
    var
        StorageSetup: Record "Storage Setup ori";
        TempArgument: Record "Message Argument ori" temporary;
        Reader: Codeunit "Storage Request Reader ori";
        Path: Text;
        Errors: JsonArray;
        ErrorToken: JsonToken;
    begin
        // [GIVEN] A 250-character base path plus one separating slash.
        StorageSetup."Base Path" := PadStr('X', 250, 'a');
        Path := PadStr('X', 1797, 'b');
        // [WHEN] The complete address is exactly the 2048-character field capacity.
        LibraryAssert.IsTrue(Reader.CheckStoragePath(TempArgument, StorageSetup, 'path', Path, false), 'Exactly 2048 combined characters must fit.');
        LibraryAssert.IsFalse(TempArgument.HasCollectedErrors(), 'The exact boundary must collect no errors.');
        Path += 'b';
        // [THEN] The next character fails without truncating or reading any account.
        LibraryAssert.IsFalse(Reader.CheckStoragePath(TempArgument, StorageSetup, 'path', Path, false), '2049 combined characters must fail.');
        LibraryAssert.AreEqual(1798, StrLen(Path), 'Validation must not truncate the request.');
        Errors := TempArgument.GetCollectedErrorsJson();
        LibraryAssert.AreEqual(1, Errors.Count(), 'Return one address-capacity error.');
        Errors.Get(0, ErrorToken);
        LibraryAssert.AreEqual('InvalidParameter', TextProperty(ErrorToken.AsObject(), 'code'), 'Use the stable syntax error code.');
        LibraryAssert.AreEqual('path', TextProperty(ErrorToken.AsObject(), 'parameter'), 'Identify the caller path.');
        LibraryAssert.AreEqual('2049', TextProperty(ErrorToken.AsObject(), 'received'), 'Report the complete combined length.');
    end;

    /// <summary>Generic validation preserves Unicode and literal names while blocking traversal.</summary>
    [Test]
    procedure Scenario_AC02_Path_PreservesNamesBlocksTraversal()
    var
        StorageSetup: Record "Storage Setup ori";
        TempArgument: Record "Message Argument ori" temporary;
        Reader: Codeunit "Storage Request Reader ori";
        Path: Text;
        Errors: JsonArray;
        ErrorToken: JsonToken;
    begin
        // [GIVEN] Unicode directory names and a literal percent sequence in a filename.
        StorageSetup."Base Path" := 'Xmöppur';
        Path := 'Xgögn/XReport%20Copy.txt';
        // [WHEN] The app checks its generic relative-path contract.
        LibraryAssert.IsTrue(Reader.CheckStoragePath(TempArgument, StorageSetup, 'path', Path, false), 'Generic syntax must accept Unicode and literal names.');
        LibraryAssert.IsFalse(TempArgument.HasCollectedErrors(), 'Provider assumptions must not reject valid generic syntax.');
        LibraryAssert.AreEqual('Xgögn/XReport%20Copy.txt', Path, 'Do not decode, lowercase or rewrite a literal name.');
        Path := 'Xgögn/../Xoutside.txt';
        // [THEN] A traversal component is refused with a structured path error.
        LibraryAssert.IsFalse(Reader.CheckStoragePath(TempArgument, StorageSetup, 'path', Path, false), 'Traversal must remain blocked.');
        Errors := TempArgument.GetCollectedErrorsJson();
        LibraryAssert.AreEqual(1, Errors.Count(), 'Return one traversal error.');
        Errors.Get(0, ErrorToken);
        LibraryAssert.AreEqual('InvalidParameter', TextProperty(ErrorToken.AsObject(), 'code'), 'Preserve the stable path refusal.');
        LibraryAssert.AreEqual('path', TextProperty(ErrorToken.AsObject(), 'parameter'), 'Identify the unsafe caller path.');
        LibraryAssert.AreNotEqual('', TextProperty(ErrorToken.AsObject(), 'nextStep'), 'Retain a recovery step.');
    end;

    local procedure Initialize(var StorageSetup: Record "Storage Setup ori")
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
        MockState: Codeunit "Storage Mock State";
    begin
        // Fixture setup uses the runner's original grants; the actor phase remains restrictive.
        LowerPermissions.StopLoggingNAVPermissions();
        MockState.Reset();
        StorageSetup.Init();
        StorageSetup.Code := NewCode();
        StorageSetup."Storage Type" := StorageSetup."Storage Type"::"Test Mock";
        StorageSetup.Enabled := true;
        StorageSetup.Insert();
    end;

    local procedure AssertUnknownStorageRefused(LanguageId: Integer; ExpectedWording: Text)
    var
        Definition: Record "Data Exch. Def";
        DataExch: Record "Data Exch.";
        StorageSetup: Record "Storage Setup ori";
        Dispatcher: Codeunit "Dispatcher ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        RequestContent: BigText;
        ResponseContent: BigText;
        Request: JsonObject;
        Response: JsonObject;
        TaskId: Guid;
        MessageId: Guid;
        ResponseTime: Duration;
        ResponseType: Text[100];
        Payload: Text;
        ResponseText: Text;
        UnknownStorageCode: Code[20];
    begin
        // [GIVEN] A self-created definition and a storage code that does not exist.
        LowerPermissions.StopLoggingNAVPermissions();
        Definition.Code := NewCode();
        Definition.Type := Definition.Type::"Generic Import";
        Definition.Insert(true);
        UnknownStorageCode := NewCode();
        StorageSetup.ReadIsolation := IsolationLevel::ReadCommitted;
        LibraryAssert.IsFalse(StorageSetup.Get(UnknownStorageCode), 'The reference must genuinely be unknown.');
        Request.Add('dataExchDefCode', Definition.Code);
        Request.Add('storageCode', UnknownStorageCode);
        Request.Add('path', 'X122/Xmissing.csv');
        Request.WriteTo(Payload);
        RequestContent.AddText(Payload);
        // [WHEN] The registered handler receives the requested locale through the public queue path.
        LowerPermissions.StopLoggingNAVPermissions();
        LowerPermissions.StartLoggingNAVPermissions();
        LowerPermissions.SetExactPermissionSet('Lang Setup Read ori');
        LowerPermissions.AddPermissionSet('BIFROST API ori');
        Dispatcher.EnqueueAndProcess("Message Type ori"::"DataExchange.Import.Run", "Message Version ori"::"1.0", '', '', 'application/json', RequestContent, TaskId, LanguageId, MessageId, ResponseContent, ResponseType, ResponseTime);
        LowerPermissions.StopLoggingNAVPermissions();
        ResponseContent.GetSubText(ResponseText, 1);
        LibraryAssert.IsTrue(Response.ReadFrom(ResponseText), 'The registered handler must return JSON.');
        // [THEN] The unknown connection is refused with a structured, localized error and no entry exists (#24 reads the file).
        LibraryAssert.AreEqual('Error', TextProperty(Response, 'status'), 'An unknown storageCode must be refused: ' + CopyStr(ResponseText, 1, 1000));
        LibraryAssert.AreEqual('RecordNotFound', TextProperty(Response, 'code'), 'Unknown connection code.');
        LibraryAssert.AreEqual('storageCode', TextProperty(Response, 'parameter'), 'The refusal names storageCode.');
        LibraryAssert.AreEqual(UnknownStorageCode, TextProperty(Response, 'received'), 'The refusal echoes the code.');
        LibraryAssert.IsTrue(TextProperty(Response, 'error').Contains(ExpectedWording), 'The refusal is in the requested language: ' + TextProperty(Response, 'error'));
        LibraryAssert.AreNotEqual('', TextProperty(Response, 'nextStep'), 'The refusal names a next step.');
        DataExch.SetRange("Data Exch. Def Code", Definition.Code);
        LibraryAssert.AreEqual(0, DataExch.Count(), 'A refused import creates no entry.');
    end;

    local procedure DeleteDirectory(StorageSetup: Record "Storage Setup ori"; Path: Text): JsonObject
    var
        TempArgument: Record "Message Argument ori" temporary;
        RequestMgt: Codeunit "Storage Request Mgt ori";
        Connector: Interface "Storage Connector ori";
    begin
        TempArgument.Init();
        TempArgument."Type" := TempArgument."Type"::"Storage.Directory.Delete";
        TempArgument.Insert(true);
        Connector := StorageSetup."Storage Type";
        RequestMgt.ExecuteDeleteDirectory(TempArgument, StorageSetup, Connector, Path);
        exit(TempArgument.GetResponseJson());
    end;

    [TryFunction]
    local procedure TryDeleteDirectory(StorageSetup: Record "Storage Setup ori"; Path: Text; var Response: JsonObject)
    begin
        Response := DeleteDirectory(StorageSetup, Path);
    end;

    local procedure AssertDirectoryNotEmptyRefused(StorageSetup: Record "Storage Setup ori"; Path: Text)
    begin
        AssertDirectoryNotEmpty(StorageSetup, Path, 1033, 'an empty directory', 'List the files and subdirectories, remove those entries, then retry.');
        AssertDirectoryNotEmpty(StorageSetup, Path, 1039, 'tóm mappa', 'Sýndu skrár og undirmöppur, fjarlægðu þær og reyndu svo aftur.');
    end;

    local procedure AssertDirectoryNotEmpty(StorageSetup: Record "Storage Setup ori"; Path: Text; LanguageId: Integer; Expected: Text; NextStep: Text)
    var
        TempArgument: Record "Message Argument ori" temporary;
        Response: JsonObject;
        SavedLanguageId: Integer;
        Succeeded: Boolean;
    begin
        SavedLanguageId := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Succeeded := TryDeleteDirectory(StorageSetup, Path, Response);
        GlobalLanguage(SavedLanguageId);
        LibraryAssert.IsTrue(Succeeded, 'The non-empty refusal must return a structured response.');
        LibraryAssert.AreEqual('Error', TextProperty(Response, 'status'), 'Non-empty directory must refuse.');
        LibraryAssert.AreEqual('PreconditionFailed', TextProperty(Response, 'code'), 'Use a documented precondition code, not BusinessCentralError.');
        LibraryAssert.AreEqual('path', TextProperty(Response, 'parameter'), 'Identify the rejected path.');
        LibraryAssert.AreEqual(Expected, TextProperty(Response, 'expected'), 'Explain the expected precondition.');
        LibraryAssert.AreEqual(NextStep, TextProperty(Response, 'nextStep'), 'Give an actionable recovery step.');
    end;

    local procedure TextProperty(Response: JsonObject; PropertyName: Text): Text
    var
        Token: JsonToken;
    begin
        LibraryAssert.IsTrue(Response.Get(PropertyName, Token), 'Missing response property: ' + PropertyName);
        exit(Token.AsValue().AsText());
    end;

    local procedure NewCode(): Code[20]
    begin
        exit(CopyStr('X' + DelChr(Format(CreateGuid(), 0, 4), '=', '-'), 1, 20));
    end;
}
