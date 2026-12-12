; BUKO Turbo installer (Inno Setup 6)
; build.ps1 passes /DVersion from app\version.txt
#ifndef Version
#define Version "0.0.0"
#endif

[Setup]
#ifdef Test
; /DTest builds a per-user copy for trying the wizard without administrator rights
AppId={{6C1F4B2A-7E0D-4C55-9C1B-3B7A91D0E0FF}
#else
AppId={{6C1F4B2A-7E0D-4C55-9C1B-3B7A91D0E001}
#endif
AppName=BUKO Turbo
AppVersion={#Version}
AppPublisher=BUKO Turbo contributors
AppPublisherURL=https://github.com/3picadam-cmyk/buko-turbo
VersionInfoVersion={#Version}.0
DefaultDirName={autopf}\BUKO Turbo
DisableProgramGroupPage=yes
DisableWelcomePage=no
DisableDirPage=auto
; Program Files: scripts that may run elevated cannot be changed by other programs.
#ifdef Test
PrivilegesRequired=lowest
#else
PrivilegesRequired=admin
#endif
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..
OutputBaseFilename=BUKO-Turbo-Setup
SetupIconFile=..\assets\buko.ico
UninstallDisplayIcon={app}\assets\buko.ico
WizardStyle=modern
WizardImageFile=wizard.bmp
WizardSmallImageFile=small.bmp
Compression=lzma2/max
SolidCompression=yes
AppMutex=BukoTurbo
; language follows Windows; the dialog lets the user change it
ShowLanguageDialog=auto
LanguageDetectionMethod=uilanguage

[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "tr"; MessagesFile: "compiler:Languages\Turkish.isl"
Name: "de"; MessagesFile: "compiler:Languages\German.isl"
Name: "es"; MessagesFile: "compiler:Languages\Spanish.isl"
Name: "fr"; MessagesFile: "compiler:Languages\French.isl"
Name: "ru"; MessagesFile: "compiler:Languages\Russian.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "..\BUKO Turbo.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\app\*"; DestDir: "{app}\app"; Flags: ignoreversion
Source: "..\lang\*"; DestDir: "{app}\lang"; Flags: ignoreversion
Source: "..\bin\*"; DestDir: "{app}\bin"; Flags: ignoreversion
Source: "..\assets\buko.ico"; DestDir: "{app}\assets"; Flags: ignoreversion
Source: "..\LICENSE"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\README.md"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\BUKO Turbo"; Filename: "{app}\BUKO Turbo.exe"; AppUserModelID: "Buko.Turbo"
Name: "{autodesktop}\BUKO Turbo"; Filename: "{app}\BUKO Turbo.exe"; AppUserModelID: "Buko.Turbo"; Tasks: desktopicon

[Run]
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -ExecutionPolicy Bypass -File ""{app}\app\Register-Task.ps1"""; Flags: runhidden waituntilterminated
Filename: "{app}\BUKO Turbo.exe"; Description: "{cm:LaunchProgram,BUKO Turbo}"; Flags: nowait postinstall skipifsilent runasoriginaluser

[UninstallRun]
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -ExecutionPolicy Bypass -File ""{app}\app\Register-Task.ps1"" -Remove"; Flags: runhidden waituntilterminated; RunOnceId: "BukoTask"

[UninstallDelete]
Type: files; Name: "{app}\default-language.txt"

[Code]
// The app opens in the language the setup ran in.
procedure CurStepChanged(CurStep: TSetupStep);
begin
  // silent run = in-app update: keep the language the user has
  if (CurStep = ssPostInstall) and not WizardSilent then
  begin
    SaveStringToFile(ExpandConstant('{app}\default-language.txt'), ActiveLanguage, False);
    DeleteFile(ExpandConstant('{localappdata}\BukoTurbo\language.txt'));
  end;
end;
