@echo off
rem Puts the version that ran before the last update back.
rem
rem Run it if an update made the app worse. The app must be closed, or this
rem waits up to two minutes for it. The console stays visible on purpose: a
rem person runs this by hand and should see it happen.
setlocal
set "ROOT=%LOCALAPPDATA%\G-EMPIRE"
if not exist "%ROOT%\updater.ps1" (
  echo The app does not look installed for this Windows account: %ROOT%\updater.ps1 is missing.
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%ROOT%\updater.ps1" -ExePath "%ROOT%\app\gempire_desktop.exe" -Mode rollback
if errorlevel 1 pause
