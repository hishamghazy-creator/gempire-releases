; G-Empire ERP - Windows setup.
;
; Built by .github/workflows/windows-desktop.yml on the Windows runner, after
; `flutter build windows --release`:
;
;   ISCC.exe /DAppVersion=<version> windows\installer\gempire.iss
;
; What it produces: one setup file a person double-clicks. Per-user, so there is
; no UAC prompt and no administrator needed on an office PC, and it lands in
; %LOCALAPPDATA%\Programs\G-Empire ERP like any other program a person installs
; for themselves. It creates a desktop icon, a Start menu entry and an entry in
; Add or Remove Programs that uninstalls cleanly.
;
; The data is NOT here, and neither is anything the updater needs. Everything
; that has to survive an update lives in %LOCALAPPDATA%\G-Empire\ERP:
; data\ for the database (the app creates it on first run), plus the updater's
; own files (started.txt, rolled-back-versions.txt, setup-last.exe, app-path.txt,
; update.log, previous\, updates\). Installing, updating and uninstalling never
; touch the database; the uninstaller asks, and the answer is "keep" unless the
; person ticks the box.

; A build that does not say which version it is must not produce a setup at
; all. The 0.0.0 default this replaces shipped silently: the setup installed,
; Windows showed 0.0.0 in Add or Remove Programs, and the app underneath
; believed it was 0.0.0 too, so it offered the same update for ever. The
; workflow always passes /DAppVersion; a person running ISCC by hand gets this
; message instead of a plausible-looking wrong setup.
#ifndef AppVersion
  #error AppVersion is not set. Build with: ISCC.exe /DAppVersion=<version from app/pubspec.yaml> windows\installer\gempire.iss
#endif

; The file name cannot carry the '+' of the build counter without turning into
; a percent-encoded path in some download clients, so the file says 1.3.137-2
; while the program itself reports 1.3.137+2.
#define AppVersionFile StringChange(AppVersion, "+", "-")

[Setup]
; Immutable from the first release. Changing it makes an upgrade install a
; second copy beside the first instead of replacing it, which is the one thing
; nobody would forgive. Recorded in docs/windows-build.md.
AppId={{8B1F0E52-3C4A-4E7B-9F2D-6A1C5E8D4B37}
AppName=G-Empire ERP
AppVersion={#AppVersion}
AppVerName=G-Empire ERP {#AppVersion}
AppPublisher=G-Empire
AppPublisherURL=https://g-empire.net
AppSupportURL=https://g-empire.net
DefaultDirName={localappdata}\Programs\G-Empire ERP
DefaultGroupName=G-Empire ERP
DisableDirPage=yes
DisableProgramGroupPage=yes
DisableWelcomePage=no
PrivilegesRequired=lowest
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\..\build\installer
OutputBaseFilename=G-Empire-ERP-Setup-{#AppVersionFile}
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\gempire_desktop.exe
UninstallDisplayName=G-Empire ERP
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes
RestartApplications=no
AllowNoIcons=yes
; The setup never installs anything beside the program, so nothing here needs
; write access outside the user's own folders.
MinVersion=10.0

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
; Ticked the first time, and only the first time: a person who deletes the
; desktop icon does not want it back on every update.
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: checkedonce

[Files]
Source: "..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
; The updater the app launches (updater.vbs -> updater.ps1) has to sit beside the
; exe: AppState looks for it there, not in a fixed path.
Source: "..\dist\*"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{group}\G-Empire ERP"; Filename: "{app}\gempire_desktop.exe"; IconFilename: "{app}\gempire_desktop.exe"
Name: "{group}\{cm:UninstallProgram,G-Empire ERP}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\G-Empire ERP"; Filename: "{app}\gempire_desktop.exe"; IconFilename: "{app}\gempire_desktop.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\gempire_desktop.exe"; Description: "{cm:LaunchProgram,G-Empire ERP}"; Flags: nowait postinstall skipifsilent

[UninstallDelete]
; Only what the installer itself put down. The database is outside {app} and is
; handled in code below, on purpose, with a question.
Type: filesandordirs; Name: "{app}\data"
Type: files; Name: "{app}\*.dll"
Type: files; Name: "{app}\*.exe"
Type: dirifempty; Name: "{app}"

[Code]
const
  StateDirName = '\G-Empire\ERP';
  DataDirName = '\G-Empire\ERP\data';

// The state folder, and the one rule about it: it is fixed and per user, never
// derived from {app}. The updater and the app both use this exact path
// (app/lib/main.dart writes the heartbeat here, app/lib/src/updater.dart reads
// the rollback list here, windows\dist\updater.ps1 keeps its state here). A
// script that worked the folder out from its own location once put the
// heartbeat in %LOCALAPPDATA%\Programs and every update rolled back a healthy
// build. Do not derive it from anywhere.
function StateDirectory(): String;
begin
  Result := ExpandConstant('{localappdata}') + StateDirName;
end;

// Where the app keeps the database. Same rule as the Dart side
// (app/lib/src/data_location.dart): %LOCALAPPDATA%\G-Empire\ERP\data.
function DataDirectory(): String;
begin
  Result := ExpandConstant('{localappdata}') + DataDirName;
end;

// Two things the updater needs and only the installer knows for certain:
// where the program went, and the setup that put it there. Written on every
// install, including the very first one, which is what gives the first update
// something to roll back to.
procedure CurStepChanged(CurStep: TSetupStep);
var
  StateDir: String;
begin
  if CurStep <> ssPostInstall then
    exit;

  StateDir := StateDirectory();
  ForceDirectories(StateDir);

  if not SaveStringToFile(StateDir + '\app-path.txt',
      ExpandConstant('{app}\gempire_desktop.exe'), False) then
    Log('could not write app-path.txt in ' + StateDir);

  if not CopyFile(ExpandConstant('{srcexe}'), StateDir + '\setup-last.exe', False) then
    Log('could not keep this setup as setup-last.exe in ' + StateDir);
end;

function DirectoryHasFiles(const Dir: String): Boolean;
var
  FindRec: TFindRec;
begin
  Result := False;
  if not DirExists(Dir) then
    exit;
  if FindFirst(AddBackslash(Dir) + '*', FindRec) then
  begin
    try
      repeat
        if (FindRec.Name <> '.') and (FindRec.Name <> '..') then
        begin
          Result := True;
          exit;
        end;
      until not FindNext(FindRec);
    finally
      FindClose(FindRec);
    end;
  end;
end;

// The uninstaller asks, in both languages, and keeps the data unless the
// person says otherwise. Company data disappearing without a question is not
// something this program does.
function InitializeUninstall(): Boolean;
var
  Form: TSetupForm;
  Question: TNewStaticText;
  Clean: TNewCheckBox;
  OkButton, CancelButton: TNewButton;
begin
  Result := True;
  if not DirectoryHasFiles(DataDirectory()) then
    exit;

  // A silent uninstall cannot answer a question, and a form here hangs any
  // scripted uninstall for ever. Keep the data: that is the answer that loses
  // nothing.
  if UninstallSilent then
    exit;

  // Four parameters since 6.6.0, and the width and height are scaled by the
  // function itself: passing ScaleX here would double-scale, and the two
  // properties are read-only once the form exists.
  Form := CreateCustomForm(460, 190, True, True);
  try
    Form.Caption := 'G-Empire ERP';
    Form.CenterOnShow := True;

    Question := TNewStaticText.Create(Form);
    Question.Parent := Form;
    Question.Left := ScaleX(16);
    Question.Top := ScaleY(16);
    Question.Width := ScaleX(428);
    Question.AutoSize := False;
    Question.WordWrap := True;
    Question.Caption :=
      'البيانات المحلية (قاعدة البيانات) هتفضل على الجهاز، ومش هتتمسح.' + #13#10 +
      'لو عايز تمسحها كمان، علّم على المربع اللي تحت.' + #13#10#13#10 +
      'Your local database will be kept on this PC. Tick the box below only if ' +
      'you want it deleted as well.';

    Clean := TNewCheckBox.Create(Form);
    Clean.Parent := Form;
    Clean.Left := ScaleX(16);
    Clean.Top := ScaleY(104);
    Clean.Width := ScaleX(428);
    Clean.Caption := 'امسح البيانات المحلية كمان / Also delete my local data';

    OkButton := TNewButton.Create(Form);
    OkButton.Parent := Form;
    OkButton.Width := ScaleX(100);
    OkButton.Height := ScaleY(30);
    OkButton.Left := Form.ClientWidth - ScaleX(16) - OkButton.Width;
    OkButton.Top := Form.ClientHeight - ScaleY(16) - OkButton.Height;
    OkButton.Caption := 'OK';
    OkButton.ModalResult := mrOk;
    OkButton.Default := True;

    CancelButton := TNewButton.Create(Form);
    CancelButton.Parent := Form;
    CancelButton.Width := ScaleX(100);
    CancelButton.Height := ScaleY(30);
    CancelButton.Left := OkButton.Left - ScaleX(8) - CancelButton.Width;
    CancelButton.Top := OkButton.Top;
    CancelButton.Caption := 'Cancel';
    CancelButton.ModalResult := mrCancel;
    CancelButton.Cancel := True;

    if Form.ShowModal() = mrCancel then
    begin
      Result := False;
      exit;
    end;

    if Clean.Checked then
      DelTree(DataDirectory(), True, True, True);
  finally
    Form.Free();
  end;
end;
