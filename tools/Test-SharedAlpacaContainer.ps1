$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/SharedAlpacaContainer.ps1"
function Assert($Condition, $Message) { if (!$Condition) { throw $Message } }
function MustThrow([scriptblock] $Action, [string] $Message) {
    $threw = $false
    try { & $Action } catch { $threw = $true }
    Assert $threw $Message
}
$temp = Join-Path ([IO.Path]::GetTempPath()) ('bifrost-shared-tests-' + [guid]::NewGuid())
New-Item -ItemType Directory -Path $temp | Out-Null
$saved = @{}
foreach ($name in @('GITHUB_OUTPUT','GITHUB_ENV','_buildMode','BIFROST_EXPECTED_CONTAINER_ID','BIFROST_CONTAINER_ID','BIFROST_TEST_APP_PUBLISHED','ALPACA_CONTAINER_ID','ALPACA_BACKEND_URL','BIFROST_READY_WAIT_EXPIRED','GITHUB_REPOSITORY_OWNER','GITHUB_REPOSITORY')) { $saved[$name] = [Environment]::GetEnvironmentVariable($name) }
try {
    $settings = Get-Content -LiteralPath "$PSScriptRoot/../.AL-Go/settings.json" -Raw | ConvertFrom-Json
    $testSettings = @($settings.conditionalSettings | Where-Object { 'Test' -in $_.buildModes })
    $defaultSettings = @($settings.conditionalSettings | Where-Object { 'Default' -in $_.buildModes })
    Assert ($testSettings.settings.skipUpgrade -contains $true) 'Test must skip previous-release upgrade validation.'
    Assert (!$settings.skipUpgrade -and !($defaultSettings.settings.skipUpgrade -contains $true)) 'Default upgrade validation was disabled.'
    foreach ($hookPath in @('tools/Get-SharedAlpacaBuildOrder.ps1','tools/SharedAlpacaContainer.ps1','tools/Test-SharedAlpacaContainer.ps1','tools/fixtures/alpaca-v2.11/Wait-AlpacaContainerReady.psm1')) {
        Assert (@($settings.fullBuildPatterns | Where-Object { $hookPath -like ($_ -replace '\\','/') }).Count -gt 0) "Changes to $hookPath must trigger a full build."
    }
    $env:GITHUB_OUTPUT = ''; $env:GITHUB_ENV = ''
    $dimension = @{project='.'; buildMode='Default'; githubRunner='["ubuntu-latest"]'; githubRunnerShell='pwsh'}
    $testDimension = $dimension.Clone(); $testDimension.buildMode = 'Test'
    $plan = @(@{projects=@('.');projectsCount=1;buildDimensions=@($dimension,$testDimension)})
    $json = ConvertTo-Json -InputObject $plan -Depth 10 -Compress
    $filtered = & "$PSScriptRoot/Get-SharedAlpacaBuildOrder.ps1" -BuildOrderJson $json | ConvertFrom-Json
    Assert ($filtered[0].buildDimensions.Count -eq 1 -and $filtered[0].buildDimensions[0].buildMode -eq 'Default') 'Creation plan did not filter Test.'
    $testDimension.githubRunnerShell = 'powershell'
    MustThrow { & "$PSScriptRoot/Get-SharedAlpacaBuildOrder.ps1" -BuildOrderJson (ConvertTo-Json -InputObject $plan -Depth 10 -Compress) } 'Mismatched runners were accepted.'
    $testDimension.githubRunnerShell = 'pwsh'; $testDimension.buildMode = 'Other'
    MustThrow { & "$PSScriptRoot/Get-SharedAlpacaBuildOrder.ps1" -BuildOrderJson (ConvertTo-Json -InputObject $plan -Depth 10 -Compress) } 'Unsupported modes were accepted.'
    # Mock the external control plane only; exercise real local adaptation and publish gates.
    function Import-Module { param($Name, $Scope, [switch]$DisableNameChecking) }
    function Get-AlpacaContainer { param($Project,$Token,$BuildMode) Assert ($BuildMode -eq 'Default') 'Wrong lookup mode'; @([pscustomobject]@{Id='shared-123'}) }
    $override = Join-Path $temp 'PipelineInitialize.ps1'
    '$buildMode = $env:_buildMode' | Set-Content $override
    $readyFixture = Join-Path $PSScriptRoot 'fixtures/alpaca-v2.11/Wait-AlpacaContainerReady.psm1'
    Assert (Test-Path -LiteralPath $readyFixture) 'The Alpaca v2.11 readiness fixture is missing.'
    New-Item -ItemType Directory -Path (Join-Path $temp 'Modules') | Out-Null
    Copy-Item -LiteralPath $readyFixture -Destination (Join-Path $temp 'Modules/Wait-AlpacaContainerReady.psm1')
    $env:_buildMode = 'Test'; $env:BIFROST_EXPECTED_CONTAINER_ID = 'shared-123'
    Initialize-BifrostSharedContainer -OverridePath $override -ScriptsPath $temp -BackendUrl 'https://example.invalid/'
    $patchedReady = Get-Content -LiteralPath (Join-Path $temp 'Modules/Wait-AlpacaContainerReady.psm1') -Raw
    Assert ($patchedReady.Contains('Bifrost readiness timeout start') -and $patchedReady.Contains('.AddMinutes(10)') -and $patchedReady.Contains('.AddMinutes(5)')) 'Test initialization did not bound the readiness wait at 10 minutes / 5 minutes without a new line.'
    Assert ($patchedReady.Contains('Invoke-BifrostSkipReplayedReadyLog')) 'Test initialization did not install the reused-container probe.'
    Assert ($env:_buildMode -eq 'Test') 'Test compilation/dependency mode was changed.'
    Assert ((Get-Content $override -Raw).Contains('$buildMode = ''Default''')) 'Container override was not adapted.'
    $env:BIFROST_EXPECTED_CONTAINER_ID = 'wrong'
    MustThrow { Initialize-BifrostSharedContainer -OverridePath $override -ScriptsPath $temp -BackendUrl 'https://example.invalid/' } 'Wrong physical container was accepted.'
    $env:BIFROST_EXPECTED_CONTAINER_ID = 'shared-123'
    MustThrow { Initialize-BifrostSharedContainer -OverridePath $override -ScriptsPath $temp -BackendUrl 'https://example.invalid/' } 'Incompatible vendor initialization was accepted.'
    $mainAppPath = Join-Path $temp 'MainApp.app'; $testPath = Join-Path $temp 'Tests.app'
    function WriteFixture([string]$Path,[bool]$Grant) {
        $stream = [IO.File]::Create($Path)
        $zip = [IO.Compression.ZipArchive]::new($stream,[IO.Compression.ZipArchiveMode]::Create)
        $entry = $zip.CreateEntry('NavxManifest.xml')
        $writer = [IO.StreamWriter]::new($entry.Open())
        try { $writer.Write("<Package><App/><InternalsVisibleTo>$(if ($Grant) {'<App Id=""7cdb530b-b74b-446b-9ece-80e2b911bfb3""/>'})</InternalsVisibleTo></Package>") }
        finally { $writer.Dispose(); $zip.Dispose(); $stream.Dispose() }
    }
    WriteFixture $mainAppPath $true; WriteFixture $testPath $false
    $apps = @($mainAppPath)
    function GetCompilerFolder { 'mock-compiler' }
    function GetAppInfo {
        param($AppFiles,$compilerFolder)
        foreach ($file in $AppFiles) { [pscustomobject]@{Id=$(if ($file -eq $mainAppPath) {'672df32a-a0c5-4a22-b591-0efa38023e95'} else {'7cdb530b-b74b-446b-9ece-80e2b911bfb3'}); Version='28.0.2.0'; Path=$file} }
    }
    function Get-AlpacaAppInfo { param($Token,$ContainerName) [pscustomobject]@{Id='672df32a-a0c5-4a22-b591-0efa38023e95';Version='28.0.2.0'} }
    $calls = [Collections.Generic.List[string]]::new()
    $publisher = { param($Parameters) foreach ($file in $Parameters.appFile) { $calls.Add([IO.Path]::GetFileName($file)) } }
    $env:ALPACA_CONTAINER_ID = 'shared-123'; $env:BIFROST_TEST_APP_PUBLISHED = ''
    MustThrow { Invoke-BifrostSharedPublish -Parameters @{appFile=@($testPath)} -Publisher $publisher } 'Test app was deployed before MainApp.'
    Assert ($calls.Count -eq 0) 'Publisher was called despite the failed gate.'
    Invoke-BifrostSharedPublish -Parameters @{appFile=@($testPath,$mainAppPath)} -Publisher $publisher
    Assert (($calls -join ',') -eq 'MainApp.app,Tests.app') 'MainApp was not republished first in a mixed batch.'
    $env:BIFROST_TEST_APP_PUBLISHED = ''; $calls.Clear()
    WriteFixture $mainAppPath $false
    MustThrow { Invoke-BifrostSharedPublish -Parameters @{appFile=@($mainAppPath)} -Publisher $publisher } 'Missing compiled friend grant was accepted.'
    Assert ($calls.Count -eq 0) 'MainApp with no grant was published.'
    $env:_buildMode = 'Default'
    Invoke-BifrostSharedPublish -Parameters @{appFile=@($mainAppPath)} -Publisher $publisher
    Assert ($calls.Count -eq 1) 'Default publishing was changed.'

    # #271: reused Test container, replayed log, and the bounded wait. The fixture is Alpaca v2.11.
    function Write-AlpacaOutput { param($Message) }
    function Write-AlpacaDebug { param($Message) }
    function Write-AlpacaError { param($Message) }
    function Write-AlpacaWarning { param($Message) }
    function Write-AlpacaGroupStart { param($Message) }
    function Write-AlpacaGroupEnd { param($Message) }
    function Get-AlpacaAuthenticationHeaders { param($Token) @{} }
    function Get-AlpacaEndpointUrlWithParam { param($Controller, $Endpoint, $Ressource, $RouteSuffix, $QueryParams) 'https://example.invalid/logs?tailLines=5000' }
    function Start-Sleep { param($Seconds, $Milliseconds) [Threading.Thread]::Sleep(10) }
    $env:GITHUB_REPOSITORY_OWNER = 'businesscentralal'
    $env:GITHUB_REPOSITORY = 'businesscentralal/bc-origo-bifrost-attachments'
    function Get-ReadyWaitRunner([string] $Name, [double] $Timeout, [double] $Stall, [bool] $VirtualClock = $false) {
        $root = Join-Path $temp $Name
        New-Item -ItemType Directory -Path (Join-Path $root 'Modules') | Out-Null
        Copy-Item -LiteralPath $readyFixture -Destination (Join-Path $root 'Modules/Wait-AlpacaContainerReady.psm1')
        $script:BifrostReadyWaitTimeoutMinutes = $Timeout
        $script:BifrostReadyWaitStallMinutes = $Stall
        Set-BifrostReadyWaitTimeout -ScriptsPath $root
        $patched = Join-Path $root 'Modules/Wait-AlpacaContainerReady.psm1'
        $parseTokens = $null; $parseErrors = $null
        [void][Management.Automation.Language.Parser]::ParseFile($patched, [ref]$parseTokens, [ref]$parseErrors)
        Assert ($parseErrors.Count -eq 0) "The readiness patch in $Name does not parse."
        $runner = Join-Path $root 'Wait-AlpacaContainerReady.ps1'
        $text = (Get-Content -LiteralPath $patched -Raw) -replace '(?m)^Export-ModuleMember.*$', ''
        if ($VirtualClock) { $text = $text.Replace('[datetime]::UtcNow', '(Get-ReadyTestNow)') }
        [IO.File]::WriteAllText($runner, $text)
        return $runner
    }
    function Get-ReadyTestNow { return $script:readyTestNow }
    $script:logCalls = 0
    $script:logMode = 'noise'
    function Invoke-AlpacaApiRequest {
        param($Url, $Method, $Headers, $Body)
        $script:logCalls++
        switch ($script:logMode) {
            'noise' { return "EntryType : Information`n" }
            'ready' { return "EntryType : Information`nReady for connections!`n" }
            { $_ -in @('rolling-ready', 'rolling-error', 'rolling-noise', 'shortened', 'slow-ready', 'growing-ready') } {
                $script:readyTestNow = $script:readyTestNow.AddSeconds($(if ($_ -eq 'slow-ready') { 30 } else { 2 }))
                $first = $script:logCalls
                $count = $(if ($_ -eq 'shortened' -and $first -ge 4) { 10 } elseif ($_ -eq 'growing-ready' -and $first -eq 1) { 4990 } else { 5000 })
                $lines = @($first..($first + $count - 1) | ForEach-Object { "EntryType : Information $_" })
                if ($_ -in @('rolling-ready', 'shortened', 'slow-ready') -and ($first -ge 4 -or $_ -eq 'slow-ready')) { $lines[-1] = 'Ready for connections!' }
                if ($_ -eq 'growing-ready' -and $first -ge 2) { $lines[4985] = 'Ready for connections!' }
                if ($_ -eq 'rolling-error' -and $first -ge 4) { $lines[-1] = '[ERROR] startup failed' }
                return ($lines -join "`n") + "`n"
            }
            'full' { return ((1..5000 | ForEach-Object { 'EntryType : Information' }) -join "`n") + "`n" }
        }
    }
    $env:_buildMode = 'Test'
    $env:BIFROST_EXPECTED_CONTAINER_ID = 'shared-123'
    $env:BIFROST_CONTAINER_ID = 'shared-123'
    $env:BIFROST_READY_WAIT_EXPIRED = ''
    $env:ALPACA_CONTAINER_ID = 'shared-123'
    function Get-AlpacaAppInfo { param($Token, $ContainerName) [pscustomobject]@{ Id = '672df32a-a0c5-4a22-b591-0efa38023e95'; Version = '28.0.2.0' } }
    . (Get-ReadyWaitRunner 'ready-happy' 10 5)
    Wait-AlpacaContainerReady -ContainerName 'shared-123' -Token 'token' -SleepSeconds 5 -InitialSleepSeconds 15
    Assert ($script:logCalls -eq 0) 'A reused container that answered app-info still read the replayed log.'
    Assert (-not $env:BIFROST_READY_WAIT_EXPIRED) 'A ready reused container recorded a readiness timeout.'
    # Invalid: the service check fails and the replayed log never contains the ready line.
    $script:logCalls = 0
    $script:logMode = 'full'
    $env:BIFROST_READY_WAIT_EXPIRED = ''
    function Get-AlpacaAppInfo { param($Token, $ContainerName) throw 'app info unavailable' }
    . (Get-ReadyWaitRunner 'ready-invalid' 1 0.0005)
    $invalid = ''
    try { Wait-AlpacaContainerReady -ContainerName 'shared-123' -Token 'token' -SleepSeconds 1 -InitialSleepSeconds 0 } catch { $invalid = $_.Exception.Message }
    Assert ($invalid -like 'Bifrost: container shared-123 readiness wait read no new log line for 0.0005 minutes*') "A replayed full log tail did not fail fast: $invalid"
    Assert ($script:logCalls -gt 0) 'The fallback wait did not read the container log.'
    # A real 5000-line sliding tail keeps changing after its count stops growing.
    # The virtual clock advances two seconds per request: ready/error arrives after
    # the three-second stall bound, but every changed window counts as progress.
    foreach ($mode in @('rolling-ready', 'rolling-error', 'shortened', 'rolling-noise', 'slow-ready', 'growing-ready')) {
        $script:logCalls = 0
        $script:logMode = $mode
        $script:readyTestNow = [datetime]'2026-12-10T00:00:00Z'
        $env:BIFROST_READY_WAIT_EXPIRED = ''
        . (Get-ReadyWaitRunner "ready-$mode" (20.0 / 60) (3.0 / 60) $true)
        $rollingFailure = ''
        try { Wait-AlpacaContainerReady -ContainerName 'shared-123' -Token 'token' -SleepSeconds 0 -InitialSleepSeconds 0 } catch { $rollingFailure = $_.Exception.Message }
        switch ($mode) {
            { $_ -in @('rolling-ready', 'shortened') } {
                Assert (-not $rollingFailure -and -not $env:BIFROST_READY_WAIT_EXPIRED) "$mode missed a new ready line: $rollingFailure"
                Assert ($script:logCalls -eq 4) "$mode did not inspect the fourth log window."
            }
            'growing-ready' {
                Assert (-not $rollingFailure -and -not $env:BIFROST_READY_WAIT_EXPIRED) "A tail growing from 4990 to 5000 lines hid the ready line: $rollingFailure"
                Assert ($script:logCalls -eq 2) 'The 4990 to 5000 line transition was not inspected on the second poll.'
            }
            'rolling-error' {
                Assert ($rollingFailure -eq 'Errors found during container start' -and -not $env:BIFROST_READY_WAIT_EXPIRED) "A rolling log error was missed or mistaken for a stall: $rollingFailure"
                Assert ($script:logCalls -eq 4) 'The rolling error line was not inspected.'
            }
            'rolling-noise' {
                Assert ($rollingFailure -like 'Bifrost: container shared-123 was not ready after*') "A changing tail evaded the absolute deadline or falsely stalled: $rollingFailure"
                Assert ($script:logCalls -gt 4) 'A changing tail did not keep the stall timer alive.'
            }
            'slow-ready' {
                Assert ($rollingFailure -like '*log request exceeded the readiness deadline*') "A ready response after the absolute deadline was accepted: $rollingFailure"
                Assert ($script:logCalls -eq 1) 'The expired log response triggered another request.'
            }
        }
    }
    # An empty app-info response also falls back, and the overall deadline is independent of the stall deadline.
    $script:logCalls = 0
    $script:logMode = 'noise'
    $env:BIFROST_READY_WAIT_EXPIRED = ''
    function Get-AlpacaAppInfo { param($Token, $ContainerName) @() }
    . (Get-ReadyWaitRunner 'ready-deadline' 0.0005 1)
    $deadline = ''
    try { Wait-AlpacaContainerReady -ContainerName 'shared-123' -Token 'token' -SleepSeconds 1 -InitialSleepSeconds 0 } catch { $deadline = $_.Exception.Message }
    Assert ($deadline -like 'Bifrost: container shared-123 was not ready after 0.0005 minutes*') "The overall readiness deadline did not fail closed: $deadline"
    Assert ($script:logCalls -gt 0) 'An empty app-info response skipped the startup log.'
    # Edge: Default keeps the log wait even when app-info would succeed, and a ready line still passes.
    $script:logCalls = 0
    $script:logMode = 'ready'
    $env:_buildMode = 'Default'
    $env:BIFROST_READY_WAIT_EXPIRED = ''
    function Get-AlpacaAppInfo { param($Token, $ContainerName) [pscustomobject]@{ Id = '672df32a-a0c5-4a22-b591-0efa38023e95'; Version = '28.0.2.0' } }
    . (Get-ReadyWaitRunner 'ready-default' 1 1)
    Wait-AlpacaContainerReady -ContainerName 'shared-123' -Token 'token' -SleepSeconds 0 -InitialSleepSeconds 0
    Assert ($script:logCalls -gt 0) 'Default skipped the startup log because app-info answered.'
    Assert (-not $env:BIFROST_READY_WAIT_EXPIRED) 'A Default container that reached the ready line was timed out.'
    # Edge: a mismatched container id does not skip, and a later ready line still passes.
    $script:logCalls = 0
    $env:_buildMode = 'Test'
    $env:BIFROST_EXPECTED_CONTAINER_ID = 'other-container'
    $env:BIFROST_CONTAINER_ID = 'other-container'
    $env:BIFROST_READY_WAIT_EXPIRED = ''
    Wait-AlpacaContainerReady -ContainerName 'shared-123' -Token 'token' -SleepSeconds 0 -InitialSleepSeconds 0
    Assert ($script:logCalls -gt 0) 'A different container id skipped the startup log.'
    # Repeating the patch is a no-op, a changed script is refused, and a missing script is refused.
    $repeatRoot = Join-Path $temp 'ready-repeat'
    New-Item -ItemType Directory -Path (Join-Path $repeatRoot 'Modules') | Out-Null
    Copy-Item -LiteralPath $readyFixture -Destination (Join-Path $repeatRoot 'Modules/Wait-AlpacaContainerReady.psm1')
    $script:BifrostReadyWaitTimeoutMinutes = 10
    $script:BifrostReadyWaitStallMinutes = 5
    Set-BifrostReadyWaitTimeout -ScriptsPath $repeatRoot
    $repeatText = Get-Content -LiteralPath (Join-Path $repeatRoot 'Modules/Wait-AlpacaContainerReady.psm1') -Raw
    Set-BifrostReadyWaitTimeout -ScriptsPath $repeatRoot
    Assert ((Get-Content -LiteralPath (Join-Path $repeatRoot 'Modules/Wait-AlpacaContainerReady.psm1') -Raw) -eq $repeatText) 'Repeating the readiness patch changed the script.'
    Assert ($repeatText.Contains('.AddMinutes(10)') -and $repeatText.Contains('.AddMinutes(5)')) 'The production Test limits were not written into the patch.'
    # Both downloaded LF modules and CRLF modules must retain their original line endings.
    $crlfRoot = Join-Path $temp 'ready-crlf'
    New-Item -ItemType Directory -Path (Join-Path $crlfRoot 'Modules') | Out-Null
    $crlfPath = Join-Path $crlfRoot 'Modules/Wait-AlpacaContainerReady.psm1'
    $fixtureLf = (Get-Content -LiteralPath $readyFixture -Raw) -replace "`r`n", "`n"
    [IO.File]::WriteAllText($crlfPath, ($fixtureLf -replace "`n", "`r`n"))
    Set-BifrostReadyWaitTimeout -ScriptsPath $crlfRoot
    $crlfPatched = Get-Content -LiteralPath $crlfPath -Raw
    Assert ($crlfPatched.Contains('Bifrost readiness timeout start') -and $crlfPatched.Contains('.AddMinutes(10)')) 'The CRLF vendor module was not patched.'
    Assert ($crlfPatched -notmatch "(?<!`r)`n") 'The readiness patch changed CRLF line endings to LF.'
    $brokenReady = Join-Path $temp 'broken-ready'
    New-Item -ItemType Directory -Path (Join-Path $brokenReady 'Modules') | Out-Null
    'function Wait-AlpacaContainerReady { }' | Set-Content (Join-Path $brokenReady 'Modules/Wait-AlpacaContainerReady.psm1')
    MustThrow { Set-BifrostReadyWaitTimeout -ScriptsPath $brokenReady } 'A changed Alpaca readiness script was adapted.'
    MustThrow { Set-BifrostReadyWaitTimeout -ScriptsPath (Join-Path $temp 'missing-ready') } 'A missing Alpaca readiness script was accepted.'
    # Default initialization writes the longer cold-start bound onto a fresh script.
    $defaultRoot = Join-Path $temp 'ready-default-init'
    New-Item -ItemType Directory -Path (Join-Path $defaultRoot 'Modules') | Out-Null
    Copy-Item -LiteralPath $readyFixture -Destination (Join-Path $defaultRoot 'Modules/Wait-AlpacaContainerReady.psm1')
    $defaultOverride = Join-Path $defaultRoot 'PipelineInitialize.ps1'
    '$buildMode = $env:_buildMode' | Set-Content $defaultOverride
    $env:_buildMode = 'Default'
    Initialize-BifrostSharedContainer -OverridePath $defaultOverride -ScriptsPath $defaultRoot -BackendUrl 'https://example.invalid/'
    $defaultPatched = Get-Content -LiteralPath (Join-Path $defaultRoot 'Modules/Wait-AlpacaContainerReady.psm1') -Raw
    Assert ($defaultPatched.Contains('.AddMinutes(20)') -and $defaultPatched.Contains('.AddMinutes(10)')) 'Default initialization did not bound the readiness wait at 20 minutes / 10 minutes without a new line.'
    Write-Host 'Shared Alpaca pipeline checks passed: plan validation, mode preservation, physical identity, compatibility guard, republish ordering, missing grant, Default passthrough, reused-container live readiness, the bounded replayed-log wait, rolling/shrinking tails, rolling errors, moving-log deadline, and late response rejection.'
} finally {
    foreach ($name in $saved.Keys) { [Environment]::SetEnvironmentVariable($name,$saved[$name]) }
    $resolved = (Resolve-Path -LiteralPath $temp).Path
    if ([IO.Path]::GetFileName($resolved) -notlike 'bifrost-shared-tests-*' -or [IO.Path]::GetDirectoryName($resolved).TrimEnd('\','/') -ne ([IO.Path]::GetTempPath()).TrimEnd('\','/')) { throw 'Unexpected test scratch path.' }
    Remove-Item -LiteralPath $resolved -Recurse -Force
}
