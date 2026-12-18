<#
.SYNOPSIS
    Claude Code(Windows)용 로컬 시각 검증 하네스.

.DESCRIPTION
    Claude Code에는 ChatGPT 데스크톱의 Computer Use(`sky.*`) 같은 화면 조작 도구가 없다.
    대신 이 스크립트가 Win32 `PrintWindow` + `SendInput`으로 창 단위 캡처와 입력을 제공하고,
    Claude는 저장된 PNG를 Read 도구로 직접 관찰한다. 이것은 Computer Use 우회가 아니라
    Claude 표면에서 유일하게 존재하는 실제 화면 검증 경로다.

    전체 데스크톱을 캡처하지 않는다. `PW_RENDERFULLCONTENT`로 대상 창만 캡처하므로
    다른 창에 가려져 있어도 되고, 사용자의 다른 화면 내용은 파일에 남지 않는다.

.PARAMETER Action
    Start   해시를 기록한 바이너리를 작업 전용 임시 `APPDATA`에서 실행하고 세션을 만든다.
    Capture 대상 창만 PNG로 캡처한다.
    Wheel   대상 창의 지정 지점에 휠 입력을 보낸다.
    Click   대상 창의 지정 지점을 좌클릭한다.
    Drag    대상 창의 지정 지점에서 `-ToX`·`-ToY`로 좌클릭 드래그한다.
    Key     대상 창에 지원된 키 조합을 보낸다(`Ctrl+A`).
    Resize  대상 창 크기를 바꾼다(최소 지원 크기 회귀 확인용).
    Stop    기록된 PID와 작업 전용 임시 루트만 정리한다.

.EXAMPLE
    ./Invoke-ClaudeVisualCheck.ps1 -Action Start
    ./Invoke-ClaudeVisualCheck.ps1 -Action Capture -Name sidebar-before
    ./Invoke-ClaudeVisualCheck.ps1 -Action Wheel -X 0.12 -Y 0.65 -Delta -8
    ./Invoke-ClaudeVisualCheck.ps1 -Action Capture -Name sidebar-after
    ./Invoke-ClaudeVisualCheck.ps1 -Action Stop
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet("Start", "Capture", "Wheel", "Click", "Drag", "Key", "Resize", "Stop")]
    [string]$Action,

    [string]$BinaryPath,

    # Start 전용. 격리된 데이터 루트에 미리 넣어 둘 `config.json` 경로.
    # 특정 상태(예: 동기화 작업이 등록된 화면)를 재현할 때 쓴다.
    [string]$SeedConfig,

    # Start 전용. 격리된 데이터 루트에 미리 넣어 둘 `sync-history.json` 경로.
    # 최근 동기화 이력이 표시되는 화면을 재현할 때 쓴다.
    [string]$SeedHistory,

    # Start 전용. 합성 텍스트 이력 index만 격리 루트에 넣는다. 사용자 클립보드는 읽지 않는다.
    [string]$SeedClipboardHistory,

    # Start 전용. 합성 PNG만 격리 data_dir로 복사하여 screenshot preview를 채운다.
    [string]$SeedScreenshotPNG,

    # Start 전용. 검증 전용 격리 VDI 복사본을 만들 원본 경로.
    [string]$SeedVdi,

    # Start 전용. 원본을 복사하지 않고 읽기 전용 검증 경로로 직접 연결한다.
    # 앱은 VDI를 읽기 전용으로 열며, 대상 폴더는 여전히 세션 임시 경로로 격리된다.
    [string]$ExternalVdiPath,

    # Start 전용. 시드 VDI의 선택 항목을 격리 대상 폴더로 자동 복사한다.
    [switch]$AutoCopyVdi,

    # Start 전용. 검증용 자동 복사 시작 후 지정한 시간 뒤 중지 요청을 보낸다.
    [ValidateRange(1, 600000)]
    [int]$CancelAfterMs,

    # Start 전용. 검증용 복사 작업 스레드의 게스트 읽기 호출 사이 지연(ms).
    [ValidateRange(1, 600000)]
    [int]$ReadDelayMs,

    # Start 전용. VDI 시드 직후 전체 항목을 선택한다. 자동 복사 시에는 자동으로 켜진다.
    [switch]$SelectAllVdi,

    # Start 전용. 시드 VDI를 열고 지정한 게스트 상대 경로를 초기 목록으로 표시한다.
    [string]$InitialGuestPath,

    # Start 전용. 시드 VDI에서 선택할 실제 파티션 번호(예: GPT 5번).
    [ValidateRange(1, 999)]
    [int]$VdiPartitionNumber,

    # Start 전용. 검증 전용 환경 변수로 패널 전환 입력 없이 특정 화면을 연다.
    [ValidateSet("Dashboard", "FileSync", "VirtualDisk", "OpenSsl", "Timestamp", "ProcessMonitor", "ClipboardHistory", "QuickLauncher", "Screenshot", "AutoStart", "Settings")]
    [string]$InitialPanel = "Dashboard",

    [string]$Name = "capture",
    [double]$X = 0.5,
    [double]$Y = 0.5,
    [double]$ToX = -1,
    [double]$ToY = -1,
    [int]$Delta = -3,
    [ValidateRange(1, 16384)]
    [int]$Width = 1000,
    [ValidateRange(1, 16384)]
    [int]$Height = 700,
    [ValidateRange(0, 60000)]
    [int]$SettleMs = 700,

    # Key 전용. 현재 지원하는 검증 키 조합.
    [ValidateSet("Ctrl+A")]
    [string]$KeyChord = "Ctrl+A"
)

$ErrorActionPreference = "Stop"
Set-StrictMode -Version 2.0
. (Join-Path $PSScriptRoot 'visual-validation\ScreenshotSeed.ps1')

$repoRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot ".."))
$validationRoot = Join-Path $repoRoot "target\visual-validation"
$sessionPath = Join-Path $validationRoot "claude-session.json"
$captureRoot = Join-Path $validationRoot "captures"
$tempPrefix = "gpui-claude-visual-"

Add-Type -AssemblyName System.Drawing
Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class ClaudeVisualInterop {
    [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr hwnd, IntPtr hdc, uint flags);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hwnd, out RECT rect);
    [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr hwnd, out RECT rect);
    [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr hwnd, ref POINT point);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hwnd);
    [DllImport("user32.dll")] public static extern bool IsWindow(IntPtr hwnd);
    [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr hwnd, int x, int y, int w, int h, bool repaint);
    [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr hwnd);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hwnd, int cmd);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hwnd, IntPtr pid);
    [DllImport("user32.dll")] public static extern bool AttachThreadInput(uint from, uint to, bool attach);
    [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();
    [DllImport("user32.dll")] public static extern bool GetCursorPos(out POINT point);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll", SetLastError = true)] public static extern uint SendInput(uint count, INPUT[] inputs, int size);
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
    [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X, Y; }
    [StructLayout(LayoutKind.Sequential)] public struct MOUSEINPUT {
        public int dx, dy; public uint mouseData, dwFlags, time; public IntPtr extraInfo;
    }
    [StructLayout(LayoutKind.Sequential)] public struct KEYBDINPUT {
        public ushort wVk, wScan; public uint dwFlags, time; public IntPtr extraInfo;
    }
    // x64에서 INPUT은 정확히 40바이트여야 한다. 마우스·키보드 union을 유지해야
    // SendInput이 두 입력 종류를 모두 올바르게 받는다.
    [StructLayout(LayoutKind.Explicit, Size = 40)] public struct INPUT {
        [FieldOffset(0)] public uint type;
        [FieldOffset(8)] public MOUSEINPUT mi;
        [FieldOffset(8)] public KEYBDINPUT ki;
    }
}
"@

[void][ClaudeVisualInterop]::SetProcessDPIAware()
. (Join-Path $PSScriptRoot 'visual-validation\DesktopInputState.ps1')

$PW_RENDERFULLCONTENT = 2
$MOUSEEVENTF_MOVE = 0x0001
$MOUSEEVENTF_WHEEL = 0x0800
$MOUSEEVENTF_LEFTDOWN = 0x0002
$MOUSEEVENTF_LEFTUP = 0x0004
$KEYEVENTF_KEYUP = 0x0002
$INPUT_KEYBOARD = 1
$VK_CONTROL = 0x11
$VK_A = 0x41

# `ConvertFrom-Json`은 ISO-8601 문자열을 Kind=Unspecified인 DateTime으로 이미 변환해 둔다.
# 그 값을 다시 문자열로 만들어 `Parse(...).ToUniversalTime()` 하면 UTC 값을 현지 시각으로
# 오해해 시간대만큼 어긋난다(KST에서 9시간). 항상 이 함수로 UTC 인스턴트를 얻는다.
function ConvertTo-UtcInstant($value) {
    if ($value -is [DateTime]) {
        if ($value.Kind -eq [DateTimeKind]::Unspecified) {
            return [DateTime]::SpecifyKind($value, [DateTimeKind]::Utc)
        }
        return $value.ToUniversalTime()
    }
    return [DateTime]::Parse(
        [string]$value,
        [Globalization.CultureInfo]::InvariantCulture,
        [Globalization.DateTimeStyles]::AdjustToUniversal -bor
            [Globalization.DateTimeStyles]::AssumeUniversal)
}

function Read-Session {
    if (-not (Test-Path -LiteralPath $sessionPath)) {
        throw "활성 세션이 없다. 먼저 -Action Start 를 실행할 것."
    }
    $session = Get-Content -Raw -LiteralPath $sessionPath | ConvertFrom-Json
    if ($session.state -ne "ACTIVE") {
        throw "세션 상태가 ACTIVE가 아니다: $($session.state)"
    }
    $hwnd = [IntPtr][int64]$session.windowHandle
    if (-not [ClaudeVisualInterop]::IsWindow($hwnd)) {
        throw "기록된 창 핸들이 더 이상 유효하지 않다. -Action Stop 후 다시 시작할 것."
    }
    return $session
}

function Get-WindowRect([IntPtr]$hwnd) {
    $rect = New-Object ClaudeVisualInterop+RECT
    if (-not [ClaudeVisualInterop]::GetWindowRect($hwnd, [ref]$rect)) {
        throw "GetWindowRect 실패."
    }
    return $rect
}

# 입력 좌표는 클라이언트 영역 기준 0~1 비율이다. 창 크기가 바뀌어도 같은 지점을 가리킨다.
function Resolve-ClientPoint([IntPtr]$hwnd, [double]$fx, [double]$fy) {
    if ($fx -lt 0 -or $fx -gt 1 -or $fy -lt 0 -or $fy -gt 1) {
        throw "X·Y는 클라이언트 영역 기준 0~1 비율이어야 한다."
    }
    $client = New-Object ClaudeVisualInterop+RECT
    if (-not [ClaudeVisualInterop]::GetClientRect($hwnd, [ref]$client)) {
        throw "GetClientRect 실패."
    }
    $point = New-Object ClaudeVisualInterop+POINT
    $point.X = [int]([Math]::Round(($client.Right - $client.Left) * $fx))
    $point.Y = [int]([Math]::Round(($client.Bottom - $client.Top) * $fy))
    if (-not [ClaudeVisualInterop]::ClientToScreen($hwnd, [ref]$point)) {
        throw "ClientToScreen 실패."
    }
    return $point
}

# SendInput은 데스크톱 전역 입력이다. 대상 창이 포그라운드가 아니면 사용자가 보고 있는 다른
# 창으로 입력이 새어 들어가므로, 확인에 실패하면 입력을 보내지 않고 중단한다.
function Assert-ForegroundTarget([IntPtr]$hwnd, $state) {
    $SW_RESTORE = 9
    $currentThread = [ClaudeVisualInterop]::GetCurrentThreadId()

    # 활성화는 한 번만 요청한다. 대기 중 전환된 사용자 창을 다시 빼앗지 않는다.
    Assert-OriginalCursor $state
    $foreground = [ClaudeVisualInterop]::GetForegroundWindow()
    if ($foreground -ne $hwnd) {
        if ($foreground -ne $state.foreground) { throw "전경 창이 바뀌어 입력을 중단했다." }

        # Windows는 포그라운드를 소유하지 않은 프로세스의 `SetForegroundWindow`를 무시한다.
        # 현재 포그라운드 스레드에 입력 큐를 붙이는 동안에만 전환이 허용된다.
        $foregroundThread = [ClaudeVisualInterop]::GetWindowThreadProcessId($foreground, [IntPtr]::Zero)
        $attached = $false
        if ($foregroundThread -ne 0 -and $foregroundThread -ne $currentThread) {
            $attached = [ClaudeVisualInterop]::AttachThreadInput($currentThread, $foregroundThread, $true)
        }
        try {
            [void][ClaudeVisualInterop]::ShowWindow($hwnd, $SW_RESTORE)
            [void][ClaudeVisualInterop]::BringWindowToTop($hwnd)
            [void][ClaudeVisualInterop]::SetForegroundWindow($hwnd)
        }
        finally {
            if ($attached) {
                [void][ClaudeVisualInterop]::AttachThreadInput($currentThread, $foregroundThread, $false)
            }
        }
        for ($attempt = 0; $attempt -lt 10; $attempt++) {
            Assert-OriginalCursor $state
            if ([ClaudeVisualInterop]::GetForegroundWindow() -ne $foreground) { break }
            Start-Sleep -Milliseconds 40
        }
    }

    $foreground = [ClaudeVisualInterop]::GetForegroundWindow()
    if ($foreground -ne $hwnd) {
        throw ("대상 창을 포그라운드로 올리지 못했다(현재 포그라운드=$foreground). " +
            "다른 창으로 입력이 새는 것을 막기 위해 입력을 보내지 않았다.")
    }
}

function Assert-TargetStillForeground([IntPtr]$hwnd) {
    if ([ClaudeVisualInterop]::GetForegroundWindow() -ne $hwnd) {
        throw "입력 중 포그라운드가 바뀌어 다른 창으로의 입력을 중단했다."
    }
}

function Send-MouseInput([uint32]$flags, [uint32]$data) {
    $input = New-Object ClaudeVisualInterop+INPUT
    $input.type = 0
    $mouse = New-Object ClaudeVisualInterop+MOUSEINPUT
    $mouse.dwFlags = $flags
    $mouse.mouseData = $data
    $input.mi = $mouse
    $size = [Runtime.InteropServices.Marshal]::SizeOf([Type]'ClaudeVisualInterop+INPUT')
    $sent = [ClaudeVisualInterop]::SendInput(1, @($input), $size)
    if ($sent -ne 1) {
        throw ("SendInput이 입력을 받아들이지 않았다(sent=$sent, " +
            "err=$([Runtime.InteropServices.Marshal]::GetLastWin32Error())). " +
            "대상 앱이 관리자 권한으로 실행 중이면 UIPI가 입력을 차단한다.")
    }
}

function Send-MouseMove([int]$dx, [int]$dy) {
    $input = New-Object ClaudeVisualInterop+INPUT
    $input.type = 0
    $mouse = New-Object ClaudeVisualInterop+MOUSEINPUT
    $mouse.dx = $dx
    $mouse.dy = $dy
    $mouse.dwFlags = $MOUSEEVENTF_MOVE
    $input.mi = $mouse
    $size = [Runtime.InteropServices.Marshal]::SizeOf([Type]'ClaudeVisualInterop+INPUT')
    $sent = [ClaudeVisualInterop]::SendInput(1, @($input), $size)
    if ($sent -ne 1) {
        throw ("SendInput 마우스 이동을 받아들이지 않았다(sent=$sent, " +
            "err=$([Runtime.InteropServices.Marshal]::GetLastWin32Error())).")
    }
}

function Send-KeyInput([ushort]$virtualKey, [bool]$keyUp) {
    $input = New-Object ClaudeVisualInterop+INPUT
    $input.type = $INPUT_KEYBOARD
    $key = New-Object ClaudeVisualInterop+KEYBDINPUT
    $key.wVk = $virtualKey
    $key.dwFlags = if ($keyUp) { $KEYEVENTF_KEYUP } else { 0 }
    $input.ki = $key
    $size = [Runtime.InteropServices.Marshal]::SizeOf([Type]'ClaudeVisualInterop+INPUT')
    $sent = [ClaudeVisualInterop]::SendInput(1, @($input), $size)
    if ($sent -ne 1) {
        throw ("SendInput 키 입력을 받아들이지 않았다(sent=$sent, " +
            "err=$([Runtime.InteropServices.Marshal]::GetLastWin32Error())). " +
            "대상 앱이 관리자 권한으로 실행 중이면 UIPI가 입력을 차단한다.")
    }
}

function Send-KeyChord([string]$chord, [IntPtr]$target, $state) {
    switch ($chord) {
        "Ctrl+A" {
            $controlDown = $aDown = $false
            try {
                Assert-OriginalCursor $state
                Assert-TargetStillForeground $target
                Send-KeyInput $VK_CONTROL $false
                $controlDown = $true
                Start-Sleep -Milliseconds 80
                Assert-OriginalCursor $state
                Assert-TargetStillForeground $target
                Send-KeyInput $VK_A $false
                $aDown = $true
                Start-Sleep -Milliseconds 80
            }
            finally {
                # 포커스 전환·예외가 있어도 누른 키만 역순으로 해제한다.
                try { if ($aDown) { Send-KeyInput $VK_A $true } }
                finally { if ($controlDown) { Send-KeyInput $VK_CONTROL $true } }
            }
        }
        default { throw "지원하지 않는 키 조합이다: $chord" }
    }
}

function Save-WindowCapture([IntPtr]$hwnd, [string]$captureName) {
    New-Item -ItemType Directory -Force -Path $captureRoot | Out-Null
    $rect = Get-WindowRect $hwnd
    $w = $rect.Right - $rect.Left
    $h = $rect.Bottom - $rect.Top
    if ($w -le 0 -or $h -le 0) { throw "창 크기가 유효하지 않다: ${w}x${h}" }

    $bitmap = New-Object System.Drawing.Bitmap $w, $h
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    $hdc = $graphics.GetHdc()
    try {
        # PW_RENDERFULLCONTENT가 있어야 GPU 렌더링(GPUI/Blade) 내용이 비트맵에 들어온다.
        $ok = [ClaudeVisualInterop]::PrintWindow($hwnd, $hdc, $PW_RENDERFULLCONTENT)
    }
    finally {
        $graphics.ReleaseHdc($hdc)
        $graphics.Dispose()
    }
    if (-not $ok) { $bitmap.Dispose(); throw "PrintWindow 실패." }

    $stamp = [DateTime]::Now.ToString("HHmmss")
    $path = Join-Path $captureRoot ("{0}-{1}.png" -f $captureName, $stamp)
    $bitmap.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
    $bitmap.Dispose()

    return [ordered]@{
        capture = $path
        window = ("{0}x{1}" -f $w, $h)
        capturedAtUtc = [DateTime]::UtcNow.ToString("o")
    }
}

switch ($Action) {
    "Start" {
        if (Test-Path -LiteralPath $sessionPath) {
            $existing = Get-Content -Raw -LiteralPath $sessionPath | ConvertFrom-Json
            if ($existing.state -eq "ACTIVE") {
                throw "이미 활성 세션이 있다. -Action Stop 으로 정리한 뒤 다시 시작할 것."
            }
        }

        if ([string]::IsNullOrWhiteSpace($BinaryPath)) {
            $BinaryPath = Join-Path $repoRoot "target\release\gpui-convenience-tools.exe"
        }
        $BinaryPath = [System.IO.Path]::GetFullPath($BinaryPath)
        if (-not (Test-Path -LiteralPath $BinaryPath -PathType Leaf)) {
            throw "검증 대상 바이너리가 없다: $BinaryPath (cargo build --release 먼저 실행)"
        }
        $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $BinaryPath).Hash.ToLowerInvariant()

        if (-not [string]::IsNullOrWhiteSpace($SeedVdi) -and
            -not [string]::IsNullOrWhiteSpace($ExternalVdiPath)) {
            throw "-SeedVdi와 -ExternalVdiPath는 동시에 사용할 수 없다."
        }
        $externalVdiSource = $null
        if (-not [string]::IsNullOrWhiteSpace($ExternalVdiPath)) {
            $externalVdiSource = [System.IO.Path]::GetFullPath($ExternalVdiPath)
            if (-not (Test-Path -LiteralPath $externalVdiSource -PathType Leaf)) {
                throw "외부 검증 VDI를 찾을 수 없다: $externalVdiSource"
            }
        }

        $sessionId = [Guid]::NewGuid().ToString("N")
        $sessionRoot = Join-Path ([System.IO.Path]::GetTempPath()) ($tempPrefix + $sessionId)
        $appData = Join-Path $sessionRoot "appdata"
        $process = $null
        $hwnd = [IntPtr]::Zero
        $launchInputState = $launchRestore = $null
        try {
        New-Item -ItemType Directory -Force -Path $appData | Out-Null
        New-Item -ItemType Directory -Force -Path (Join-Path $sessionRoot "source") | Out-Null
        New-Item -ItemType Directory -Force -Path (Join-Path $sessionRoot "target") | Out-Null

        $validationVdiPath = $null
        if ($null -ne $externalVdiSource) {
            $validationVdiPath = $externalVdiSource
        }
        elseif (-not [string]::IsNullOrWhiteSpace($SeedVdi)) {
            $seedVdiSource = [System.IO.Path]::GetFullPath($SeedVdi)
            if (-not (Test-Path -LiteralPath $seedVdiSource -PathType Leaf)) {
                throw "시드 VDI를 찾을 수 없다: $seedVdiSource"
            }
            $validationVdiPath = Join-Path $sessionRoot "source\seed.vdi"
            Copy-Item -LiteralPath $seedVdiSource -Destination $validationVdiPath -Force
        }

        if (-not [string]::IsNullOrWhiteSpace($SeedConfig)) {
            $seedPath = [System.IO.Path]::GetFullPath($SeedConfig)
            if (-not (Test-Path -LiteralPath $seedPath -PathType Leaf)) {
                throw "시드 config를 찾을 수 없다: $seedPath"
            }
            Copy-Item -LiteralPath $seedPath -Destination (Join-Path $appData "config.json") -Force
        }

        if (-not [string]::IsNullOrWhiteSpace($SeedHistory)) {
            $historyPath = [System.IO.Path]::GetFullPath($SeedHistory)
            if (-not (Test-Path -LiteralPath $historyPath -PathType Leaf)) {
                throw "시드 동기화 이력을 찾을 수 없다: $historyPath"
            }
            Copy-Item -LiteralPath $historyPath -Destination (Join-Path $appData "sync-history.json") -Force
        }

        if (-not [string]::IsNullOrWhiteSpace($SeedClipboardHistory)) {
            $clipboardSeedPath = [System.IO.Path]::GetFullPath($SeedClipboardHistory)
            if (-not (Test-Path -LiteralPath $clipboardSeedPath -PathType Leaf)) {
                throw "시드 클립보드 이력을 찾을 수 없다: $clipboardSeedPath"
            }
            $clipboardSeed = Get-Content -LiteralPath $clipboardSeedPath -Raw | ConvertFrom-Json
            if ($clipboardSeed.version -ne 1 -or @($clipboardSeed.history.entries | Where-Object { $_.content.kind -ne "text" }).Count -gt 0) {
                throw "시각 검증 시드는 version 1 합성 텍스트 이력만 지원한다."
            }
            $clipboardSeedRoot = Join-Path $appData "clipboard-history"
            New-Item -ItemType Directory -Path $clipboardSeedRoot | Out-Null
            Copy-Item -LiteralPath $clipboardSeedPath -Destination (Join-Path $clipboardSeedRoot "index.json")
        }

        $validationScreenshotPath = Copy-ValidationScreenshotSeed -SeedPath $SeedScreenshotPNG -DataDir $appData

        # 앱은 `dirs::config_dir()`(= `SHGetKnownFolderPath`)로 데이터 루트를 찾으므로
        # `APPDATA`만 바꿔서는 격리되지 않는다. 전용 변수를 프로세스 범위로 지정해야
        # 사용자의 실제 config.json·로그를 건드리지 않는다.
        $previousAppData = $env:APPDATA
        $previousDataDir = $env:GPUI_CONVENIENCE_TOOLS_DATA_DIR
        $previousScreenshotPng = $env:GPUI_CONVENIENCE_TOOLS_VALIDATION_SCREENSHOT_PNG
        $previousInitialPanel = $env:GPUI_CONVENIENCE_TOOLS_INITIAL_PANEL
        $previousValidationVdiPath = $env:GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_PATH
        $previousValidationVdiTarget = $env:GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_TARGET
        $previousValidationVdiSelectAll = $env:GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_SELECT_ALL
        $previousValidationVdiAutoCopy = $env:GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_AUTO_COPY
        $previousValidationVdiGuestPath = $env:GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_GUEST_PATH
        $previousValidationVdiPartitionNumber = $env:GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_PARTITION_NUMBER
        $previousValidationVdiCancelAfterMs = $env:GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_CANCEL_AFTER_MS
        $previousValidationVdiReadDelayMs = $env:GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_READ_DELAY_MS
        $previousVboxManage = $env:GPUI_CONVENIENCE_TOOLS_VBOXMANAGE
        try {
            $env:APPDATA = $appData
            $env:GPUI_CONVENIENCE_TOOLS_DATA_DIR = $appData
            Remove-Item Env:\GPUI_CONVENIENCE_TOOLS_VALIDATION_SCREENSHOT_PNG -ErrorAction SilentlyContinue
            Remove-Item Env:\GPUI_CONVENIENCE_TOOLS_INITIAL_PANEL -ErrorAction SilentlyContinue
            if ($null -ne $validationScreenshotPath) {
                $env:GPUI_CONVENIENCE_TOOLS_VALIDATION_SCREENSHOT_PNG = $validationScreenshotPath
            }
            if ($InitialPanel -eq "FileSync") {
                $env:GPUI_CONVENIENCE_TOOLS_INITIAL_PANEL = "file_sync"
            }
            elseif ($InitialPanel -eq "VirtualDisk") {
                $env:GPUI_CONVENIENCE_TOOLS_INITIAL_PANEL = "virtual_disk"
            }
            elseif ($InitialPanel -eq "OpenSsl") {
                $env:GPUI_CONVENIENCE_TOOLS_INITIAL_PANEL = "openssl"
            }
            elseif ($InitialPanel -eq "Timestamp") {
                $env:GPUI_CONVENIENCE_TOOLS_INITIAL_PANEL = "timestamp"
            }
            elseif ($InitialPanel -eq "ProcessMonitor") {
                $env:GPUI_CONVENIENCE_TOOLS_INITIAL_PANEL = "process_monitor"
            }
            elseif ($InitialPanel -eq "ClipboardHistory") {
                $env:GPUI_CONVENIENCE_TOOLS_INITIAL_PANEL = "clipboard_history"
            }
            elseif ($InitialPanel -eq "QuickLauncher") {
                $env:GPUI_CONVENIENCE_TOOLS_INITIAL_PANEL = "quick_launcher"
            }
            elseif ($InitialPanel -eq "Screenshot") {
                $env:GPUI_CONVENIENCE_TOOLS_INITIAL_PANEL = "screenshot"
            }
            elseif ($InitialPanel -eq "AutoStart") {
                $env:GPUI_CONVENIENCE_TOOLS_INITIAL_PANEL = "auto_start"
            }
            elseif ($InitialPanel -eq "Settings") {
                $env:GPUI_CONVENIENCE_TOOLS_INITIAL_PANEL = "settings"
            }
            if ($null -ne $validationVdiPath) {
                $env:GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_PATH = $validationVdiPath
                $env:GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_TARGET = Join-Path $sessionRoot "target"
                if ($SelectAllVdi -or $AutoCopyVdi) {
                    $env:GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_SELECT_ALL = "1"
                }
                if ($AutoCopyVdi) {
                    $env:GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_AUTO_COPY = "1"
                }
                if ($CancelAfterMs -gt 0) {
                    $env:GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_CANCEL_AFTER_MS = $CancelAfterMs.ToString()
                }
                if ($ReadDelayMs -gt 0) {
                    $env:GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_READ_DELAY_MS = $ReadDelayMs.ToString()
                }
                if (-not [string]::IsNullOrWhiteSpace($InitialGuestPath)) {
                    $env:GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_GUEST_PATH = $InitialGuestPath
                }
                if ($VdiPartitionNumber -gt 0) {
                    $env:GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_PARTITION_NUMBER =
                        $VdiPartitionNumber.ToString()
                }
            }
            if ($null -eq $previousVboxManage) {
                $defaultVboxManage = Join-Path ${env:ProgramFiles} "Oracle\VirtualBox\VBoxManage.exe"
                if (Test-Path -LiteralPath $defaultVboxManage -PathType Leaf) {
                    $env:GPUI_CONVENIENCE_TOOLS_VBOXMANAGE = $defaultVboxManage
                }
            }
            $launchInputState = Get-DesktopInputState
            $launchForeground = $launchInputState.foreground
            $process = Start-Process -FilePath $BinaryPath -PassThru
        }
        finally {
            if ($null -eq $previousAppData) { Remove-Item Env:\APPDATA -ErrorAction SilentlyContinue }
            else { $env:APPDATA = $previousAppData }
            if ($null -eq $previousDataDir) {
                Remove-Item Env:\GPUI_CONVENIENCE_TOOLS_DATA_DIR -ErrorAction SilentlyContinue
            }
            else { $env:GPUI_CONVENIENCE_TOOLS_DATA_DIR = $previousDataDir }
            if ($null -eq $previousScreenshotPng) {
                Remove-Item Env:\GPUI_CONVENIENCE_TOOLS_VALIDATION_SCREENSHOT_PNG -ErrorAction SilentlyContinue
            }
            else { $env:GPUI_CONVENIENCE_TOOLS_VALIDATION_SCREENSHOT_PNG = $previousScreenshotPng }
            if ($null -eq $previousInitialPanel) {
                Remove-Item Env:\GPUI_CONVENIENCE_TOOLS_INITIAL_PANEL -ErrorAction SilentlyContinue
            }
            else { $env:GPUI_CONVENIENCE_TOOLS_INITIAL_PANEL = $previousInitialPanel }
            if ($null -eq $previousValidationVdiPath) {
                Remove-Item Env:\GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_PATH -ErrorAction SilentlyContinue
            }
            else { $env:GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_PATH = $previousValidationVdiPath }
            if ($null -eq $previousValidationVdiTarget) {
                Remove-Item Env:\GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_TARGET -ErrorAction SilentlyContinue
            }
            else { $env:GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_TARGET = $previousValidationVdiTarget }
            if ($null -eq $previousValidationVdiSelectAll) {
                Remove-Item Env:\GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_SELECT_ALL -ErrorAction SilentlyContinue
            }
            else { $env:GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_SELECT_ALL = $previousValidationVdiSelectAll }
            if ($null -eq $previousValidationVdiAutoCopy) {
                Remove-Item Env:\GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_AUTO_COPY -ErrorAction SilentlyContinue
            }
            else { $env:GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_AUTO_COPY = $previousValidationVdiAutoCopy }
            if ($null -eq $previousValidationVdiGuestPath) {
                Remove-Item Env:\GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_GUEST_PATH -ErrorAction SilentlyContinue
            }
            else { $env:GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_GUEST_PATH = $previousValidationVdiGuestPath }
            if ($null -eq $previousValidationVdiPartitionNumber) {
                Remove-Item Env:\GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_PARTITION_NUMBER -ErrorAction SilentlyContinue
            }
            else { $env:GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_PARTITION_NUMBER = $previousValidationVdiPartitionNumber }
            if ($null -eq $previousValidationVdiCancelAfterMs) {
                Remove-Item Env:\GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_CANCEL_AFTER_MS -ErrorAction SilentlyContinue
            }
            else { $env:GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_CANCEL_AFTER_MS = $previousValidationVdiCancelAfterMs }
            if ($null -eq $previousValidationVdiReadDelayMs) {
                Remove-Item Env:\GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_READ_DELAY_MS -ErrorAction SilentlyContinue
            }
            else { $env:GPUI_CONVENIENCE_TOOLS_VALIDATION_VDI_READ_DELAY_MS = $previousValidationVdiReadDelayMs }
            if ($null -eq $previousVboxManage) {
                Remove-Item Env:\GPUI_CONVENIENCE_TOOLS_VBOXMANAGE -ErrorAction SilentlyContinue
            }
            else { $env:GPUI_CONVENIENCE_TOOLS_VBOXMANAGE = $previousVboxManage }
        }

        $hwnd = [IntPtr]::Zero
        for ($i = 0; $i -lt 60; $i++) {
            Start-Sleep -Milliseconds 500
            $process.Refresh()
            if ($process.HasExited) { throw "검증 프로세스가 창을 만들기 전에 종료됐다." }
            if ($process.MainWindowHandle -ne [IntPtr]::Zero) { $hwnd = $process.MainWindowHandle; break }
        }
        if ($hwnd -eq [IntPtr]::Zero) {
            throw "30초 안에 주 창이 나타나지 않았다."
        }

        if (-not [ClaudeVisualInterop]::MoveWindow($hwnd, 120, 120, $Width, $Height, $true)) {
            throw "검증 창 배치에 실패했다."
        }
        $launchRestore = Restore-DesktopInputState $launchInputState $hwnd $null
        $launchFocusRestore = $launchRestore.focus
        Start-Sleep -Milliseconds $SettleMs
        $rect = Get-WindowRect $hwnd

        New-Item -ItemType Directory -Force -Path $validationRoot | Out-Null
        $session = [ordered]@{
            state = "ACTIVE"
            surface = "CLAUDE_LOCAL"
            processId = $process.Id
            processStartTimeUtc = $process.StartTime.ToUniversalTime().ToString("o")
            windowHandle = [int64]$hwnd
            windowTitle = $process.MainWindowTitle
            windowSize = ("{0}x{1}" -f ($rect.Right - $rect.Left), ($rect.Bottom - $rect.Top))
            binaryPath = $BinaryPath
            binarySha256 = $hash
            sessionRoot = $sessionRoot
            appData = $appData
            captureRoot = $captureRoot
            priorForegroundHandle = [int64]$launchForeground
            priorCursorX = $launchInputState.cursorX
            priorCursorY = $launchInputState.cursorY
            launchRestore = $launchRestore
            launchFocusRestore = $launchFocusRestore
            startedAtUtc = [DateTime]::UtcNow.ToString("o")
        }
        $session | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $sessionPath -Encoding UTF8
        $session | ConvertTo-Json -Depth 4
        }
        catch {
            $startError = $_
            # 성공 경로만 아니라 실행·대기·세션 저장 실패도 소유 프로세스와 상태를 정리한다.
            try {
                if ($null -ne $process -and -not $process.HasExited) {
                    if ($hwnd -eq [IntPtr]::Zero) { $process.Refresh(); $hwnd = $process.MainWindowHandle }
                    if ($null -ne $launchInputState -and $hwnd -ne [IntPtr]::Zero) {
                        if ($null -eq $launchRestore) { $launchRestore = Restore-DesktopInputState $launchInputState $hwnd $null }
                        Write-Warning ("Start failed; restore=" + ($launchRestore | ConvertTo-Json -Compress))
                    }
                }
            }
            catch { Write-Warning ("Start focus cleanup failed: " + $_.Exception.Message) }
            try {
                if ($null -ne $process -and -not $process.HasExited) {
                    $process.Kill()
                    [void]$process.WaitForExit(5000)
                }
            }
            catch { Write-Warning ("Start process cleanup failed: " + $_.Exception.Message) }
            try {
                if ($null -ne $process -and -not $process.HasExited) {
                    throw "종료를 확인하지 못해 격리 폴더를 보존했다. PID=$($process.Id) path=$sessionRoot"
                }
                $expectedRoot = [IO.Path]::GetFullPath((Join-Path ([IO.Path]::GetTempPath()) ($tempPrefix + $sessionId)))
                if ([IO.Path]::GetFullPath($sessionRoot) -ne $expectedRoot) { throw "세션 정리 경로가 생성 경로와 다르다." }
                if (Test-Path -LiteralPath $sessionRoot) { Remove-Item -LiteralPath $sessionRoot -Recurse -Force -ErrorAction Stop }
            }
            catch { Write-Warning ("Start temporary directory cleanup failed: " + $_.Exception.Message) }
            throw $startError
        }
    }

    "Capture" {
        $session = Read-Session
        $hwnd = [IntPtr][int64]$session.windowHandle
        Save-WindowCapture $hwnd $Name | ConvertTo-Json -Depth 3
    }

    "Wheel" {
        $session = Read-Session
        $hwnd = [IntPtr][int64]$session.windowHandle
        $inputState = Get-DesktopInputState
        $inputError = $null
        $controlledPoint = $null
        try {
            Assert-ForegroundTarget $hwnd $inputState
            $point = Resolve-ClientPoint $hwnd $X $Y
            Assert-OriginalCursor $inputState
            Assert-TargetStillForeground $hwnd
            if (-not [ClaudeVisualInterop]::SetCursorPos($point.X, $point.Y)) {
                throw "휠 입력 위치로 커서를 옮기지 못했다."
            }
            $controlledPoint = $point
            Start-Sleep -Milliseconds 250

            $notches = [Math]::Abs($Delta)
            $step = if ($Delta -lt 0) { [uint32](4294967296 - 120) } else { [uint32]120 }
            for ($i = 0; $i -lt $notches; $i++) {
                Assert-TargetStillForeground $hwnd
                Assert-CursorStillControlled $point
                Send-MouseInput $MOUSEEVENTF_WHEEL $step
                if ($i + 1 -lt $notches) { Start-Sleep -Milliseconds 120 }
            }
        }
        catch { $inputError = $_; throw }
        finally {
            $restore = Complete-DesktopInput $inputState $hwnd $controlledPoint $inputError
        }
        Start-Sleep -Milliseconds $SettleMs
        [ordered]@{
            action = "Wheel"; at = ("{0},{1}" -f $point.X, $point.Y)
            notches = $notches; direction = $(if ($Delta -lt 0) { "down" } else { "up" })
            restore = $restore
        } | ConvertTo-Json -Depth 3
    }

    "Click" {
        $session = Read-Session
        $hwnd = [IntPtr][int64]$session.windowHandle
        $inputState = Get-DesktopInputState
        $inputError = $null
        $controlledPoint = $null
        $buttonDown = $false
        try {
            Assert-ForegroundTarget $hwnd $inputState
            $point = Resolve-ClientPoint $hwnd $X $Y
            Assert-OriginalCursor $inputState
            Assert-TargetStillForeground $hwnd
            if (-not [ClaudeVisualInterop]::SetCursorPos($point.X, $point.Y)) {
                throw "클릭 위치로 커서를 옮기지 못했다."
            }
            $controlledPoint = $point
            Start-Sleep -Milliseconds 250
            Assert-TargetStillForeground $hwnd
            Assert-CursorStillControlled $point
            Send-MouseInput $MOUSEEVENTF_LEFTDOWN 0
            $buttonDown = $true
            Start-Sleep -Milliseconds 60
            Send-MouseInput $MOUSEEVENTF_LEFTUP 0
            $buttonDown = $false
        }
        catch { $inputError = $_; throw }
        finally {
            try {
                if ($buttonDown) {
                    # 클릭 중 예외가 나도 전역 마우스 버튼을 누른 채 남기지 않는다.
                    Send-MouseInput $MOUSEEVENTF_LEFTUP 0
                }
            }
            finally {
                $restore = Complete-DesktopInput $inputState $hwnd $controlledPoint $inputError
            }
        }
        Start-Sleep -Milliseconds $SettleMs
        [ordered]@{
            action = "Click"; at = ("{0},{1}" -f $point.X, $point.Y); restore = $restore
        } | ConvertTo-Json -Depth 3
    }

    "Drag" {
        if ($ToX -lt 0 -or $ToX -gt 1 -or $ToY -lt 0 -or $ToY -gt 1) {
            throw "Drag에는 0~1 범위의 -ToX·-ToY가 필요하다."
        }
        $session = Read-Session
        $hwnd = [IntPtr][int64]$session.windowHandle
        $inputState = Get-DesktopInputState
        $inputError = $null
        $controlledPoint = $null
        $buttonDown = $false
        try {
            Assert-ForegroundTarget $hwnd $inputState
            $start = Resolve-ClientPoint $hwnd $X $Y
            $end = Resolve-ClientPoint $hwnd $ToX $ToY
            Assert-OriginalCursor $inputState
            Assert-TargetStillForeground $hwnd
            if (-not [ClaudeVisualInterop]::SetCursorPos($start.X, $start.Y)) {
                throw "드래그 시작 위치로 커서를 옮기지 못했다."
            }
            $controlledPoint = $start
            Start-Sleep -Milliseconds 250
            Assert-TargetStillForeground $hwnd
            Assert-CursorStillControlled $start
            Send-MouseInput $MOUSEEVENTF_LEFTDOWN 0
            $buttonDown = $true
            $lastX = $start.X
            $lastY = $start.Y
            $steps = 12
            for ($i = 1; $i -le $steps; $i++) {
                Assert-TargetStillForeground $hwnd
                Assert-CursorStillControlled $controlledPoint
                $nextX = [int]([Math]::Round($start.X + (($end.X - $start.X) * $i / $steps)))
                $nextY = [int]([Math]::Round($start.Y + (($end.Y - $start.Y) * $i / $steps)))
                Send-MouseMove ($nextX - $lastX) ($nextY - $lastY)
                $lastX = $nextX
                $lastY = $nextY
                $controlledPoint = New-Object ClaudeVisualInterop+POINT
                if (-not [ClaudeVisualInterop]::GetCursorPos([ref]$controlledPoint)) {
                    throw "드래그 중 커서 위치를 읽지 못했다."
                }
                Start-Sleep -Milliseconds 45
            }
            Send-MouseInput $MOUSEEVENTF_LEFTUP 0
            $buttonDown = $false
        }
        catch { $inputError = $_; throw }
        finally {
            try {
                if ($buttonDown) {
                    # 이동 중 예외가 나도 전역 마우스 버튼을 누른 채 남기지 않는다.
                    Send-MouseInput $MOUSEEVENTF_LEFTUP 0
                }
            }
            finally {
                $restore = Complete-DesktopInput $inputState $hwnd $controlledPoint $inputError
            }
        }
        Start-Sleep -Milliseconds $SettleMs
        [ordered]@{
            action = "Drag"
            from = ("{0},{1}" -f $start.X, $start.Y)
            to = ("{0},{1}" -f $end.X, $end.Y)
            restore = $restore
        } | ConvertTo-Json -Depth 3
    }

    "Key" {
        $session = Read-Session
        $hwnd = [IntPtr][int64]$session.windowHandle
        $inputState = Get-DesktopInputState
        $inputError = $null
        try {
            Assert-ForegroundTarget $hwnd $inputState
            Assert-TargetStillForeground $hwnd
            Send-KeyChord $KeyChord $hwnd $inputState
        }
        catch { $inputError = $_; throw }
        finally {
            $restore = Complete-DesktopInput $inputState $hwnd $null $inputError
        }
        Start-Sleep -Milliseconds $SettleMs
        [ordered]@{ action = "Key"; chord = $KeyChord; restore = $restore } | ConvertTo-Json -Depth 3
    }

    "Resize" {
        $session = Read-Session
        $hwnd = [IntPtr][int64]$session.windowHandle
        if (-not [ClaudeVisualInterop]::MoveWindow($hwnd, 120, 120, $Width, $Height, $true)) {
            throw "MoveWindow 실패."
        }
        Start-Sleep -Milliseconds $SettleMs
        $rect = Get-WindowRect $hwnd
        [ordered]@{
            action = "Resize"
            requested = ("{0}x{1}" -f $Width, $Height)
            actual = ("{0}x{1}" -f ($rect.Right - $rect.Left), ($rect.Bottom - $rect.Top))
        } | ConvertTo-Json -Depth 3
    }

    "Stop" {
        if (-not (Test-Path -LiteralPath $sessionPath)) {
            [ordered]@{ state = "CLEANED"; note = "정리할 세션이 없다." } | ConvertTo-Json -Depth 2
            break
        }
        $session = Get-Content -Raw -LiteralPath $sessionPath | ConvertFrom-Json
        $sessionRoot = [System.IO.Path]::GetFullPath([string]$session.sessionRoot)
        $tempRoot = [System.IO.Path]::GetFullPath([System.IO.Path]::GetTempPath()).TrimEnd("\") + "\"

        # 기록된 임시 루트 밖이나 이름이 다른 디렉터리는 절대 지우지 않는다.
        if (-not $sessionRoot.StartsWith($tempRoot, [System.StringComparison]::OrdinalIgnoreCase)) {
            throw "임시 디렉터리 밖의 세션은 정리하지 않는다: $sessionRoot"
        }
        if (-not ([System.IO.Path]::GetFileName($sessionRoot)).StartsWith($tempPrefix, [System.StringComparison]::OrdinalIgnoreCase)) {
            throw "예상하지 못한 세션 디렉터리는 정리하지 않는다: $sessionRoot"
        }

        # PID 재사용으로 남의 프로세스를 죽이지 않도록 경로와 시작 시각을 함께 확인한다.
        $process = Get-Process -Id ([int]$session.processId) -ErrorAction SilentlyContinue
        $stopFocusRestore = "unchanged"
        $stopRestore = [ordered]@{ cursor = "unchanged"; focus = "unchanged" }
        if ($null -ne $process) {
            $expectedBinary = [System.IO.Path]::GetFullPath([string]$session.binaryPath)
            $actualBinary = [System.IO.Path]::GetFullPath([string]$process.Path)
            if (-not $actualBinary.Equals($expectedBinary, [System.StringComparison]::OrdinalIgnoreCase)) {
                throw "PID가 다른 실행 파일의 것이다. 종료하지 않는다."
            }
            $expectedStart = ConvertTo-UtcInstant $session.processStartTimeUtc
            if ([Math]::Abs(($process.StartTime.ToUniversalTime() - $expectedStart).TotalSeconds) -gt 1.0) {
                throw "PID 시작 시각이 기록과 다르다. 종료하지 않는다."
            }
            if ($session.PSObject.Properties.Name -contains "priorForegroundHandle") {
                $targetWindow = [IntPtr][int64]$session.windowHandle
                $previousWindow = [IntPtr][int64]$session.priorForegroundHandle
                if ($session.PSObject.Properties.Name -contains "priorCursorX") {
                    $priorState = [PSCustomObject]@{
                        foreground = $previousWindow
                        cursorX = $session.priorCursorX
                        cursorY = $session.priorCursorY
                    }
                    $stopRestore = Restore-DesktopInputState $priorState $targetWindow $null
                    $stopFocusRestore = $stopRestore.focus
                }
                else {
                    # 이전 형식의 세션에는 커서 정보가 없다. 복원을 추측하지 않는다.
                    $stopRestore = [ordered]@{ cursor = "skipped-missing-state"; focus = "skipped-missing-state" }
                    $stopFocusRestore = $stopRestore.focus
                }
            }
            Stop-Process -Id $process.Id -Force
            $process.WaitForExit()
        }

        if (Test-Path -LiteralPath $sessionRoot) {
            Remove-Item -LiteralPath $sessionRoot -Recurse -Force
        }

        $result = [ordered]@{
            state = "CLEANED"
            processId = [int]$session.processId
            sessionRoot = $sessionRoot
            sessionRootExists = (Test-Path -LiteralPath $sessionRoot)
            focusRestore = $stopFocusRestore
            restore = $stopRestore
            captureRoot = $captureRoot
            cleanedAtUtc = [DateTime]::UtcNow.ToString("o")
        }
        $result | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath $sessionPath -Encoding UTF8
        $result | ConvertTo-Json -Depth 3
    }
}
