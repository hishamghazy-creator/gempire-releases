#Requires -Version 5.1
<#
  Screenshots of the installed program.

  Not a golden test and not a widget tree: this installs the setup that was
  published, starts the exe the way a person starts it from the Start menu, and
  photographs the screen. The point is to see the program as the office will see
  it, on Windows, with the real fonts and the real window chrome.

  Usage:
    powershell -File take-screenshots.ps1 -Setup C:\path\G-Empire-ERP-Setup.exe -Out C:\shots

  It installs per user into %LOCALAPPDATA%\Programs\G-Empire ERP, so it needs no
  administrator. It does not sign in: the sign-in screen is the first thing a
  person sees and needs nothing. Anything past it needs an account, which this
  script deliberately does not hold.
#>
param(
  [Parameter(Mandatory = $true)][string]$Setup,
  [Parameter(Mandatory = $true)][string]$Out
)

$ErrorActionPreference = 'Stop'

New-Item -ItemType Directory -Force -Path $Out | Out-Null
Add-Type -AssemblyName System.Windows.Forms, System.Drawing

function Save-Screen([string]$Name) {
  $bounds = [Windows.Forms.SystemInformation]::VirtualScreen
  $bitmap = New-Object Drawing.Bitmap $bounds.Width, $bounds.Height
  $graphics = [Drawing.Graphics]::FromImage($bitmap)
  $graphics.CopyFromScreen($bounds.Location, [Drawing.Point]::Empty, $bounds.Size)
  $path = Join-Path $Out $Name
  $bitmap.Save($path, [Drawing.Imaging.ImageFormat]::Png)
  $graphics.Dispose()
  $bitmap.Dispose()
  Write-Host "wrote $path"
}

function Wait-ForWindow([string]$ProcessName, [int]$Seconds) {
  $deadline = (Get-Date).AddSeconds($Seconds)
  while ((Get-Date) -lt $deadline) {
    $p = Get-Process -Name $ProcessName -ErrorAction SilentlyContinue |
      Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
    if ($p) { return $p }
    Start-Sleep -Milliseconds 500
  }
  return $null
}

Write-Host "setup: $Setup"
if (-not (Test-Path $Setup)) { throw "the setup is not there: $Setup" }

# A clean machine, so the picture is of a first launch and not of a leftover.
Get-Process -Name 'gempire_desktop' -ErrorAction SilentlyContinue | Stop-Process -Force
$appDir = Join-Path $env:LOCALAPPDATA 'Programs\G-Empire ERP'
$stateDir = Join-Path $env:LOCALAPPDATA 'G-Empire\ERP'
foreach ($d in @($appDir, $stateDir)) {
  if (Test-Path $d) { Remove-Item $d -Recurse -Force }
}

$install = Start-Process -FilePath $Setup `
  -ArgumentList '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/CLOSEAPPLICATIONS' `
  -Wait -PassThru
if ($install.ExitCode -ne 0 -and $install.ExitCode -ne 3010) {
  throw "the setup exited with $($install.ExitCode)"
}

$exe = Join-Path $appDir 'gempire_desktop.exe'
if (-not (Test-Path $exe)) { throw "the program is not where the installer said: $exe" }
Write-Host "installed: $exe"
Write-Host ("version:   " + (Get-Item $exe).VersionInfo.FileVersion)

Start-Process -FilePath $exe | Out-Null
$window = Wait-ForWindow 'gempire_desktop' 90
if (-not $window) { throw 'the program never opened a window' }
Write-Host "window: $($window.MainWindowTitle)"

# The Flutter engine draws its first frame a moment after the window appears,
# and a screenshot taken before that is a picture of an empty window.
Start-Sleep -Seconds 12
Save-Screen 'sign-in.png'

# Leave the program running: a person looking at the picture may want the next
# one taken from the same session, and stopping it here would hide a crash.
Write-Host 'done'
