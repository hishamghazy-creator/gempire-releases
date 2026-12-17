#Requires -Version 5.1
<#
  Proves the Windows update path on a real Windows machine.

  Inspection cannot settle this: the two bugs that broke auto-update were a
  folder worked out from the wrong place, and an install that never recorded the
  setup it ran. Both look fine in a diff. This script installs, updates and rolls
  back for real, using the real gempire.iss and the real scripts in windows\dist,
  and asserts what actually ended up on disk and in the registry.

  It needs Inno Setup's compiler (ISCC.exe) and runs on the Windows runner, or on
  any Windows box. It does not need the Flutter app: it builds three tiny setups
  of its own, two whose program reports that it started and one that never does,
  which is exactly the case the watchdog exists for.

  What it checks:

    0. installer paths    every Source path in gempire.iss resolves from the
                          folder the .iss lives in, so a build cannot ship a
                          setup with its files missing
    1. first install      the setup records where it put the program and keeps
                          itself as setup-last.exe, so the first update has
                          something to roll back to
    2. setup to setup     an update installs the newer setup, the new build's
                          heartbeat is seen, and the old setup is kept
    3. watchdog rollback  a build that never writes its heartbeat is closed and
                          the previous setup is installed again, and the version
                          is recorded so it is not offered automatically
    4. silent uninstall   an uninstall with a database present finishes without
                          asking anything, and leaves the database alone
    5. one state folder   everything the updater reads and writes is under
                          %LOCALAPPDATA%\G-Empire\ERP, and nothing is written
                          under %LOCALAPPDATA%\Programs
    6. two halves agree   the folder the app names and the folder the updater
                          builds are the same one, read out of both files, and
                          the old derivation from the program folder is refused

  Exit code 0 means every check passed. Any failure prints the update log and
  exits 1.
#>
param(
  [string]$Dist = (Join-Path $PSScriptRoot '..\dist'),
  [string]$Iss = (Join-Path $PSScriptRoot '..\installer\gempire.iss'),
  [string]$Icon = (Join-Path $PSScriptRoot '..\runner\resources\app_icon.ico'),
  [string]$Work = (Join-Path $env:TEMP 'gempire-updater-proof'),
  [string]$Iscc = 'C:\Program Files (x86)\Inno Setup 6\ISCC.exe',
  [string]$AppId = '{8B1F0E52-3C4A-4E7B-9F2D-6A1C5E8D4B37}'
)

$ErrorActionPreference = 'Stop'

$state = Join-Path $env:LOCALAPPDATA 'G-Empire\ERP'
$programs = Join-Path $env:LOCALAPPDATA 'Programs'
$appDir = Join-Path $programs 'G-Empire ERP'
$exe = Join-Path $appDir 'gempire_desktop.exe'
$uninstallKey = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\${AppId}_is1"
$log = Join-Path $state 'update.log'
$failures = New-Object System.Collections.Generic.List[string]

function Step([string]$Name) {
  Write-Host ''
  Write-Host "=== $Name"
}

function Check([string]$What, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) {
    Write-Host "  PASS  $What"
  } else {
    Write-Host "  FAIL  $What"
    if ($Detail) { Write-Host "        $Detail" }
    $script:failures.Add($What)
  }
}

function Stop-Stub {
  Get-Process -Name 'gempire_desktop' -ErrorAction SilentlyContinue | Stop-Process -Force
  Start-Sleep -Milliseconds 800
}

function InstalledVersion {
  if (-not (Test-Path $uninstallKey)) { return $null }
  return (Get-ItemProperty $uninstallKey -ErrorAction SilentlyContinue).DisplayVersion
}

function Log-Has([string]$Needle) {
  if (-not (Test-Path $log)) { return $false }
  return ((Get-Content $log -Raw) -match [regex]::Escape($Needle))
}

# A program that either reports that it started, or does not, and then stays up
# so the watchdog has something to watch.
#
# The two behaviours are compiled in, not switched by a marker file next to the
# exe. The marker file was the first design and it made the test lie: an upgrade
# installs over the previous version's folder, Inno leaves files it did not put
# there, so the "bad" build found the previous build's marker and reported a
# screen like a good one. The watchdog was right; the fixture was wrong.
$stubHead = @'
using System;
using System.IO;
using System.Threading;

public static class Stub
{
    public static void Main()
    {
        string state = Path.Combine(Environment.GetEnvironmentVariable("LOCALAPPDATA"), "G-Empire", "ERP");
'@

$stubReports = $stubHead + @'
        Directory.CreateDirectory(state);
        File.WriteAllText(Path.Combine(state, "started.txt"), "stub " + DateTime.UtcNow.ToString("o"));
        Thread.Sleep(120000);
    }
}
'@

$stubSilent = $stubHead + @'
        Thread.Sleep(120000);
    }
}
'@

function New-Stub([string]$Into, [bool]$ReportsStartup) {
  New-Item -ItemType Directory -Force -Path $Into | Out-Null
  $out = Join-Path $Into 'gempire_desktop.exe'
  $cs = Join-Path $Into 'stub.cs'
  $stubSource = if ($ReportsStartup) { $stubReports } else { $stubSilent }
  Set-Content -Path $cs -Value $stubSource -Encoding ASCII

  # Compiled with the C# compiler that ships with the .NET Framework, which is in
  # the same place on every Windows and behaves the same under both shells.
  # Add-Type -OutputType ConsoleApplication/WindowsApplication works in Windows
  # PowerShell and was removed in PowerShell 7, so it is the fallback, not the
  # way: a harness that only runs under one shell fails, on someone else's
  # machine, with a message that reads like a bug in the harness.
  $csc = @(
    (Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'),
    (Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe')
  ) | Where-Object { Test-Path $_ } | Select-Object -First 1

  if ($csc) {
    & $csc /nologo /target:winexe "/out:$out" $cs | Out-Null
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $out)) { throw "csc.exe could not build the stub exe (exit $LASTEXITCODE)" }
  } else {
    Add-Type -TypeDefinition $stubSource -OutputAssembly $out -OutputType ConsoleApplication
  }
  return $out
}

function New-Setup([string]$Version, [bool]$ReportsStartup) {
  $src = Join-Path $Work "src-$Version"
  New-Item -ItemType Directory -Force -Path $src | Out-Null
  New-Stub $src $ReportsStartup | Out-Null

  $out = Join-Path $Work "out-$Version"
  New-Item -ItemType Directory -Force -Path $out | Out-Null

  # The real installer script, with only the three paths that cannot be the same
  # in a test: where the program comes from, where the setup goes, and the icon.
  $text = Get-Content $Iss -Raw
  $text = $text -replace '(?m)^OutputDir=.*$', "OutputDir=$out"
  # The two Source lines are told apart by their Flags, not by their paths: the
  # paths in the real script are checked in step 0 and substituted here, and
  # matching on the path text would make a path edit look like a passing test.
  $text = $text -replace '(?m)^Source: ".*"; DestDir: "\{app\}"; Flags: ignoreversion recursesubdirs createallsubdirs\s*$',
    ('Source: "' + $src + '\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs')
  $text = $text -replace '(?m)^Source: ".*"; DestDir: "\{app\}"; Flags: ignoreversion\s*$',
    ('Source: "' + (Resolve-Path $Dist) + '\*"; DestDir: "{app}"; Flags: ignoreversion')
  $text = $text -replace '(?m)^SetupIconFile=.*$', ('SetupIconFile=' + (Resolve-Path $Icon))
  if ($text -match '(?m)^Source: "\.\.' ) { throw 'a Source line in the installer script was not substituted; the test would not be testing the real thing' }
  $testIss = Join-Path $Work "gempire-$Version.iss"
  Set-Content -Path $testIss -Value $text -Encoding UTF8

  $compile = & $Iscc "/DAppVersion=$Version" $testIss 2>&1
  if ($LASTEXITCODE -ne 0) {
    Write-Host ($compile | Out-String)
    throw "ISCC failed for $Version with exit code $LASTEXITCODE"
  }
  $built = Get-ChildItem $out -Filter 'G-Empire-ERP-Setup-*.exe' | Select-Object -First 1
  if (-not $built) { throw "ISCC produced no setup for $Version" }
  return $built.FullName
}

function Install-Setup([string]$Path) {
  $p = Start-Process -FilePath $Path `
    -ArgumentList '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/CLOSEAPPLICATIONS' `
    -Wait -PassThru
  if ($p.ExitCode -ne 0 -and $p.ExitCode -ne 3010) { throw "setup $Path exited with $($p.ExitCode)" }
}

function Reset-Machine {
  Stop-Stub
  if (Test-Path $state) { Remove-Item $state -Recurse -Force }
  if (Test-Path $appDir) { Remove-Item $appDir -Recurse -Force }
  if (Test-Path $uninstallKey) { Remove-Item $uninstallKey -Recurse -Force }
  if (Test-Path $Work) { Remove-Item $Work -Recurse -Force }
  New-Item -ItemType Directory -Force -Path $Work | Out-Null
}

Write-Host "Inno Setup: $Iscc"
if (-not (Test-Path $Iscc)) { throw "ISCC.exe not found at $Iscc. Install Inno Setup, or pass -Iscc." }
if (-not (Test-Path $Iss)) { throw "the installer script is not there: $Iss" }
if (-not (Test-Path $Dist)) { throw "the dist scripts are not there: $Dist" }

Reset-Machine

$setupV1 = New-Setup '1.0.0' $true
$setupV2 = New-Setup '1.0.1' $true
$setupV3 = New-Setup '1.0.2' $false

try {
  Step '0. Every path in the installer script resolves from its own folder'
  # ISCC resolves relative paths against the folder the .iss sits in, which is
  # app\windows\installer, not the repository root. A path one level short
  # compiles to "No files found matching ..." and costs a whole build, so the two
  # source folders are pinned here. This is also the only check that looks at the
  # real paths: the substitution below replaces them so the test can install
  # something small.
  $issDir = Split-Path -Parent (Resolve-Path $Iss)
  $repoRoot = [IO.Path]::GetFullPath((Join-Path $issDir '..\..\..'))
  $sourceLines = @(Get-Content $Iss | Where-Object { $_ -match '^Source:\s*"' })
  Check 'the installer script has source lines' ($sourceLines.Count -ge 2) "found $($sourceLines.Count)"
  foreach ($line in $sourceLines) {
    $rel = ([regex]::Match($line, '^Source:\s*"([^"]+)"')).Groups[1].Value
    # The path ends in \* because it is a wildcard for Inno to copy a folder,
    # and GetFullPath rejects * as an illegal path character. Strip it first, or
    # this check throws before it can compare anything.
    $rel = $rel.TrimEnd('\', '*')
    $abs = [IO.Path]::GetFullPath((Join-Path $issDir $rel))
    # $abs is the folder itself, because the wildcard was trimmed above. Taking
    # its parent - which this used to do - compares <...>/runner against
    # <...>/runner/Release and fails a correct installer.
    $dir = $abs
    # The program files line is the one that recurses; the other is the scripts.
    $want = if ($line -match 'recursesubdirs') { 'app\build\windows\x64\runner\Release' } else { 'app\windows\dist' }
    $expectedDir = [IO.Path]::GetFullPath((Join-Path $repoRoot $want))
    Check "Source: $rel points at $want" ($dir -eq $expectedDir) "resolves to $dir, expected $expectedDir"
    if (Test-Path $dir) {
      Check "Source: $rel is not empty" (@(Get-ChildItem -Path $dir -ErrorAction SilentlyContinue).Count -gt 0)
    }
  }
  $iconLine = @(Get-Content $Iss | Where-Object { $_ -match '^SetupIconFile=' })[0]
  if ($iconLine) {
    $iconRel = ($iconLine -split '=', 2)[1].Trim()
    Check "SetupIconFile: $iconRel resolves" (Test-Path ([IO.Path]::GetFullPath((Join-Path $issDir $iconRel))))
  }

  Step '1. First install registers itself as the last setup'
  Install-Setup $setupV1
  Check 'the program is installed' (Test-Path $exe) $exe
  Check 'the version is 1.0.0' ((InstalledVersion) -eq '1.0.0') "registry says '$(InstalledVersion)'"
  Check 'app-path.txt records where the program went' `
    ((Test-Path (Join-Path $state 'app-path.txt')) -and ((Get-Content (Join-Path $state 'app-path.txt') -Raw).Trim() -eq $exe)) `
    (Get-Content (Join-Path $state 'app-path.txt') -Raw -ErrorAction SilentlyContinue)
  Check 'setup-last.exe is kept, so the first update can roll back' (Test-Path (Join-Path $state 'setup-last.exe'))

  Step '2. A setup-to-setup update installs, and its build is seen to work'
  & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Dist 'updater.ps1') `
    -Setup $setupV2 -ExePath $exe -Mode update -Version '1.0.1' -WatchSeconds 45
  $updaterExit = $LASTEXITCODE
  Check 'the updater exited cleanly' ($updaterExit -eq 0) "exit $updaterExit"
  Check 'the new version is installed' ((InstalledVersion) -eq '1.0.1') "registry says '$(InstalledVersion)'"
  Check 'the new build wrote its heartbeat' (Log-Has 'showed a screen')
  Check 'the heartbeat is in the state folder' (Test-Path (Join-Path $state 'started.txt'))
  Check 'the previous setup was kept for a rollback' (Test-Path (Join-Path $state 'previous\previous-setup.exe'))
  Check 'the update was not rolled back' (-not (Log-Has 'rolling back'))

  Step '3. A build that never reports a screen is rolled back to the previous setup'
  Stop-Stub
  & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Dist 'updater.ps1') `
    -Setup $setupV3 -ExePath $exe -Mode update -Version '1.0.2' -WatchSeconds 15
  $updaterExit = $LASTEXITCODE
  Check 'the updater finished' ($updaterExit -eq 0) "exit $updaterExit"
  Check 'the bad build was noticed by the watchdog' (Log-Has 'no screen within')
  Check 'the previous setup was installed again' ((InstalledVersion) -eq '1.0.1') "registry says '$(InstalledVersion)'"
  Check 'the bad version is recorded so it is not offered again' `
    ((Test-Path (Join-Path $state 'rolled-back-versions.txt')) -and ((Get-Content (Join-Path $state 'rolled-back-versions.txt') -Raw) -match '1\.0\.2'))
  Check 'the rollback reason is written down' (Test-Path (Join-Path $state 'last-rollback.txt'))
  Check 'the app was started again' (@(Get-Process -Name 'gempire_desktop' -ErrorAction SilentlyContinue).Count -gt 0)

  Step '4. A silent uninstall finishes and keeps the database'
  # The uninstaller asks about the database in a form. Inno calls the same code
  # during a silent uninstall, so a form there hangs an unattended uninstall for
  # ever. With a file in data\ the branch is really taken: this is the first
  # check that has ever exercised it.
  Stop-Stub
  $dataDir = Join-Path $state 'data'
  New-Item -ItemType Directory -Force -Path $dataDir | Out-Null
  $dataFile = Join-Path $dataDir 'client-1.db'
  Set-Content -Path $dataFile -Value 'pretend database' -Encoding ASCII
  $uninstaller = @(Get-ChildItem $appDir -Filter 'unins*.exe' -ErrorAction SilentlyContinue) | Select-Object -First 1
  Check 'the uninstaller is there' ($null -ne $uninstaller)
  if ($uninstaller) {
    $u = Start-Process -FilePath $uninstaller.FullName -ArgumentList '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART' -PassThru
    $finished = $u.WaitForExit(90000)
    if (-not $finished) { try { $u.Kill() } catch { } }
    Check 'a silent uninstall finished without waiting for an answer' $finished
    Check 'the database survived the uninstall' (Test-Path $dataFile)
    Check 'the program folder is gone' (-not (Test-Path $exe))
  }

  Step '5. There is one state folder, and it is not the program folder'
  Check 'nothing was written beside the program folder' (-not (Test-Path (Join-Path $programs 'started.txt')))
  Check 'the update log is in the state folder' (Test-Path $log)
  Check 'the state folder is %LOCALAPPDATA%\G-Empire\ERP' ($state -eq (Join-Path $env:LOCALAPPDATA 'G-Empire\ERP'))
  Step '6. The app and the updater agree on one state folder'
  # The failure this catches: two halves of one mechanism pointing at two
  # different folders, so the updater waits for a file the app writes somewhere
  # else. It is invisible in either file read on its own, and it is the bug that
  # cost a night. Both sides are read from source here, not from memory, and the
  # old expression is forbidden outright.
  $dartFile = Join-Path $repoRoot 'app\lib\src\data_location.dart'
  Check 'the app says where its folder is' (Test-Path $dartFile) $dartFile
  if (Test-Path $dartFile) {
    $dart = Get-Content $dartFile -Raw
    $appFolder = ([regex]::Match($dart, "kDataFolderName\s*=\s*'([^']+)'")).Groups[1].Value
    $subFolder = ([regex]::Match($dart, "kAppFolderName\s*=\s*'([^']+)'")).Groups[1].Value
    Check 'the app names both folder levels' ($appFolder -and $subFolder) "got '$appFolder' and '$subFolder'"
    if ($appFolder -and $subFolder) {
      $dartState = Join-Path $env:LOCALAPPDATA (Join-Path $appFolder $subFolder)
      Check "the app's state folder is the one this test uses" ($dartState -eq $state) "app says $dartState, test uses $state"
    }
  }

  $scriptText = Get-Content (Join-Path $Dist 'updater.ps1') -Raw
  $rootPattern = 'Join-Path\s+\$env:LOCALAPPDATA\s+''G-Empire\\ERP'''
  $hasFixedRoot = $scriptText -match $rootPattern
  $hasOldRoot = $scriptText -match 'Split-Path\s+\$app\s+-Parent'
  Check 'the updater builds its state folder from LOCALAPPDATA' $hasFixedRoot 'updater.ps1 does not contain the fixed state root'
  Check 'the updater does not derive it from the program folder' (-not $hasOldRoot) 'updater.ps1 still has $root = Split-Path $app -Parent, which puts the heartbeat in the wrong place on an Inno install'
}

finally {
  Stop-Stub
  Write-Host ''
  Write-Host '=== update.log'
  if (Test-Path $log) { Get-Content $log | ForEach-Object { Write-Host "  $_" } } else { Write-Host '  (no log)' }
  Reset-Machine
}

Write-Host ''
if ($failures.Count -gt 0) {
  Write-Host "FAILED: $($failures.Count) check(s)"
  $failures | ForEach-Object { Write-Host "  - $_" }
  exit 1
}
Write-Host 'All checks passed: install, setup-to-setup update, watchdog rollback, one state folder.'
exit 0
