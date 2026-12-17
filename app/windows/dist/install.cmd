@echo off
rem First install of the G-EMPIRE ERP desktop client on a Windows PC.
rem
rem Double-click it, or run it from a command prompt, as the Windows account
rem that will use the PC. No administrator rights are needed: the app goes under
rem %LOCALAPPDATA%\G-EMPIRE. After this the app updates itself from inside the
rem app; nobody downloads a version by hand again (docs/desktop-updates.md).
rem
rem Keep the five files together: install.cmd, install.ps1, updater.ps1,
rem updater.vbs, rollback.cmd.
setlocal
set "HERE=%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%install.ps1" %*
if errorlevel 1 (
  echo.
  echo Installation failed. The message above says why.
  pause
)
