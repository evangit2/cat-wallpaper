# Install cat-wallpaper on Windows — everything non-technical is handled
# for you in this one file: Python, downloads, errors, and cleanup.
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
# If Python 3 is missing, this script installs it for you (winget
# first, otherwise the official python.org installer — per-user, no
# admin). No other tools are needed and nothing is installed silently.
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
$PythonVersion = '3.13.9'   # pinned; bump together with the URL below

function Write-Step([string]$Msg) { Write-Host "==> $Msg" -ForegroundColor Cyan }
function Write-Ok([string]$Msg)   { Write-Host "    $Msg" -ForegroundColor Green }

function Get-Python {
    # A Microsoft Store stub on PATH also answers to `python` but only
    # opens the Store — so never trust the name alone: run it and check
    # it really prints an interpreter path, with exit code 0.
    foreach ($candidate in @('py', 'python', 'python3')) {
        $cmd = Get-Command $candidate -ErrorAction SilentlyContinue
        if (-not $cmd) { continue }
        try {
            if ($candidate -eq 'py') {
                $out = & py -3 -c "import sys; print(sys.executable)" 2>$null
            } else {
                $out = & $cmd.Source -c "import sys; print(sys.executable)" 2>$null
            }
            if ($LASTEXITCODE -eq 0 -and $out -and (Test-Path ($out.Trim()))) {
                return $out.Trim()
            }
        } catch { }
    }
    # `py` may exist without a default install; look in the standard
    # per-user install locations before assuming Python is absent.
    foreach ($root in @(
        (Join-Path $env:LOCALAPPDATA 'Programs\Python'),
        (Join-Path $env:ProgramFiles 'Python')
    )) {
        if (Test-Path $root) {
            $found = Get-ChildItem $root -Directory -ErrorAction SilentlyContinue |
                Where-Object { $_.Name -like 'Python3*' } |
                Sort-Object Name -Descending |
                Select-Object -First 1
            if ($found) {
                $exe = Join-Path $found.FullName 'python.exe'
                if (Test-Path $exe) { return $exe }
            }
        }
    }
    return $null
}

function Refresh-Path {
    # Pick up PATH changes made by installers in this same session.
    $machine = [Environment]::GetEnvironmentVariable('Path','Machine')
    $user    = [Environment]::GetEnvironmentVariable('Path','User')
    $env:Path = "$machine;$user"
}

function Install-Python {
    # 1) winget (ships with Windows 10/11) — quiet, per-user scope.
    $winget = Get-Command winget -ErrorAction SilentlyContinue
    if ($winget) {
        Write-Step 'Python 3 not found — installing it for you with winget (one-time, please wait)...'
        & winget install -e --id Python.Python.3.13 --scope=user `
            --accept-source-agreements --accept-package-agreements --silent
        if ($LASTEXITCODE -eq 0) {
            Refresh-Path
            $py = Get-Python
            if ($py) { return $py }
            Write-Host '    winget finished but Python is not visible yet; trying the official installer...'
        } else {
            Write-Host "    winget could not install Python (exit $LASTEXITCODE); trying the official installer..."
        }
    } else {
        Write-Step 'Python 3 not found — installing it for you (one-time, please wait)...'
    }

    # 2) Official python.org installer, per-user (no admin needed).
    $url = "https://www.python.org/ftp/python/$PythonVersion/python-$PythonVersion-amd64.exe"
    $tmp = Join-Path $env:TEMP "python-$PythonVersion-amd64.exe"
    try {
        try {
            Invoke-WebRequest -Uri $url -OutFile $tmp -UseBasicParsing
        } catch {
            # Older PowerShell/TLS stacks sometimes need TLS 1.2 forced.
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            Invoke-WebRequest -Uri $url -OutFile $tmp -UseBasicParsing
        }
        if (-not (Test-Path $tmp) -or (Get-Item $tmp).Length -lt 1MB) {
            throw "downloaded installer looks wrong ($tmp)"
        }
        Write-Step 'Running the Python installer (per-user, no admin)...'
        $proc = Start-Process -FilePath $tmp -Wait -PassThru -ArgumentList `
            '/quiet','InstallAllUsers=0','PrependPath=1','Include_launcher=1','Include_test=0'
        if ($proc.ExitCode -ne 0) {
            throw "Python installer exited with code $($proc.ExitCode)"
        }
    } finally {
        Remove-Item $tmp -Force -ErrorAction SilentlyContinue
    }
    Refresh-Path
    return (Get-Python)
}

function Uninstall-Cat {
    param([switch]$PurgeAll)
    schtasks /Delete /TN $TaskName /F 2>$null | Out-Null
    Write-Ok "Removed the daily task '$TaskName'."
    Remove-Item (Join-Path $BinDir 'cat-wallpaper.cmd') -Force -ErrorAction SilentlyContinue
    Remove-Item (Join-Path $BinDir 'cat-wallpaper.py') -Force -ErrorAction SilentlyContinue
    Write-Ok "Removed $BinDir"
    if ($PurgeAll) {
        Remove-Item $InstallDir -Recurse -Force -ErrorAction SilentlyContinue
        Write-Ok "Purged $InstallDir (cats + history)"
    } else {
        Write-Host "    Left your downloaded cats/history in $InstallDir (add -Purge to remove them too)."
    }
    Write-Host '    Your current background was left in place — nothing else was changed.'
}

try {
    if ($Uninstall) {
        Uninstall-Cat -PurgeAll:$Purge
        return
    }

    if ($Stop) {
        schtasks /Change /TN $TaskName /Disable 2>$null | Out-Null
        if ($LASTEXITCODE -ne 0) {
            Write-Host "No daily task named '$TaskName' was found — nothing to stop (already stopped, or never installed)." -ForegroundColor Yellow
            return
        }
        Write-Ok "Stopped the daily cat schedule (task '$TaskName' disabled)."
        Write-Host '    Your cats and settings are untouched. Re-run .\install.ps1 any time to resume.'
        return
    }

    Write-Step 'Checking for Python 3...'
    $Python = Get-Python
    if (-not $Python) {
        $Python = Install-Python
    }
    if (-not $Python) {
        Write-Host ''
        Write-Host 'Sorry — Python 3 could not be installed automatically.' -ForegroundColor Red
        Write-Host 'Please open https://www.python.org/downloads/windows/ and install'
        Write-Host 'Python 3.13 (tick "Add python.exe to PATH" in the installer), then'
        Write-Host 'run this installer again:'
        Write-Host '  irm https://raw.githubusercontent.com/evangit2/cat-wallpaper/main/install.ps1 | iex'
        return
    }
    Write-Ok "Found Python: $Python"

    Write-Step 'Preparing folders...'
    New-Item -ItemType Directory -Force -Path $BinDir, $InstallDir | Out-Null

    # --- obtain the tool (from this checkout if present, else download) ---
    $Here = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
    $LocalSrc = Join-Path $Here 'cat-wallpaper'
    $DestPy = Join-Path $BinDir $ScriptName
    if (Test-Path $LocalSrc) {
        Copy-Item $LocalSrc $DestPy -Force
        Write-Ok 'Copied cat-wallpaper from this folder.'
    } else {
        Write-Step 'Downloading cat-wallpaper...'
        Invoke-WebRequest -Uri "$RepoRaw/cat-wallpaper" -OutFile $DestPy -UseBasicParsing
        Write-Ok 'Downloaded cat-wallpaper.'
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
        Write-Ok "Added $BinDir to your PATH."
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
    schtasks /Create /TN $TaskName /XML $TaskFile /F
    if ($LASTEXITCODE -ne 0) {
        throw "Could not create the daily task (schtasks exit $LASTEXITCODE)."
    }
    Write-Ok "Daily schedule on (09:00 + at every sign-in)."

    if (-not $NoRun) {
        Write-Step "Setting today's cat..."
        & $Python $DestPy
        if ($LASTEXITCODE -ne 0) {
            Write-Host '    (The first cat could not be fetched just now — check your internet connection and run `cat-wallpaper` later. The daily schedule is still installed.)' -ForegroundColor Yellow
        }
    }

    Write-Host ''
    Write-Host 'All done!' -ForegroundColor Green
    Write-Host '  Every day at 9am (and when you sign in) you will get a new cat wallpaper.'
    Write-Host '  Commands for later (open a NEW terminal first):'
    Write-Host '    cat-wallpaper            a brand-new cat, right now'
    Write-Host '    cat-wallpaper --status   what cat is showing today'
    Write-Host '    cat-wallpaper --stop     pause the daily cats (keep everything)'
    Write-Host '    cat-wallpaper --uninstall  remove the daily cats (add --purge to also delete downloaded cats)'
    Write-Host "  Still in this window? Use:  & `"$CmdPath`" --status"
} catch {
    Write-Host ''
    Write-Host "Something went wrong: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host 'Nothing was changed that cannot be undone — just run the installer again:'
    Write-Host '  irm https://raw.githubusercontent.com/evangit2/cat-wallpaper/main/install.ps1 | iex'
    Write-Host 'If it keeps failing, please copy this message into a GitHub issue:'
    Write-Host '  https://github.com/evangit2/cat-wallpaper/issues'
    exit 1
}
