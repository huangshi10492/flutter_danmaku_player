#define AppName "fldanplay"
#define AppExeName "fldanplay.exe"

[Setup]
AppId=592BC173-D168-CAB0-6983-66F76F6F9129
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher=huangshi10492
DefaultDirName={localappdata}\Programs\fldanplay
DefaultGroupName=fldanplay
OutputDir=..\..\..\release
OutputBaseFilename=fldanplay-{#AppVersion}-windows-x64-setup
SetupIconFile=..\..\runner\resources\app_icon.ico
PrivilegesRequired=lowest
ArchitecturesInstallIn64BitMode=x64
Compression=lzma
SolidCompression=yes
WizardStyle=modern

[Files]
Source: "..\..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\fldanplay"; Filename: "{app}\{#AppExeName}"
Name: "{autodesktop}\fldanplay"; Filename: "{app}\{#AppExeName}"

[Registry]
Root: HKCU; Subkey: "Software\Classes\fldanplay.Video"; ValueType: string; ValueData: "Video file"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\fldanplay.Video\shell\open"; ValueType: string; ValueName: "MultiSelectModel"; ValueData: "Single"
Root: HKCU; Subkey: "Software\Classes\fldanplay.Video\DefaultIcon"; ValueType: string; ValueData: "{app}\{#AppExeName},0"
Root: HKCU; Subkey: "Software\Classes\fldanplay.Video\shell\open\command"; ValueType: string; ValueData: """{app}\{#AppExeName}"" ""%1"""
Root: HKCU; Subkey: "Software\Classes\Applications\{#AppExeName}\SupportedTypes"; ValueType: string; ValueName: ".mp4"; ValueData: ""; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\Applications\{#AppExeName}\SupportedTypes"; ValueType: string; ValueName: ".mkv"; ValueData: ""
Root: HKCU; Subkey: "Software\Classes\.mp4\OpenWithProgids"; ValueType: string; ValueName: "fldanplay.Video"; ValueData: ""; Flags: uninsdeletevalue
Root: HKCU; Subkey: "Software\Classes\.mkv\OpenWithProgids"; ValueType: string; ValueName: "fldanplay.Video"; ValueData: ""; Flags: uninsdeletevalue
