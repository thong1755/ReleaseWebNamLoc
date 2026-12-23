; ============================================================================
;  NamLoc Web API - Inno Setup script
;  Tao 1 file setup.exe cai dat: backend (.exe) + Flutter webAPP + driver ODBC
;  + dang ky chay nen bang Windows Service (NSSM) + mo firewall cong 8000.
;
;  Cach dung:
;    1. Chay build\build_nuitka.bat truoc (tao thu muc build\dist\main.dist).
;    2. Dat nssm.exe va msodbcsql.msi vao thu muc build\ (xem BUILD_README.md).
;    3. Mo file nay bang Inno Setup Compiler -> Build -> ra Output\NamLoc_Setup.exe
; ============================================================================

#define AppName      "NamLoc Web API"
#define AppVersion   "1.0.0"
#define Publisher    "NamLoc"
#define ServiceName  "NamLocAPI"
#define ExeName      "NamLocAPI.exe"
#define HttpPort     "8000"
; Thu muc chua ket qua build cua Nuitka (tuong doi so voi file .iss nay):
#define DistDir      "dist\main.dist"

[Setup]
AppId={{B7C4F2A1-NAMLOC-API-0001-000000000001}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher={#Publisher}
DefaultDirName={autopf}\NamLoc
DefaultGroupName=NamLoc
DisableProgramGroupPage=yes
OutputDir=Output
OutputBaseFilename=NamLoc_Setup
Compression=lzma2/max
SolidCompression=yes
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=admin
WizardStyle=modern

[Languages]
Name: "vi"; MessagesFile: "compiler:Default.isl"

[Files]
; Toan bo ket qua build (exe + thu vien + webAPP + msodbcsql.msi + nssm.exe + .env.template)
Source: "{#DistDir}\*"; DestDir: "{app}"; Flags: recursesubdirs createallsubdirs ignoreversion

[Dirs]
Name: "{app}\Logs"

[Run]
; --- 1. Cai driver ODBC cho SQL Server (chay ngam, tu dong dong y license) ---
Filename: "msiexec.exe"; \
  Parameters: "/i ""{app}\msodbcsql.msi"" /qn IACCEPTMSODBCSQLLICENSETERMS=YES"; \
  StatusMsg: "Dang cai ODBC Driver cho SQL Server..."; \
  Flags: waituntilterminated; Check: NeedsOdbcDriver

; --- 2. Mo firewall cong HTTP ---
Filename: "netsh.exe"; \
  Parameters: "advfirewall firewall add rule name=""{#AppName} {#HttpPort}"" dir=in action=allow protocol=TCP localport={#HttpPort}"; \
  StatusMsg: "Dang mo cong tuong lua {#HttpPort}..."; \
  Flags: runhidden waituntilterminated

; --- 3. Dang ky Windows Service bang NSSM ---
Filename: "{app}\nssm.exe"; Parameters: "install {#ServiceName} ""{app}\{#ExeName}"""; Flags: runhidden waituntilterminated
Filename: "{app}\nssm.exe"; Parameters: "set {#ServiceName} AppDirectory ""{app}"""; Flags: runhidden waituntilterminated
Filename: "{app}\nssm.exe"; Parameters: "set {#ServiceName} DisplayName ""{#AppName}"""; Flags: runhidden waituntilterminated
Filename: "{app}\nssm.exe"; Parameters: "set {#ServiceName} Start SERVICE_AUTO_START"; Flags: runhidden waituntilterminated
Filename: "{app}\nssm.exe"; Parameters: "set {#ServiceName} AppStdout ""{app}\Logs\api.log"""; Flags: runhidden waituntilterminated
Filename: "{app}\nssm.exe"; Parameters: "set {#ServiceName} AppStderr ""{app}\Logs\api-error.log"""; Flags: runhidden waituntilterminated
Filename: "{app}\nssm.exe"; Parameters: "set {#ServiceName} AppRotateFiles 1"; Flags: runhidden waituntilterminated

; --- 4. Khoi dong service ---
Filename: "{app}\nssm.exe"; Parameters: "start {#ServiceName}"; \
  StatusMsg: "Dang khoi dong dich vu {#AppName}..."; Flags: runhidden waituntilterminated

[UninstallRun]
; Dung + go service truoc khi xoa file
Filename: "{app}\nssm.exe"; Parameters: "stop {#ServiceName}"; Flags: runhidden waituntilterminated; RunOnceId: "StopSvc"
Filename: "{app}\nssm.exe"; Parameters: "remove {#ServiceName} confirm"; Flags: runhidden waituntilterminated; RunOnceId: "RemoveSvc"
Filename: "netsh.exe"; Parameters: "advfirewall firewall delete rule name=""{#AppName} {#HttpPort}"""; Flags: runhidden waituntilterminated; RunOnceId: "DelFw"

[UninstallDelete]
Type: filesandordirs; Name: "{app}\Logs"

[Code]
{ Tao .env tu .env.template neu may khach chua co (khong ghi de cau hinh da chinh) }
procedure CurStepChanged(CurStep: TSetupStep);
var
  EnvFile, TplFile: string;
begin
  if CurStep = ssPostInstall then
  begin
    EnvFile := ExpandConstant('{app}\.env');
    TplFile := ExpandConstant('{app}\.env.template');
    if (not FileExists(EnvFile)) and FileExists(TplFile) then
      FileCopy(TplFile, EnvFile, False);
  end;
end;

{ Chi cai ODBC Driver neu chua co (kiem tra khoa registry cua Driver 17) }
function NeedsOdbcDriver: Boolean;
begin
  Result := not RegKeyExists(HKLM,
    'SOFTWARE\ODBC\ODBCINST.INI\ODBC Driver 17 for SQL Server');
end;
