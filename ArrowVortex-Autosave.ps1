# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Watemelon Industries
# Unofficial add-on for ArrowVortex; not affiliated with its developers.
#
# ArrowVortex autosave launcher
#
# Starts ArrowVortex (or attaches to one that is already running) and presses
# Ctrl+S for you when the open chart has had unsaved changes for a while.
#
# It only saves when it is safe to:
#   * the window title shows unsaved changes (the "*" ArrowVortex adds),
#   * ArrowVortex is the window in front,
#   * you haven't touched the keyboard or mouse for a few seconds,
#   * no mouse button or modifier key is held down.
# A chart started from an audio file is saved next to that audio file
# (ArrowVortex does this itself). If Ctrl+S ever opens a "Save As" dialog
# instead, the dialog is cancelled and autosave waits until you save that
# chart once yourself.
#
# ArrowVortex itself keeps a "<chart>.sm.old" copy of the original file the
# first time it saves after opening, so your pre-session version is kept.
#
# The launcher exits on its own when ArrowVortex closes.

param(
    # Optional chart or audio file to open on start (also what a file dropped
    # on the shortcut arrives as).
    [Parameter(Position = 0)][string]$File,
    [int]$IntervalSeconds = 120,  # How long changes may stay unsaved.
    [int]$IdleSeconds = 3,        # Required quiet time before pressing Ctrl+S.
    # ArrowVortex.exe to start. Defaults to the one next to this script.
    [string]$ExePath
)

$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$exe = if ($ExePath) { $ExePath } else { Join-Path $here 'ArrowVortex.exe' }
$exeDir = Split-Path -Parent $exe
$logPath = Join-Path $here 'ArrowVortex-Autosave.log'
$IntervalSeconds = [Math]::Max(10, $IntervalSeconds)
$IdleSeconds = [Math]::Max(1, $IdleSeconds)

function Write-Log([string]$msg) {
    $line = '{0:yyyy-MM-dd HH:mm:ss}  {1}' -f (Get-Date), $msg
    Add-Content -Path $logPath -Value $line -Encoding UTF8
}

Add-Type -Namespace AvAutosave -Name Win -MemberDefinition @'
[StructLayout(LayoutKind.Sequential)]
public struct LASTINPUTINFO { public uint cbSize; public uint dwTime; }

[DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
[DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint pid);
[DllImport("user32.dll")] public static extern bool GetLastInputInfo(ref LASTINPUTINFO info);
[DllImport("user32.dll")] public static extern short GetAsyncKeyState(int vKey);
[DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetClassName(IntPtr hWnd, System.Text.StringBuilder name, int max);
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(IntPtr hWnd, System.Text.StringBuilder text, int max);
[DllImport("kernel32.dll")] public static extern uint GetTickCount();

public static double IdleSeconds() {
    LASTINPUTINFO i = new LASTINPUTINFO();
    i.cbSize = (uint)Marshal.SizeOf(i);
    if (!GetLastInputInfo(ref i)) return 0;
    return unchecked(GetTickCount() - i.dwTime) / 1000.0;
}

public static bool AnyHeld() {
    // Mouse buttons, Shift, Ctrl, Alt, both Windows keys.
    int[] keys = { 0x01, 0x02, 0x04, 0x10, 0x11, 0x12, 0x5B, 0x5C };
    foreach (int k in keys) if ((GetAsyncKeyState(k) & 0x8000) != 0) return true;
    return false;
}

public static void Tap(byte vk, bool ctrl) {
    const uint UP = 0x0002;
    if (ctrl) keybd_event(0x11, 0, 0, UIntPtr.Zero);
    keybd_event(vk, 0, 0, UIntPtr.Zero);
    keybd_event(vk, 0, UP, UIntPtr.Zero);
    if (ctrl) keybd_event(0x11, 0, UP, UIntPtr.Zero);
}

public static string ClassOf(IntPtr h) {
    var sb = new System.Text.StringBuilder(256); GetClassName(h, sb, 256); return sb.ToString();
}
public static string TitleOf(IntPtr h) {
    var sb = new System.Text.StringBuilder(512); GetWindowText(h, sb, 512); return sb.ToString();
}
public static uint PidOf(IntPtr h) { uint p; GetWindowThreadProcessId(h, out p); return p; }
'@

$W = [AvAutosave.Win]

# Attach to a running ArrowVortex, or start one.
$proc = Get-Process -Name ArrowVortex -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $proc) {
    if (-not (Test-Path $exe)) {
        Write-Log "ArrowVortex.exe not found at $exe (put this script next to it, or pass -ExePath)."
        throw "ArrowVortex.exe not found: $exe"
    }
    $startArgs = @{ FilePath = $exe; WorkingDirectory = $exeDir; PassThru = $true }
    if ($File) { $startArgs.ArgumentList = '"' + $File + '"' }
    $proc = Start-Process @startArgs
    Write-Log "Started ArrowVortex (pid $($proc.Id)); autosave every ${IntervalSeconds}s of unsaved changes."
} else {
    Write-Log "Attached to running ArrowVortex (pid $($proc.Id)); autosave every ${IntervalSeconds}s of unsaved changes."
}

$avPid = [uint32]$proc.Id
$mainHwnd = [IntPtr]::Zero
$dirtySince = $null
$blockedTitle = $null   # Title of a never-saved chart; skip it until it changes.

while (-not $proc.HasExited) {
    Start-Sleep -Milliseconds 500
    $proc.Refresh()
    if ($proc.HasExited) { break }

    if ($proc.MainWindowHandle -ne [IntPtr]::Zero) { $mainHwnd = $proc.MainWindowHandle }
    if ($mainHwnd -eq [IntPtr]::Zero) { continue }

    $title = $W::TitleOf($mainHwnd)
    $dirty = $title.Contains('*')

    if (-not $dirty) { $dirtySince = $null; $blockedTitle = $null; continue }
    if ($null -eq $dirtySince) { $dirtySince = Get-Date }
    if ($blockedTitle -and $title -eq $blockedTitle) { continue }
    if (((Get-Date) - $dirtySince).TotalSeconds -lt $IntervalSeconds) { continue }

    # Safe moment? ArrowVortex's main window in front, user idle, nothing held.
    $fg = $W::GetForegroundWindow()
    if ($fg -ne $mainHwnd) { continue }
    if ($W::IdleSeconds() -lt $IdleSeconds) { continue }
    if ($W::AnyHeld()) { continue }

    $W::Tap(0x53, $true)   # Ctrl+S

    # Wait for the result: title loses "*", or a Save As dialog pops up.
    $saved = $false
    for ($i = 0; $i -lt 20; $i++) {
        Start-Sleep -Milliseconds 150
        if (-not $W::TitleOf($mainHwnd).Contains('*')) { $saved = $true; break }
        $fg = $W::GetForegroundWindow()
        if ($fg -ne $mainHwnd -and $W::PidOf($fg) -eq $avPid -and $W::ClassOf($fg) -eq '#32770') {
            $W::Tap(0x1B, $false)   # Escape: cancel the Save As dialog.
            $blockedTitle = $title
            Write-Log "Chart has never been saved; cancelled Save As. Autosave resumes after you save it once."
            break
        }
    }

    if ($saved) {
        Write-Log "Autosaved: $title"
        $dirtySince = $null
    } elseif (-not $blockedTitle) {
        # Probably typing in a text box or a dialog had focus; retry shortly.
        Write-Log "Ctrl+S had no effect (text box or dialog focused?); will retry."
        $dirtySince = (Get-Date).AddSeconds(-$IntervalSeconds + 15)
    }
}

Write-Log 'ArrowVortex closed; autosave launcher exiting.'
