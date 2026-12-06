; Instalador Inno Setup do Toolbox (PDF Compressor + YT Downloader).
; Empacota dist\toolbox gerado por build.ps1.
;   ISCC /DAppVersion=1.2.3.4 packaging\installer.iss

#ifndef AppVersion
  #define AppVersion "0.0.0.0"
#endif
#define AppName "Toolbox (PDF + YT)"

[Setup]
AppId={{0715B952-9904-40DB-A5A0-B03783170162}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher=WilliamSampaio
AppPublisherURL=https://github.com/WilliamSampaio/toolbox-windows
; Instala por usuario, sem pedir administrador.
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
DefaultDirName={autopf}\Toolbox
DisableProgramGroupPage=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\dist
OutputBaseFilename=toolbox-windows-setup-{#AppVersion}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes
UninstallDisplayName={#AppName}
UninstallDisplayIcon={app}\toolbox.ico
SetupIconFile=toolbox.ico

[Languages]
Name: "ptbr"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[InstallDelete]
; Atualizacao limpa: remove versoes antigas de apps e bibliotecas.
Type: filesandordirs; Name: "{app}\apps"
Type: filesandordirs; Name: "{app}\python"
Type: filesandordirs; Name: "{app}\ghostscript"

[Files]
Source: "..\dist\toolbox\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\python\python.exe"; Parameters: """{app}\launcher.py"""; WorkingDir: "{app}"; IconFilename: "{app}\toolbox.ico"; Comment: "Abre o PDF Compressor e o YT Downloader"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\python\python.exe"; Parameters: """{app}\launcher.py"""; WorkingDir: "{app}"; IconFilename: "{app}\toolbox.ico"; Tasks: desktopicon

[Run]
Filename: "{app}\python\python.exe"; Parameters: """{app}\launcher.py"""; WorkingDir: "{app}"; Description: "Abrir o {#AppName} agora"; Flags: postinstall nowait skipifsilent

[UninstallDelete]
; Arquivos gerados em tempo de execucao (bytecode do Python).
Type: filesandordirs; Name: "{app}\apps"
Type: filesandordirs; Name: "{app}\python"
