#Requires -Version 5.1
<#
  Installs a downloaded G-Empire ERP setup, or puts the previous version back.

  Two folders, and the difference between them is the bug this script used to
  have:

    the program folder  wherever the setup put the exe. Inno's default is
                        %LOCALAPPDATA%\Programs\G-Empire ERP, and this script
                        never assumes it: it takes the path it is given, or reads
                        it back from app-path.txt.
    the state folder    %LOCALAPPDATA%\G-Empire\ERP. Fixed, per user, and never
                        derived from the program folder. The app writes the
                        heartbeat and reads the rollback list at exactly this
                        path (app/lib/main.dart, app/lib/src/updater.dart), so
                        changing it here alone breaks auto-update.

  What is where in the state folder:

    started.txt                 written by the app on its first real screen
    rolled-back-versions.txt    versions that failed on this PC, one per line
    update.log                  every decision this script made, with times
    setup.log                   Inno's own log of the last setup it ran
    last-rollback.txt           why the last automatic rollback happened
    app-path.txt                where the program is installed
    setup-last.exe              the setup that installed the running version
    updates\                    the setup being installed
    previous\previous-setup.exe the setup before that, kept for a rollback
    data\                       the database (the app's, not this script's)

  Called by the app through updater.vbs, so no console window appears:
      updater.ps1 <setup.exe> <path\to\gempire_desktop.exe> update [version]
  Called by rollback.cmd:
      updater.ps1 -Mode rollback

  A working update means the new build writes started.txt once it has shown a
  real screen. If it dies first, or is still up with no screen when the window
  ends, the previous setup is installed again. A build that starts and then
  hangs or draws a blank window is the case a person cannot get out of, and it
  is the reason the heartbeat exists.
#>
param(
  [string]$Setup = '',
  # Optional: when it is missing the program path is read from app-path.txt, the
  # uninstall record, or the default install folder, in that order.
  [string]$ExePath = '',
  [ValidateSet('update', 'rollback')][string]$Mode = 'update',
  # The manifest version being installed, e.g. 1.3.137+1. Used for the log and
  # for the record of a version that failed on this PC.
  [string]$Version = '',
  # Seconds the new version has to show a screen before the update counts as
  # good. 0 turns the watchdog off.
  [int]$WatchSeconds = 120
)

$ErrorActionPreference = 'Stop'

# The state folder. One place, one spelling, never derived from the exe.
$root = Join-Path $env:LOCALAPPDATA 'G-Empire\ERP'
$updates = Join-Path $root 'updates'
$previous = Join-Path $root 'previous'
$previousSetup = Join-Path $previous 'previous-setup.exe'
$setupLast = Join-Path $root 'setup-last.exe'
$appPathFile = Join-Path $root 'app-path.txt'
$heartbeat = Join-Path $root 'started.txt'
$log = Join-Path $root 'update.log'
$marker = Join-Path $root 'last-rollback.txt'
$blocked = Join-Path $root 'rolled-back-versions.txt'
$setupLog = Join-Path $root 'setup.log'

# The uninstall record Inno writes for this AppId (gempire.iss, [Setup] AppId).
$uninstallKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\{8B1F0E52-3C4A-4E7B-9F2D-6A1C5E8D4B37}_is1'

New-Item -ItemType Directory -Force -Path $root, $updates, $previous | Out-Null

function Write-Log([string]$Message) {
  $line = '{0} {1}' -f (Get-Date).ToString('yyyy-MM-dd HH:mm:ss'), $Message
  Add-Content -Path $log -Value $line -Encoding UTF8
}

function Resolve-ExePath {
  if ($ExePath -and (Test-Path $ExePath)) { return $ExePath }
  if (Test-Path $appPathFile) {
    # The installer writes this file; strip a BOM in case it wrote UTF-8, because
    # a path that starts with one does not exist.
    $recorded = ((Get-Content $appPathFile -Raw) -replace '^\uFEFF', '').Trim()
    if ($recorded -and (Test-Path $recorded)) { return $recorded }
  }
  if (Test-Path $uninstallKey) {
    $location = (Get-ItemProperty $uninstallKey -ErrorAction SilentlyContinue).InstallLocation
    if ($location) {
      $candidate = Join-Path $location 'gempire_desktop.exe'
      if (Test-Path $candidate) { return $candidate }
    }
  }
  $fallback = Join-Path $env:LOCALAPPDATA 'Programs\G-Empire ERP\gempire_desktop.exe'
  if (Test-Path $fallback) { return $fallback }
  throw 'The program is not installed where the updater can find it: no app-path.txt, no uninstall record, nothing at the default install folder.'
}

$exePath = Resolve-ExePath
$exeName = Split-Path $exePath -Leaf
$procName = [IO.Path]::GetFileNameWithoutExtension($exeName)
$app = Split-Path $exePath -Parent

function Wait-ForAppToClose([int]$Seconds) {
  $deadline = (Get-Date).AddSeconds($Seconds)
  while ((Get-Date) -lt $deadline) {
    if (-not (Get-Process -Name $procName -ErrorAction SilentlyContinue)) { return $true }
    Start-Sleep -Milliseconds 500
  }
  return $false
}

function Start-App {
  Start-Process -FilePath (Join-Path $app $exeName) -WorkingDirectory $app -PassThru
}

function Run-Setup([string]$Path) {
  Write-Log "running the setup: $Path"
  $p = Start-Process -FilePath $Path `
    -ArgumentList '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/CLOSEAPPLICATIONS', "/LOG=$setupLog" `
    -Wait -PassThru
  # 0 is success; 3010 is "installed, a restart is wanted", which is still an
  # installed build and not something to roll back over.
  if ($p.ExitCode -ne 0 -and $p.ExitCode -ne 3010) {
    Write-Log "the setup exited with $($p.ExitCode); see $setupLog"
    throw "The setup failed with code $($p.ExitCode)."
  }
  Write-Log "setup finished with code $($p.ExitCode)"
}

function Copy-Tree([string]$From, [string]$To) {
  $roboArgs = @($From, $To, '/MIR', '/R:2', '/W:2', '/NFL', '/NDL', '/NJH', '/NJS', '/NP')
  $out = & robocopy @roboArgs
  if ($LASTEXITCODE -ge 8) {
    throw "robocopy $From -> $To failed with exit code $LASTEXITCODE.`n$out"
  }
}

function Invoke-Rollback([string]$Reason) {
  Start-Sleep -Seconds 2
  if (Test-Path $previousSetup) {
    Write-Log "rolling back by installing $previousSetup ($Reason)"
    Run-Setup $previousSetup
    Set-Content -Path $marker -Value ('{0} {1} {2}' -f (Get-Date -Format o), $Version, $Reason) -Encoding ASCII
    Add-Content -Path $blocked -Value $Version -Encoding ASCII
    Start-App | Out-Null
    Write-Log 'rolled back and restarted'
    return
  }
  $programBackup = Join-Path $previous 'program'
  if (Test-Path (Join-Path $programBackup $exeName)) {
    # No setup was ever recorded for the running version: the best that is left
    # is the folder copy taken before the update. It restores the program but not
    # the uninstall record, so say so.
    Write-Log "no previous setup on record; restoring the copied program folder instead ($Reason)"
    Copy-Tree $programBackup $app
    Set-Content -Path $marker -Value ('{0} {1} {2} (folder copy)' -f (Get-Date -Format o), $Version, $Reason) -Encoding ASCII
    Add-Content -Path $blocked -Value $Version -Encoding ASCII
    Start-App | Out-Null
    Write-Log 'restored the copied program folder and restarted'
    return
  }
  Write-Log "nothing to roll back to, leaving the new version in place ($Reason)"
}

Write-Log "start: mode=$Mode exe=$exePath setup=$Setup version=$Version"

if (-not (Wait-ForAppToClose 120)) {
  Write-Log 'the app is still running; giving up without touching anything'
  throw 'G-Empire ERP is still running. Close it and try again.'
}

if ($Mode -eq 'rollback') {
  if (-not (Test-Path $previousSetup)) {
    Write-Log "no previous setup in $previous"
    throw "There is no previous version to go back to (looked in $previous)."
  }
  Run-Setup $previousSetup
  Start-App | Out-Null
  Write-Log 'rolled back by hand to the previous version'
  return
}

if (-not $Setup -or -not (Test-Path $Setup)) { throw "The setup to install is not there: '$Setup'" }

# Keep the setup that installed the running version, so a rollback is always
# possible. setup-last.exe is written by the installer itself (gempire.iss,
# [Code]) on every install, including the very first one, which is what makes
# the first update rollback-able.
if (Test-Path $setupLast) {
  Copy-Item $setupLast $previousSetup -Force
  Write-Log 'kept the setup that installed the running version'
} else {
  Write-Log 'no setup on record for the running version; a rollback would fall back to a folder copy'
  $programBackup = Join-Path $previous 'program'
  if (Test-Path $programBackup) { Remove-Item $programBackup -Recurse -Force }
  Copy-Tree $app $programBackup
}

Get-ChildItem $Setup -ErrorAction SilentlyContinue | Unblock-File -ErrorAction SilentlyContinue
Run-Setup $Setup

# The setup registers itself; this covers a setup that could not.
Copy-Item $Setup $setupLast -Force
if (-not (Test-Path $appPathFile)) {
  Set-Content -Path $appPathFile -Value (Join-Path $app $exeName) -Encoding ASCII
}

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
    # Closed before its first screen with a clean exit: the person shut it. A
    # build that dies by itself does not exit 0.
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
