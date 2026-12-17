#Requires -Version 5.1
<#
  First install (or repair) of the G-EMPIRE ERP desktop client on a Windows PC.

  Run it once per PC, as the Windows account that will use the PC. It needs no
  administrator rights: everything lives under %LOCALAPPDATA%\G-EMPIRE, which is
  also why a later update can replace the app without a UAC prompt.

  It reads the channel pointer (latest.json), downloads the version it names,
  checks the SHA-256, unpacks it, makes shortcuts and starts the app.

  After this, updates happen from inside the app. See docs/desktop-updates.md.
#>
param(
  [string]$Channel = 'https://github.com/hishamghazy-creator/gempire-releases/releases/download/desktop-latest/latest.json',
  [switch]$NoShortcuts
)

$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$root = Join-Path $env:LOCALAPPDATA 'G-EMPIRE'
$app = Join-Path $root 'app'
$exe = Join-Path $app 'gempire_desktop.exe'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
New-Item -ItemType Directory -Force -Path $root | Out-Null

# The update scripts have to live beside the app, outside the folder an update
# replaces.
foreach ($f in @('updater.ps1', 'updater.vbs', 'rollback.cmd')) {
  $src = Join-Path $here $f
  if (Test-Path $src) { Copy-Item $src -Destination $root -Force }
}

Write-Host "Reading $Channel"
$manifest = Invoke-RestMethod -Uri $Channel -UseBasicParsing -TimeoutSec 60
Write-Host ("Channel offers {0} ({1})" -f $manifest.version, $manifest.file)

$zip = Join-Path $env:TEMP $manifest.file
Write-Host 'Downloading the package'
Invoke-WebRequest -Uri $manifest.url -OutFile $zip -UseBasicParsing -TimeoutSec 900

$hash = (Get-FileHash $zip -Algorithm SHA256).Hash.ToLower()
if ($hash -ne $manifest.sha256) {
  throw "The download does not match the published SHA-256 (got $hash, expected $($manifest.sha256)). Nothing was installed."
}
Write-Host 'SHA-256 matches'

if (Test-Path $exe) {
  # Already installed: take the normal update path, so the version being
  # replaced is kept and can be rolled back to.
  Write-Host 'G-EMPIRE ERP is already installed here; replacing it in place.'
  & (Join-Path $root 'updater.ps1') -Zip $zip -ExePath $exe -Mode update
  exit $LASTEXITCODE
}

$stage = Join-Path $root 'app.new'
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
Expand-Archive -Path $zip -DestinationPath $stage -Force
if (-not (Test-Path (Join-Path $stage 'gempire_desktop.exe'))) {
  throw 'The package has no gempire_desktop.exe in it. Nothing was installed.'
}
# Files written by this script carry no mark-of-the-web, but say so explicitly:
# a file that still has one is what makes Windows show "Windows protected your
# PC" and what makes SmartScreen distrust the exe.
Get-ChildItem $stage -Recurse -Include *.exe, *.dll | Unblock-File -ErrorAction SilentlyContinue
if (Test-Path $app) { Remove-Item $app -Recurse -Force }
Move-Item $stage $app

if (-not $NoShortcuts) {
  $shell = New-Object -ComObject WScript.Shell
  $places = @(
    [Environment]::GetFolderPath('Desktop'),
    (Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs')
  )
  foreach ($dir in $places) {
    if (-not (Test-Path $dir)) { continue }
    $lnk = $shell.CreateShortcut((Join-Path $dir 'G-EMPIRE ERP.lnk'))
    $lnk.TargetPath = $exe
    $lnk.WorkingDirectory = $app
    $lnk.IconLocation = "$exe,0"
    $lnk.Description = 'G-EMPIRE ERP'
    $lnk.Save()
  }
}

Remove-Item $zip -Force -ErrorAction SilentlyContinue
Set-Content -Path (Join-Path $root 'installed.txt') -Value ("{0} {1}" -f (Get-Date -Format o), $manifest.version) -Encoding ASCII
Write-Host ("Installed {0} in {1}" -f $manifest.version, $app)
Start-Process -FilePath $exe -WorkingDirectory $app
