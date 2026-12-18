# Claude 로컬 하네스 전용. Interop은 호출자가 제공하며 테스트는 OS 대신 모의 타입을 사용한다.
function Get-DesktopInputState {
    $cursor = New-Object ClaudeVisualInterop+POINT
    if (-not [ClaudeVisualInterop]::GetCursorPos([ref]$cursor)) {
        throw "입력 전 커서 위치를 읽지 못했다."
    }
    return [PSCustomObject]@{
        foreground = [ClaudeVisualInterop]::GetForegroundWindow()
        cursorX = $cursor.X
        cursorY = $cursor.Y
    }
}

function Assert-CursorStillControlled($point) {
    $current = New-Object ClaudeVisualInterop+POINT
    if (-not [ClaudeVisualInterop]::GetCursorPos([ref]$current)) {
        throw "입력 중 커서 위치를 읽지 못했다."
    }
    if ([Math]::Abs($current.X - $point.X) -gt 3 -or
        [Math]::Abs($current.Y - $point.Y) -gt 3) {
        throw "입력 중 커서가 다른 위치로 이동해 추가 입력을 중단했다."
    }
}

function Assert-OriginalCursor($state) {
    Assert-CursorStillControlled ([PSCustomObject]@{ X = $state.cursorX; Y = $state.cursorY })
}

function Restore-ForegroundIfStillTarget([IntPtr]$target, [IntPtr]$previous) {
    if ($previous -eq $target) { return "unchanged" }
    if ([ClaudeVisualInterop]::GetForegroundWindow() -ne $target) { return "skipped-focus-changed" }
    if ($previous -eq [IntPtr]::Zero -or -not [ClaudeVisualInterop]::IsWindow($previous)) {
        return "skipped-missing-window"
    }
    $currentThread = [ClaudeVisualInterop]::GetCurrentThreadId()
    $targetThread = [ClaudeVisualInterop]::GetWindowThreadProcessId($target, [IntPtr]::Zero)
    $attached = $false
    if ($targetThread -ne 0 -and $targetThread -ne $currentThread) {
        $attached = [ClaudeVisualInterop]::AttachThreadInput($currentThread, $targetThread, $true)
    }
    try {
        if ([ClaudeVisualInterop]::GetForegroundWindow() -ne $target) { return "skipped-focus-changed" }
        [void][ClaudeVisualInterop]::SetForegroundWindow($previous)
    }
    finally {
        if ($attached) {
            [void][ClaudeVisualInterop]::AttachThreadInput($currentThread, $targetThread, $false)
        }
    }
    if ([ClaudeVisualInterop]::GetForegroundWindow() -eq $previous) { return "restored" }
    return "failed"
}

function Restore-DesktopInputState($state, [IntPtr]$target, $controlledPoint) {
    # 커서와 포커스를 따로 판단하면 사용자 커서 이동 후 포커스를 빼앗거나,
    # 다른 앱 선택 후 커서만 과거 위치로 되돌릴 수 있다. 어느 쪽이든 바뀌면 둘 다 보존한다.
    if ([ClaudeVisualInterop]::GetForegroundWindow() -ne $target) {
        return [ordered]@{ cursor = "skipped-focus-changed"; focus = "skipped-focus-changed" }
    }
    $current = New-Object ClaudeVisualInterop+POINT
    if (-not [ClaudeVisualInterop]::GetCursorPos([ref]$current)) {
        return [ordered]@{ cursor = "failed-read"; focus = "skipped-input-state-unavailable" }
    }
    $expectedX = if ($null -ne $controlledPoint) { $controlledPoint.X } else { $state.cursorX }
    $expectedY = if ($null -ne $controlledPoint) { $controlledPoint.Y } else { $state.cursorY }
    if ([Math]::Abs($current.X - $expectedX) -gt 3 -or
        [Math]::Abs($current.Y - $expectedY) -gt 3) {
        return [ordered]@{ cursor = "skipped-cursor-changed"; focus = "skipped-cursor-changed" }
    }
    # 커서 조회 중 다른 창으로 이동했을 가능성도 쓰기 직전에 다시 확인한다.
    if ([ClaudeVisualInterop]::GetForegroundWindow() -ne $target) {
        return [ordered]@{ cursor = "skipped-focus-changed"; focus = "skipped-focus-changed" }
    }
    $cursorStatus = "unchanged"
    if ($null -ne $controlledPoint) {
        $moved = [ClaudeVisualInterop]::SetCursorPos($state.cursorX, $state.cursorY)
        if (-not [ClaudeVisualInterop]::GetCursorPos([ref]$current)) {
            return [ordered]@{ cursor = "failed-read"; focus = "skipped-input-state-unavailable" }
        }
        if ($moved -and ($current.X -ne $state.cursorX -or $current.Y -ne $state.cursorY)) {
            return [ordered]@{ cursor = "failed-verify"; focus = "skipped-cursor-changed" }
        }
        $cursorStatus = if ($moved) { "restored" } else { "failed-set" }
    }
    $focusStatus = Restore-ForegroundIfStillTarget $target ([IntPtr]$state.foreground)
    return [ordered]@{ cursor = $cursorStatus; focus = $focusStatus }
}

# 입력 실패 시에도 복원 결과를 알리고 원래 예외가 복원 예외에 가려지지 않도록 한다.
function Complete-DesktopInput($state, [IntPtr]$target, $controlledPoint, $inputError) {
    try { $result = Restore-DesktopInputState $state $target $controlledPoint }
    catch {
        if ($null -eq $inputError) { throw }
        Write-Warning ("Input failed; restore failed: " + $_.Exception.Message)
        return
    }
    if ($null -ne $inputError) { Write-Warning ("Input failed; restore=" + ($result | ConvertTo-Json -Compress)) }
    return $result
}
