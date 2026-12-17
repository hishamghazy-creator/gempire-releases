' Runs updater.ps1 with no console window.
'
' The app starts this file (wscript.exe updater.vbs <zip> <exe> [update|rollback])
' instead of cmd.exe, because a black window flashing over the person's screen
' on every update is exactly what he objected to on the Android app.
'
' WScript.Arguments is positional: it matches param($Zip, $ExePath, $Mode).
Option Explicit

Dim shell, fso, here, cmd, i
Set shell = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")
here = fso.GetParentFolderName(WScript.ScriptFullName)

cmd = "powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & here & "\updater.ps1"""

For i = 0 To WScript.Arguments.Count - 1
  cmd = cmd & " """ & Replace(WScript.Arguments(i), """", "") & """"
Next

' 0 = hidden window, False = do not wait for it
shell.Run cmd, 0, False
