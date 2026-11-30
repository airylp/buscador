; Instalador de buscador para Windows (Inno Setup 6).
; Lo compila .github/workflows/release.yml:  iscc /DAppVersion=0.2.0 windows\buscador.iss
; Necesita target\release\buscador.exe ya compilado.
;
; Se instala para el usuario (sin pedir permisos de administrador), en
; %LOCALAPPDATA%\Programs\buscador. Así «Buscar actualizaciones» puede ejecutar
; el instalador nuevo en silencio.

#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif

[Setup]
; Identificador fijo: con él Windows reconoce las actualizaciones y el desinstalador.
AppId={{AB9545DC-FC56-4799-922A-F206010A6DA4}
AppName=buscador
AppVersion={#AppVersion}
AppVerName=buscador {#AppVersion}
AppPublisher=airylp
AppPublisherURL=https://github.com/airylp/buscador
AppSupportURL=https://github.com/airylp/buscador/issues
AppUpdatesURL=https://github.com/airylp/buscador/releases
DefaultDirName={autopf}\buscador
DefaultGroupName=buscador
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\target\instalador
OutputBaseFilename=buscador-{#AppVersion}-setup
SetupIconFile=buscador.ico
UninstallDisplayIcon={app}\buscador.exe
UninstallDisplayName=buscador
LicenseFile=..\LICENSE
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
; Si buscador está abierto, el instalador ofrece cerrarlo (Restart Manager).
CloseApplications=yes
RestartApplications=no
ChangesAssociations=yes
ShowLanguageDialog=auto

[Languages]
Name: "es"; MessagesFile: "compiler:Languages\Spanish.isl"
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "fr"; MessagesFile: "compiler:Languages\French.isl"

[CustomMessages]
es.OpenWith=Abrir con buscador
en.OpenWith=Open with buscador
fr.OpenWith=Ouvrir avec buscador
es.ContextMenu=Añadir «Abrir con buscador» y «Mapa de disco» al menú del botón derecho
en.ContextMenu=Add “Open with buscador” and “Disk map” to the right-click menu
fr.ContextMenu=Ajouter « Ouvrir avec buscador » et « Carte du disque » au menu clic droit
es.DiskMap=Mapa de disco con buscador
en.DiskMap=Disk map with buscador
fr.DiskMap=Carte du disque avec buscador

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked
Name: "contextmenu"; Description: "{cm:ContextMenu}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "..\target\release\buscador.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\LICENSE"; DestDir: "{app}"; DestName: "LICENSE.txt"; Flags: ignoreversion
; OpenGL por software (Mesa llvmpipe) para equipos sin tarjeta gráfica utilizable.
Source: "..\target\release\opengl32.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\target\release\libgallium_wgl.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "MESA.txt"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\buscador"; Filename: "{app}\buscador.exe"
Name: "{autodesktop}\buscador"; Filename: "{app}\buscador.exe"; Tasks: desktopicon

[Registry]
; «Abrir con» → buscador, para cualquier tipo de archivo.
Root: HKA; Subkey: "Software\Classes\Applications\buscador.exe"; ValueType: string; ValueName: "FriendlyAppName"; ValueData: "buscador"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\Applications\buscador.exe\DefaultIcon"; ValueType: string; ValueData: "{app}\buscador.exe,0"
Root: HKA; Subkey: "Software\Classes\Applications\buscador.exe\shell\open\command"; ValueType: string; ValueData: """{app}\buscador.exe"" ""%1"""
Root: HKA; Subkey: "Software\Classes\*\OpenWithList\buscador.exe"; Flags: uninsdeletekey
; Clic derecho en un archivo → «Abrir con buscador» (opcional).
Root: HKA; Subkey: "Software\Classes\*\shell\buscador"; ValueType: string; ValueData: "{cm:OpenWith}"; Tasks: contextmenu; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\*\shell\buscador"; ValueType: string; ValueName: "Icon"; ValueData: "{app}\buscador.exe,0"; Tasks: contextmenu
Root: HKA; Subkey: "Software\Classes\*\shell\buscador\command"; ValueType: string; ValueData: """{app}\buscador.exe"" ""%1"""; Tasks: contextmenu
; Clic derecho en una carpeta (o en su fondo) → «Mapa de disco con buscador».
Root: HKA; Subkey: "Software\Classes\Directory\shell\buscadormapa"; ValueType: string; ValueData: "{cm:DiskMap}"; Tasks: contextmenu; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\Directory\shell\buscadormapa"; ValueType: string; ValueName: "Icon"; ValueData: "{app}\buscador.exe,0"; Tasks: contextmenu
Root: HKA; Subkey: "Software\Classes\Directory\shell\buscadormapa\command"; ValueType: string; ValueData: """{app}\buscador.exe"" ""%1"""; Tasks: contextmenu
Root: HKA; Subkey: "Software\Classes\Directory\Background\shell\buscadormapa"; ValueType: string; ValueData: "{cm:DiskMap}"; Tasks: contextmenu; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\Directory\Background\shell\buscadormapa"; ValueType: string; ValueName: "Icon"; ValueData: "{app}\buscador.exe,0"; Tasks: contextmenu
Root: HKA; Subkey: "Software\Classes\Directory\Background\shell\buscadormapa\command"; ValueType: string; ValueData: """{app}\buscador.exe"" ""%V"""; Tasks: contextmenu
Root: HKA; Subkey: "Software\Classes\Drive\shell\buscadormapa"; ValueType: string; ValueData: "{cm:DiskMap}"; Tasks: contextmenu; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\Drive\shell\buscadormapa"; ValueType: string; ValueName: "Icon"; ValueData: "{app}\buscador.exe,0"; Tasks: contextmenu
Root: HKA; Subkey: "Software\Classes\Drive\shell\buscadormapa\command"; ValueType: string; ValueData: """{app}\buscador.exe"" ""%1"""; Tasks: contextmenu

[Run]
; También en las actualizaciones silenciosas (desde la app): vuelve a abrirla.
Filename: "{app}\buscador.exe"; Description: "{cm:LaunchProgram,buscador}"; Flags: nowait postinstall

[Code]
// Guarda el idioma elegido en el instalador como idioma de la app (si aún no
// hay uno elegido), igual que install.sh en macOS/Linux.
procedure CurStepChanged(CurStep: TSetupStep);
var
  Dir, F: String;
  Lines: TArrayOfString;
  I: Integer;
  Has: Boolean;
begin
  if CurStep <> ssPostInstall then
    Exit;
  Dir := ExpandConstant('{userappdata}\buscador');
  F := Dir + '\ajustes.txt';
  Has := False;
  if LoadStringsFromFile(F, Lines) then
    for I := 0 to GetArrayLength(Lines) - 1 do
      if Pos('idioma=', Trim(Lines[I])) = 1 then
        Has := True;
  if not Has then
  begin
    ForceDirectories(Dir);
    SaveStringToFile(F, 'idioma=' + ActiveLanguage + #13#10, True);
  end;
end;
