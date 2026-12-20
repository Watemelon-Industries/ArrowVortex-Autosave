# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Watemelon Industries
# Unofficial add-on for ArrowVortex; not affiliated with its developers.
#
# Creates an "ArrowVortex (Autosave)" shortcut that starts ArrowVortex through
# the autosave launcher. Run it once:
#
#   powershell -NoProfile -File .\Install-Shortcut.ps1
#   powershell -NoProfile -File .\Install-Shortcut.ps1 -ExePath "D:\Games\ArrowVortex\ArrowVortex.exe"
#
# By default it looks for ArrowVortex.exe next to this script and puts the
# shortcut on the Desktop and in the ArrowVortex folder.

param(
    [string]$ExePath,
    [switch]$NoDesktop
)

$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$launcher = Join-Path $here 'ArrowVortex-Autosave.ps1'
if (-not (Test-Path $launcher)) { throw "ArrowVortex-Autosave.ps1 not found next to this script." }

if (-not $ExePath) { $ExePath = Join-Path $here 'ArrowVortex.exe' }
if (-not (Test-Path $ExePath)) {
    throw "ArrowVortex.exe not found at '$ExePath'. Pass -ExePath with its location."
}
$ExePath = (Resolve-Path $ExePath).Path
$exeDir = Split-Path -Parent $ExePath

$arguments = "-NoProfile -WindowStyle Hidden -File `"$launcher`""
if ($exeDir -ne $here) { $arguments += " -ExePath `"$ExePath`"" }

$places = @($exeDir)
if (-not $NoDesktop) { $places += [Environment]::GetFolderPath('Desktop') }

$shell = New-Object -ComObject WScript.Shell
foreach ($dir in $places) {
    $path = Join-Path $dir 'ArrowVortex (Autosave).lnk'
    $link = $shell.CreateShortcut($path)
    $link.TargetPath = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $link.Arguments = $arguments
    $link.WorkingDirectory = $exeDir
    $link.IconLocation = "$ExePath,0"
    $link.Description = 'ArrowVortex with autosave'
    $link.Save()
    Write-Host "Created $path"
}
