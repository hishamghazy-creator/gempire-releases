#Requires -Version 5.1
<#
  Replaces the installed G-EMPIRE ERP with a downloaded package, or puts the
  previous version back.

  This script is never run from the folder it replaces: it lives in
  %LOCALAPPDATA%\G-EMPIRE, the app lives in %LOCALAPPDATA%\G-EMPIRE\app.

  Called by the app (through updater.vbs, so no console window appears) with:
      updater.ps1 <package.zip> <path\to\gempire_desktop.exe> update [version]
  Called by rollback.cmd with:
      updater.ps1 -ExePath <exe> -Mode rollback

  What counts as a working update: the new build writes
  %LOCALAPPDATA%\G-EMPIRE\started.txt once it has shown a real screen (the app
  does that on its first frame, never on the loading spinner). If the new build
  dies first, or is still up but has shown no screen when the window closes, the
  previous version goes back. A build that starts and then hangs or draws a
  blank window is the case a person cannot get out of, and it is the reason the
  heartbeat exists at all.

  Everything it decides is written to %LOCALAPPDATA%\G-EMPIRE\update.log.
#>
param(
  [string]$Zip = '',
  [Parameter(Mandatory = $true)][string]$ExePath,
  [ValidateSet('update', 'rollback')][string]$Mode = 'update',
  # The manifest version being installed, e.g. 1.3.137+1. Only used for the log
  # and the record of a version that failed on this PC.
  [string]$Version = '',
  # Seconds the new version has to show a screen before the update counts as
  # good. 0 turns the watchdog off.
  [int]$WatchSeconds = 120
)

$ErrorActionPreference = 'Stop'

$exeName = Split-Path $ExePath -Leaf
$procName = [IO.Path]::GetFileNameWithoutExtension($exeName)
$app = Split-Path $ExePath -Parent
$root = Split-Path $app -Parent
$previous = Join-Path $root 'app.previous'
$stage = Join-Path $root 'app.new'
$heartbeat = Join-Path $root 'started.txt'
$log = Join-Path $root 'update.log'
$marker = Join-Path $root 'last-rollback.txt'
$blocked = Join-Path $root 'rolled-back-versions.txt'

function Write-Log([string]$Message) {
  $line = '{0} {1}' -f (Get-Date).ToString('yyyy-MM-dd HH:mm:ss'), $Message
  Add-Content -Path $log -Value $line -Encoding UTF8
}

function Wait-ForAppToClose([int]$Seconds) {
  $deadline = (Get-Date).AddSeconds($Seconds)
  while ((Get-Date) -lt $deadline) {
    if (-not (Get-Process -Name $procName -ErrorAction SilentlyContinue)) { return $true }
    Start-Sleep -Milliseconds 500
  }
  return $false
}

function Copy-Tree([string]$From, [string]$To) {
  # robocopy ships with every Windows. Exit codes below 8 are success; 8 and
  # above mean files could not be copied.
  $roboArgs = @($From, $To, '/MIR', '/R:2', '/W:2', '/NFL', '/NDL', '/NJH', '/NJS', '/NP')
  $out = & robocopy @roboArgs
  if ($LASTEXITCODE -ge 8) {
    throw "robocopy $From -> $To failed with exit code $LASTEXITCODE.`n$out"
  }
}

function Start-App {
  Start-Process -FilePath (Join-Path $app $exeName) -WorkingDirectory $app -PassThru
}

function Invoke-Rollback([string]$Reason) {
  if (-not (Test-Path (Join-Path $previous $exeName))) {
    Write-Log "nothing to roll back to, leaving the new version in place ($Reason)"
    return
  }
  Start-Sleep -Seconds 2
  Copy-Tree $previous $app
  Set-Content -Path $marker -Value ('{0} {1} {2}' -f (Get-Date -Format o), $Version, $Reason) -Encoding ASCII
  # So the app does not quietly install the same build on this PC again. It
  # still lets a person choose it by hand.
  Add-Content -Path $blocked -Value $Version -Encoding ASCII
  Write-Log "rolled back to the previous version ($Reason)"
  Start-App | Out-Null
}

Write-Log "start: mode=$Mode exe=$ExePath zip=$Zip version=$Version"

if (-not (Wait-ForAppToClose 120)) {
  Write-Log 'the app is still running; giving up without touching anything'
  throw 'G-EMPIRE ERP is still running. Close it and try again.'
}

if ($Mode -eq 'rollback') {
  # The version being replaced is kept as its own setup file, so going back is
  # installing that setup - the same path an install takes, not a folder swap
  # that could leave a mixture of two builds behind.
  $previousSetup = Join-Path $previous 'previous-setup.exe'
  if (Test-Path $previousSetup) {
    Write-Log "rolling back by installing $previousSetup"
    $rb = Start-Process -FilePath $previousSetup -ArgumentList '/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART','/CLOSEAPPLICATIONS' -Wait -PassThru
    if ($rb.ExitCode -ne 0) { throw "the previous setup exited with $($rb.ExitCode)" }
    Write-Log 'rolled back to the previous version'
    Start-App | Out-Null
    return
  }
  if (-not (Test-Path (Join-Path $previous $exeName))) {
    Write-Log "no previous version in $previous"
    throw "There is no previous version to go back to (looked in $previous)."
  }
  Copy-Tree $previous $app
  Write-Log 'rolled back to the previous version'
  Start-App | Out-Null
  return
}

if (-not $Zip -or -not (Test-Path $Zip)) { throw "The setup to install is not there: '$Zip'" }

# The package is the setup itself. Inno replaces the installed program in place
# and writes its own uninstall record, which is what "installed like any other
# program" means; there is no folder for us to swap.
#
# Keep the setup of the version being replaced first, so a rollback is always
# possible even though this run is about to overwrite the program.
if (Test-Path (Join-Path $app $exeName)) {
  if (Test-Path $previous) { Remove-Item $previous -Recurse -Force }
  New-Item -ItemType Directory -Force -Path $previous | Out-Null
  $current = Get-ChildItem $root -Filter 'setup-*.exe' -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending | Select-Object -First 1
  if ($current) {
    Copy-Item $current.FullName (Join-Path $previous 'previous-setup.exe') -Force
    Write-Log "kept the setup that installed the running version: $($current.Name)"
  } else {
    Write-Log 'no earlier setup was found to keep; a rollback would have to reinstall by hand'
  }
}

Get-ChildItem $Zip -ErrorAction SilentlyContinue | Unblock-File -ErrorAction SilentlyContinue

$setupLog = Join-Path $root 'setup.log'
Write-Log "running the setup: $Zip"
$installed = Start-Process -FilePath $Zip `
  -ArgumentList '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/CLOSEAPPLICATIONS', "/LOG=$setupLog" `
  -Wait -PassThru
if ($installed.ExitCode -ne 0) {
  Write-Log "the setup exited with $($installed.ExitCode); see $setupLog"
  throw "The setup failed with code $($installed.ExitCode). The version that was running is untouched."
}
Write-Log "setup finished with code 0"

# Keep the setup that just ran, so the next update can roll back to this build.
Copy-Item $Zip (Join-Path $root 'setup-last.exe') -Force

if (-not $Version) {
  try { $Version = (Get-Item (Join-Path $app $exeName)).VersionInfo.FileVersion } catch { $Version = 'unknown' }
}

# A heartbeat left by the version that was running a minute ago proves nothing.
Remove-Item $heartbeat -Force -ErrorAction SilentlyContinue

$p = Start-App
Write-Log "started $exeName $Version (pid $($p.Id)); waiting for its first screen"
if ($WatchSeconds -le 0) { return }

$deadline = (Get-Date).AddSeconds($WatchSeconds)
$showedScreen = $false
while ((Get-Date) -lt $deadline) {
  if (Test-Path $heartbeat) { $showedScreen = $true; break }
  if ($p.HasExited) { break }
  Start-Sleep -Milliseconds 500
}

if ($showedScreen) {
  Write-Log 'the new version showed a screen: update accepted'
  Remove-Item $marker -Force -ErrorAction SilentlyContinue
  return
}

if ($p.HasExited) {
  $code = -1
  try { $code = $p.ExitCode } catch { }
  if ($code -eq 0) {
    # Closed before its first screen with a clean exit: the person shut it, or
    # it never got that far. Rolling back here would punish a quick close, and
    # a build that dies by itself does not exit 0.
    Write-Log 'closed before its first screen with exit code 0: not rolled back'
    return
  }
  Write-Log "exited before its first screen with code $code"
  Invoke-Rollback "exited with code $code before showing a screen"
  return
}

# Still running, never showed a screen: a blank or hung window. Close it and put
# the previous version back, which is what the person would have to ask for
# anyway.
Write-Log "no screen within $WatchSeconds s; closing it and rolling back"
try { $p.Kill() } catch { }
try { $p.WaitForExit(15000) | Out-Null } catch { }
Invoke-Rollback "showed no screen within $WatchSeconds s"
