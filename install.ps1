# Install cat-wallpaper on Windows (native, no admin needed).
#
# Super easy one-liner (PowerShell):
#   irm https://raw.githubusercontent.com/evangit2/cat-wallpaper/main/install.ps1 | iex
#
# From a checkout:
#   .\install.ps1                 install + enable daily task + set today's cat
#   .\install.ps1 -NoRun          install only, don't set a cat yet
#   .\install.ps1 -Uninstall      remove the Scheduled Task (stops daily cats)
#   .\install.ps1 -Uninstall -Purge  also delete downloaded cats + history
#   .\install.ps1 -Stop           pause the daily schedule (task disabled)
#
# Safe to re-run. Python 3 stdlib only. If `python` isn't on PATH the
# script tells you how to install it and stops (it never uses sudo/admin).
[CmdletBinding()]
param(
    [switch]$NoRun,
    [switch]$Uninstall,
    [switch]$Purge,
    [switch]$Stop
)
$ErrorActionPreference = 'Stop'

$RepoRaw = 'https://raw.githubusercontent.com/evangit2/cat-wallpaper/main'
$InstallDir = Join-Path $env:LOCALAPPDATA 'cat-wallpaper'
$BinDir = Join-Path $env:LOCALAPPDATA 'Programs\cat-wallpaper'
$TaskName = 'cat-wallpaper'
$ScriptName = 'cat-wallpaper.py'
$CmdName = 'cat-wallpaper.cmd'

function Get-Python {
    # Prefer the `py` launcher (always finds a real install), then python.
    $py = Get-Command py -ErrorAction SilentlyContinue
    if ($py) {
        try {
            $out = & py -3 -c "import sys; print(sys.executable)" 2>$null
            if ($out) { return $out.Trim() }
        } catch {}
    }
    $python = Get-Command python -ErrorAction SilentlyContinue
    if ($python) { return $python.Source }
    $python3 = Get-Command python3 -ErrorAction SilentlyContinue
    if ($python3) { return $python3.Source }
    return $null
}

function Uninstall-Cat {
    param([switch]$PurgeAll)
    schtasks /Delete /TN $TaskName /F 2>$null | Out-Null
    Write-Host "Removed Scheduled Task '$TaskName'."
    Remove-Item (Join-Path $BinDir 'cat-wallpaper.cmd') -Force -ErrorAction SilentlyContinue
    Remove-Item (Join-Path $BinDir 'cat-wallpaper.py') -Force -ErrorAction SilentlyContinue
    Write-Host "Removed $BinDir"
    if ($PurgeAll) {
        Remove-Item $InstallDir -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host "Purged $InstallDir (cats + history)"
    } else {
        Write-Host "Left downloaded cats/history in $InstallDir (use -Purge to remove them too)."
    }
    Write-Host 'Your current background image was left in place.'
}

if ($Uninstall) {
    Uninstall-Cat -PurgeAll:$Purge
    return
}

if ($Stop) {
    schtasks /Change /TN $TaskName /Disable
    Write-Host "Stopped daily schedule (task '$TaskName' disabled)."
    Write-Host "Re-enable with: schtasks /Change /TN $TaskName /Enable"
    Write-Host "  or run: .\install.ps1"
    return
}

# --- find Python ---
$Python = Get-Python
if (-not $Python) {
    Write-Host 'cat-wallpaper: Python 3 not found on PATH.' -ForegroundColor Yellow
    Write-Host 'Install it one of these ways, then re-run this one-liner:'
    Write-Host '  winget install Python.Python.3.13'
    Write-Host '  # or: https://www.python.org/downloads/windows/  (tick "Add python.exe to PATH")'
    Write-Host '  # or, if the Microsoft Store stub hijacks `python`: install from python.org above.'
    return
}

New-Item -ItemType Directory -Force -Path $BinDir, $InstallDir | Out-Null

# --- obtain the tool (from this checkout if present, else download) ---
$Here = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
$LocalSrc = Join-Path $Here 'cat-wallpaper'
$DestPy = Join-Path $BinDir $ScriptName
if (Test-Path $LocalSrc) {
    Copy-Item $LocalSrc $DestPy -Force
} else {
    Write-Host 'Downloading cat-wallpaper...'
    Invoke-WebRequest -Uri "$RepoRaw/cat-wallpaper" -OutFile $DestPy -UseBasicParsing
}

# --- launcher so `cat-wallpaper` works from any prompt ---
$CmdPath = Join-Path $BinDir $CmdName
@"
@echo off
"$Python" "$DestPy" %*
"@ | Set-Content -Path $CmdPath -Encoding Ascii

# Add to the *user* PATH (no admin) so new terminals find it.
$userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
if (($userPath -split ';') -notcontains $BinDir) {
    [Environment]::SetEnvironmentVariable('Path', ($userPath.TrimEnd(';') + ';' + $BinDir), 'User')
    Write-Host "Added $BinDir to your user PATH (open a new terminal to use it)."
}

# --- install the daily Scheduled Task (09:00 + at logon; --daily dedupes) ---
$PythonW = Join-Path (Split-Path $Python) 'pythonw.exe'
$Launcher = if (Test-Path $PythonW) { $PythonW } else { $Python }
$ActionArgs = "`"$DestPy`" --daily"
$TaskXml = @"
<?xml version="1.0" encoding="UTF-16"?>
<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">
  <RegistrationInfo>
    <Description>Daily random high-res cat wallpaper (Pexels)</Description>
  </RegistrationInfo>
  <Triggers>
    <CalendarTrigger>
      <StartBoundary>2025-01-01T09:00:00</StartBoundary>
      <Enabled>true</Enabled>
      <ScheduleByDay><DaysInterval>1</DaysInterval></ScheduleByDay>
    </CalendarTrigger>
    <LogonTrigger><Enabled>true</Enabled></LogonTrigger>
  </Triggers>
  <Principals>
    <Principal id="Author">
      <LogonType>InteractiveToken</LogonType>
      <RunLevel>LeastPrivilege</RunLevel>
    </Principal>
  </Principals>
  <Settings>
    <MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy>
    <DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>
    <StopIfGoingOnBatteries>false</StopIfGoingOnBatteries>
    <StartWhenAvailable>true</StartWhenAvailable>
    <RunOnlyIfNetworkAvailable>true</RunOnlyIfNetworkAvailable>
    <Enabled>true</Enabled>
    <Hidden>false</Hidden>
    <ExecutionTimeLimit>PT10M</ExecutionTimeLimit>
    <Priority>7</Priority>
  </Settings>
  <Actions Context="Author">
    <Exec>
      <Command>$Launcher</Command>
      <Arguments>$ActionArgs</Arguments>
    </Exec>
  </Actions>
</Task>
"@
$TaskFile = Join-Path $InstallDir 'cat-wallpaper-task.xml'
$TaskXml | Set-Content -Path $TaskFile -Encoding Unicode
schtasks /Create /TN $TaskName /XML $TaskFile /F | Out-Null
if ($LASTEXITCODE -ne 0) {
    throw "schtasks failed (exit $LASTEXITCODE). Task file: $TaskFile"
}
Write-Host "Installed Scheduled Task '$TaskName' (daily 09:00 + at logon)."

if (-not $NoRun) {
    & $Python $DestPy
}

Write-Host ''
Write-Host 'Done. Manual commands (open a NEW terminal after install):'
Write-Host '  cat-wallpaper              new random cat now'
Write-Host '  cat-wallpaper --status     show current cat'
Write-Host '  cat-wallpaper --stop       pause the daily schedule'
Write-Host '  cat-wallpaper --uninstall  remove the daily task (add --purge to also delete cats)'
Write-Host '  # still in this terminal? use the full path:'
Write-Host "  & `"$CmdPath`" --status"
