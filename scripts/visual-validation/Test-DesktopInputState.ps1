# OS 호출·전역 입력 없이 실제 복원 함수를 모의 Interop으로 검증한다. 별도 pwsh로 실행한다.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Add-Type @'
using System;
public static class ClaudeVisualInterop {
    public struct POINT { public int X, Y; }
    public static IntPtr Foreground;
    public static int X, Y, CursorWrites, FocusWrites, Attaches, Detaches;
    public static bool ReadOk, CursorOk, FocusOk, PreviousExists, ThrowFocus, SwitchFocusOnRead, ClampCursor;
    public static void Reset() {
        Foreground = (IntPtr)1; X = 10; Y = 20;
        CursorWrites = FocusWrites = Attaches = Detaches = 0;
        ReadOk = CursorOk = FocusOk = PreviousExists = true; ThrowFocus = SwitchFocusOnRead = ClampCursor = false;
    }
    public static bool GetCursorPos(out POINT p) {
        p = new POINT { X = X, Y = Y }; if (SwitchFocusOnRead) Foreground = (IntPtr)3; return ReadOk;
    }
    public static bool SetCursorPos(int x, int y) {
        CursorWrites++; if (CursorOk) { X = ClampCursor ? x + 5 : x; Y = y; } return CursorOk;
    }
    public static IntPtr GetForegroundWindow() { return Foreground; }
    public static bool ShowWindow(IntPtr h, int mode) { return true; }
    public static bool BringWindowToTop(IntPtr h) { return true; }
    public static bool SetForegroundWindow(IntPtr h) {
        FocusWrites++; if (ThrowFocus) throw new Exception("synthetic focus failure");
        if (FocusOk) Foreground = h; return FocusOk;
    }
    public static bool IsWindow(IntPtr h) { return h != IntPtr.Zero && PreviousExists; }
    public static bool MoveWindow(IntPtr h, int x, int y, int w, int height, bool repaint) { return true; }
    public static uint GetCurrentThreadId() { return 1; }
    public static uint GetWindowThreadProcessId(IntPtr h, IntPtr p) { return 2; }
    public static bool AttachThreadInput(uint a, uint b, bool attach) {
        if (attach) Attaches++; else Detaches++; return true;
    }
}
'@
. (Join-Path $PSScriptRoot 'DesktopInputState.ps1')
function Assert-Equal($actual, $expected, [string]$name) {
    if ($actual -ne $expected) { throw "${name}: expected=$expected actual=$actual" }
}
function Set-ControlledState {
    [ClaudeVisualInterop]::Foreground = [IntPtr]2
    [ClaudeVisualInterop]::X = 100
    [ClaudeVisualInterop]::Y = 200
}
$passed = 0
foreach ($case in @('normal', 'key', 'same-window', 'focus-change', 'focus-change-during-read', 'cursor-change',
    'key-cursor-change', 'read-failure', 'cursor-failure', 'cursor-clipped', 'focus-failure', 'missing-window',
    'focus-exception', 'operation-exception', 'snapshot-failure', 'input-intervention')) {
    [ClaudeVisualInterop]::Reset()
    $before = Get-DesktopInputState
    $point = [PSCustomObject]@{ X = 100; Y = 200 }
    Set-ControlledState
    switch ($case) {
        'key' { $point = $null; [ClaudeVisualInterop]::X = 10; [ClaudeVisualInterop]::Y = 20 }
        'same-window' { $before.foreground = [IntPtr]2 }
        'focus-change' { [ClaudeVisualInterop]::Foreground = [IntPtr]3 }
        'focus-change-during-read' { [ClaudeVisualInterop]::SwitchFocusOnRead = $true }
        'cursor-change' { [ClaudeVisualInterop]::X = 150 }
        'key-cursor-change' { $point = $null }
        'read-failure' { [ClaudeVisualInterop]::ReadOk = $false }
        'cursor-failure' { [ClaudeVisualInterop]::CursorOk = $false }
        'cursor-clipped' { [ClaudeVisualInterop]::ClampCursor = $true }
        'focus-failure' { [ClaudeVisualInterop]::FocusOk = $false }
        'missing-window' { [ClaudeVisualInterop]::PreviousExists = $false }
        'focus-exception' { [ClaudeVisualInterop]::ThrowFocus = $true }
    }
    if ($case -in @('snapshot-failure', 'input-intervention')) {
        if ($case -eq 'snapshot-failure') { [ClaudeVisualInterop]::ReadOk = $false }
        else { [ClaudeVisualInterop]::X = 150 }
        $threw = $false
        try {
            if ($case -eq 'snapshot-failure') { Get-DesktopInputState | Out-Null }
            else { Assert-CursorStillControlled $point }
        } catch { $threw = $true }
        Assert-Equal $threw $true $case
        Assert-Equal ([ClaudeVisualInterop]::CursorWrites) 0 "$case cursor unchanged"
        Assert-Equal ([ClaudeVisualInterop]::FocusWrites) 0 "$case focus unchanged"
    }
    elseif ($case -eq 'focus-exception') {
        $threw = $false
        try { Restore-DesktopInputState $before ([IntPtr]2) $point | Out-Null }
        catch { $threw = $true }
        Assert-Equal $threw $true $case
        Assert-Equal ([ClaudeVisualInterop]::Attaches) 1 "$case attach"
        Assert-Equal ([ClaudeVisualInterop]::Detaches) 1 "$case detach in finally"
    }
    else {
        if ($case -eq 'operation-exception') {
            $caught = $false
            try { try { throw 'synthetic input failure' }
                finally { $result = Restore-DesktopInputState $before ([IntPtr]2) $point }
            } catch { $caught = $true }
            Assert-Equal $caught $true $case
        } else { $result = Restore-DesktopInputState $before ([IntPtr]2) $point }
        $cursor = 'restored'; $focus = 'restored'
        switch ($case) {
            'key' { $cursor = 'unchanged' }
            'same-window' { $focus = 'unchanged' }
            'focus-change' { $cursor = $focus = 'skipped-focus-changed' }
            'focus-change-during-read' { $cursor = $focus = 'skipped-focus-changed' }
            'cursor-change' { $cursor = $focus = 'skipped-cursor-changed' }
            'key-cursor-change' { $cursor = $focus = 'skipped-cursor-changed' }
            'read-failure' { $cursor = 'failed-read'; $focus = 'skipped-input-state-unavailable' }
            'cursor-failure' { $cursor = 'failed-set' }
            'cursor-clipped' { $cursor = 'failed-verify'; $focus = 'skipped-cursor-changed' }
            'focus-failure' { $focus = 'failed' }
            'missing-window' { $focus = 'skipped-missing-window' }
        }
        Assert-Equal $result.cursor $cursor "$case cursor status"
        Assert-Equal $result.focus $focus "$case focus status"
        if ($case -in @('focus-change', 'focus-change-during-read', 'cursor-change', 'key-cursor-change', 'read-failure')) {
            Assert-Equal ([ClaudeVisualInterop]::CursorWrites) 0 "$case no cursor write"
            Assert-Equal ([ClaudeVisualInterop]::FocusWrites) 0 "$case no focus write"
        }
        if ($cursor -eq 'restored') {
            Assert-Equal ([ClaudeVisualInterop]::X) 10 "$case cursor X"
            Assert-Equal ([ClaudeVisualInterop]::Y) 20 "$case cursor Y"
        }
        if ($focus -eq 'restored') { Assert-Equal ([ClaudeVisualInterop]::Foreground) ([IntPtr]1) "$case foreground" }
    }
    $passed++
}
# 실제 Start 본문을 추출하되 프로세스·대기·창 배치는 전부 위 모의 타입/아래 함수로 대체한다.
# 창이 생긴 뒤 Get-WindowRect에서 실패시켜 환경 복구·포커스 복원·소유 프로세스 정리를 확인한다.
$harness = Join-Path $PSScriptRoot '../Invoke-ClaudeVisualCheck.ps1'
$parseTokens = $null; $parseErrors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile(
    $harness, [ref]$parseTokens, [ref]$parseErrors)
if ($parseErrors.Count -ne 0) { throw 'harness syntax failure' }
$actionSwitch = $ast.Find({ param($node) $node -is [System.Management.Automation.Language.SwitchStatementAst] }, $false)
$startText = ($actionSwitch.Clauses | Where-Object { $_.Item1.Value -eq 'Start' }).Item2.Extent.Text
$startBlock = [scriptblock]::Create($startText.Substring(1, $startText.Length - 2))
$probeRoot = Join-Path ([IO.Path]::GetTempPath()) ('gpui-restore-probe-' + [Guid]::NewGuid().ToString('N'))
$sessionPath = Join-Path $probeRoot 'session.json'
$validationRoot = $probeRoot; $captureRoot = Join-Path $probeRoot 'captures'
$tempPrefix = 'gpui-restore-start-test-'
$BinaryPath = $PSCommandPath
$SeedVdi = $ExternalVdiPath = $SeedConfig = $SeedHistory = $SeedClipboardHistory = $SeedScreenshotPNG = ''
$InitialPanel = 'Dashboard'; $Width = 1000; $Height = 700; $SettleMs = 0
$AutoCopyVdi = $SelectAllVdi = $false
$CancelAfterMs = $ReadDelayMs = $VdiPartitionNumber = 0; $InitialGuestPath = ''
$script:probeProcess = $null
function Copy-ValidationScreenshotSeed { param($SeedPath, $DataDir) return $null }
function Start-Sleep { param($Milliseconds) }
function Get-WindowRect { param($handle) throw 'synthetic failure after process startup' }
function Start-Process {
    param($FilePath, [switch]$PassThru)
    [ClaudeVisualInterop]::Foreground = [IntPtr]2
    $script:probeSessionRoot = Split-Path $env:GPUI_CONVENIENCE_TOOLS_DATA_DIR -Parent
    $script:probeProcess = [PSCustomObject]@{ Id = 123; HasExited = $false; MainWindowHandle = [IntPtr]2; Killed = $false }
    $script:probeProcess | Add-Member ScriptMethod Refresh { }
    $script:probeProcess | Add-Member ScriptMethod Kill {
        $this.Killed = $true
        if ($script:cleanupFailure -eq 'kill') { throw 'synthetic kill failure' }
        $this.HasExited = $true
    }
    $script:probeProcess | Add-Member ScriptMethod WaitForExit {
        if ($script:cleanupFailure -eq 'wait') { throw 'synthetic wait failure' }
    }
    return $script:probeProcess
}
function Remove-Item {
    param($LiteralPath, [switch]$Recurse, [switch]$Force, $ErrorAction)
    if ($script:cleanupFailure -eq 'directory' -and $LiteralPath -eq $script:probeSessionRoot) { throw 'synthetic directory cleanup failure' }
    if (-not $ErrorAction) { $ErrorAction = 'Stop' }
    Microsoft.PowerShell.Management\Remove-Item -LiteralPath $LiteralPath -Recurse:$Recurse -Force:$Force -ErrorAction $ErrorAction
}
function Write-Warning($Message) { $script:notice = $Message }
foreach ($script:cleanupFailure in @('none', 'kill', 'wait', 'directory')) {
[ClaudeVisualInterop]::Reset()
$beforeDataDir = $env:GPUI_CONVENIENCE_TOOLS_DATA_DIR
$beforeAppData = $env:APPDATA
$startFailed = $false
try { & $startBlock 3>$null } catch {
    $actualStartFailure = $_.Exception.Message
    $startFailed = $_.Exception.Message -match 'synthetic failure after process startup'
}
Assert-Equal $startFailed $true "Start propagates original failure ($script:cleanupFailure; $actualStartFailure)"
Assert-Equal $script:probeProcess.Killed $true 'Start kills only owned mock process'
Assert-Equal ([ClaudeVisualInterop]::Foreground) ([IntPtr]1) 'Start failure restores previous focus'
Assert-Equal ([ClaudeVisualInterop]::X) 10 'Start failure preserves cursor X'
Assert-Equal ([ClaudeVisualInterop]::Y) 20 'Start failure preserves cursor Y'
Assert-Equal $env:GPUI_CONVENIENCE_TOOLS_DATA_DIR $beforeDataDir 'Start restores data directory environment'
Assert-Equal $env:APPDATA $beforeAppData 'Start restores appdata environment'
Assert-Equal (Test-Path -LiteralPath $probeRoot) $false 'Start failure leaves no session file'
$preserve = $script:cleanupFailure -in @('kill', 'directory')
Assert-Equal (Test-Path -LiteralPath $script:probeSessionRoot) $preserve 'cleanup requires confirmed exit'
if ($script:cleanupFailure -eq 'kill') {
    Assert-Equal ($script:notice.Contains("PID=123 path=$script:probeSessionRoot")) $true 'report live process'
}
if ($preserve) {
    # 모의 프로세스가 기록한 정확한 테스트 전용 루트만 정리한다.
    $actualProbeRoot = [IO.Path]::GetFullPath($script:probeSessionRoot)
    if ([IO.Path]::GetDirectoryName($actualProbeRoot) -ne [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\') -or
        [IO.Path]::GetFileName($actualProbeRoot) -notmatch '^gpui-restore-start-test-[0-9a-f]{32}$') { throw 'unsafe probe cleanup path' }
    Microsoft.PowerShell.Management\Remove-Item -LiteralPath $actualProbeRoot -Recurse -Force -ErrorAction Stop
}
$passed++
}
# 실제 Click 분기의 입력과 대기를 대역으로 바꿔, 화면 안정화 대기보다 복원이 앞서는지 검증한다.
$clickText = ($actionSwitch.Clauses | Where-Object { $_.Item1.Value -eq 'Click' }).Item2.Extent.Text
$clickBlock = [scriptblock]::Create($clickText.Substring(1, $clickText.Length - 2))
function Read-Session { [PSCustomObject]@{ windowHandle = 2 } }
foreach ($name in @('Assert-ForegroundTarget', 'Assert-TargetStillForeground', 'Send-KeyChord')) {
    $fn = $ast.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $name }, $false)
    . ([scriptblock]::Create($fn.Extent.Text))
}
function Resolve-ClientPoint { [PSCustomObject]@{ X = 100; Y = 200 } }
function Send-MouseInput($flags) {
    if ($script:scenario -eq 'click-error') { throw 'synthetic click failure' }
    $script:buttons += $flags
}
function Start-Sleep($Milliseconds) {
    if ($script:scenario -eq 'focus-intervention') { [ClaudeVisualInterop]::Foreground = [IntPtr]3 }
    if ($script:scenario -eq 'cursor-intervention') { [ClaudeVisualInterop]::X = 300 }
    if ($Milliseconds -eq $SettleMs) {
        Assert-Equal ([ClaudeVisualInterop]::Foreground) ([IntPtr]1) 'focus before settle'
        Assert-Equal ([ClaudeVisualInterop]::X) 10 'cursor before settle'
        Assert-Equal ([ClaudeVisualInterop]::Y) 20 'cursor before settle'
        $script:settled = $true
    }
}
[ClaudeVisualInterop]::Reset()
$script:scenario = 'normal'
$script:buttons = @()
$script:settled = $false
$SettleMs = 700
$X = $Y = 0.5
$MOUSEEVENTF_LEFTDOWN = 2
$MOUSEEVENTF_LEFTUP = 4
$click = & $clickBlock | ConvertFrom-Json
Assert-Equal ($script:buttons -join ',') '2,4' 'single click'
Assert-Equal $script:settled $true 'settle called'
Assert-Equal $click.restore.cursor 'restored' 'click cursor'
Assert-Equal $click.restore.focus 'restored' 'click focus'
$passed++
foreach ($script:scenario in @('focus-intervention', 'cursor-intervention', 'click-error')) {
    [ClaudeVisualInterop]::Reset()
    [ClaudeVisualInterop]::FocusOk = $script:scenario -eq 'click-error'
    $script:buttons = @()
    $script:notice = $failure = ''
    try { & $clickBlock | Out-Null } catch { $failure = $_.Exception.Message }
    Assert-Equal ($failure.Length -gt 0) $true "$script:scenario abort"
    Assert-Equal $script:buttons.Count 0 'no extra input'
    if ($script:scenario -eq 'click-error') {
        Assert-Equal $failure 'synthetic click failure' 'original error'
        Assert-Equal $script:notice 'Input failed; restore={"cursor":"restored","focus":"restored"}' 'report restore'
    } else {
        Assert-Equal ([ClaudeVisualInterop]::FocusWrites) 1 'no reactivation'
        Assert-Equal ([ClaudeVisualInterop]::CursorWrites) 0 'preserve pointer'
    }
    $passed++
}
function Send-KeyInput($key, $up) {
    $script:keys += "${key}:$up"
    if ($key -eq $VK_A -and -not $up) { [ClaudeVisualInterop]::Foreground = [IntPtr]3 }
}
[ClaudeVisualInterop]::Reset()
$script:keys = @()
$VK_CONTROL = 17; $VK_A = 65
Send-KeyChord 'Ctrl+A' ([IntPtr]1) (Get-DesktopInputState)
Assert-Equal ($script:keys -join ',') '17:False,65:False,65:True,17:True' 'release both keys after focus change'
$passed++
Write-Output "DESKTOP_INPUT_STATE_VERIFIED passed=$passed realDesktopInput=false"
