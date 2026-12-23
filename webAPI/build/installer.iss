; ============================================================================
;  NamLoc Web API - bộ cài Inno Setup 6 (6.4 trở lên)
;  Cài: backend đã biên dịch (NamLocAPI.exe, không có source) + Flutter webAPP
;       + ODBC Driver 17 for SQL Server + chạy nền (Scheduled Task SYSTEM lúc khởi động)
;       + mở firewall cổng 8000 + tạo .env kết nối CSDL datacanxe của phần mềm cân.
;  Không build trực tiếp file này: chạy build_setup.ps1 (biên dịch, gom file, truyền mật khẩu).
; ============================================================================
#define AppName      "NamLoc Web API"
#define TaskName     "NamLocAPI"
#define ExeName      "NamLocAPI.exe"
#define HttpPort     "8000"
#ifndef AppVersion
  #define AppVersion "1.0.0"
#endif
#ifndef BuildStamp
  #define BuildStamp GetDateTimeString('yyyymmdd', '', '')
#endif
#ifndef StageDir
  #define StageDir "stage"
#endif
#ifndef DefaultDbPassword
  #define DefaultDbPassword ""
#endif
#ifndef SetupPassword
  #error Thiếu SetupPassword: chạy build_setup.ps1 (đọc build\setup_password.local.txt)
#endif

[Setup]
AppId={{6F0B8E2A-4C1D-4B7E-9A55-2D3C8E1F7A90}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion} ({#BuildStamp})
AppPublisher=NamLoc
DefaultDirName={autopf}\NamLoc\WebAPI
UsePreviousAppDir=yes
DisableProgramGroupPage=yes
OutputDir=Output
OutputBaseFilename=NamLoc_WebAPI_Setup_{#BuildStamp}
UninstallDisplayIcon={app}\{#ExeName}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
PrivilegesRequired=admin
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=6.3
; Hỏi mật khẩu khi mở bộ cài; mã hóa file bên trong (gồm mật khẩu DB điền sẵn)
Password={#SetupPassword}
Encryption=yes

[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"

[Dirs]
Name: "{app}\Logs"
; Thư mục ảnh dùng chung với phần mềm cân (người dùng thường ghi được)
Name: "{code:GetPicturePath}"; Permissions: users-modify; Flags: uninsneveruninstall

[Files]
Source: "{#StageDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "prereqs\msodbcsql.msi"; DestDir: "{tmp}"; Flags: deleteafterinstall; Check: NeedsOdbcDriver

[Run]
Filename: "msiexec.exe"; Parameters: "/i ""{tmp}\msodbcsql.msi"" /qn /norestart IACCEPTMSODBCSQLLICENSETERMS=YES"; \
  StatusMsg: "Đang cài ODBC Driver 17 for SQL Server..."; Flags: runhidden waituntilterminated; Check: NeedsOdbcDriver
Filename: "netsh.exe"; Parameters: "advfirewall firewall delete rule name=""{#AppName} {#HttpPort}"""; Flags: runhidden waituntilterminated
Filename: "netsh.exe"; Parameters: "advfirewall firewall add rule name=""{#AppName} {#HttpPort}"" dir=in action=allow protocol=TCP localport={#HttpPort}"; \
  StatusMsg: "Đang mở firewall cổng {#HttpPort}..."; Flags: runhidden waituntilterminated
; Chạy nền: task SYSTEM lúc khởi động máy, gọi run_service.cmd (tự chạy lại khi chương trình dừng)
Filename: "schtasks.exe"; Parameters: "/Create /F /TN ""{#TaskName}"" /SC ONSTART /RU SYSTEM /RL HIGHEST /TR ""\""{app}\run_service.cmd\"""""; \
  StatusMsg: "Đang đăng ký chạy nền..."; Flags: runhidden waituntilterminated
Filename: "powershell.exe"; Parameters: "-NoProfile -Command ""$s = (Get-ScheduledTask -TaskName '{#TaskName}').Settings; $s.ExecutionTimeLimit = 'PT0S'; $s.DisallowStartIfOnBatteries = $false; $s.StopIfGoingOnBatteries = $false; Set-ScheduledTask -TaskName '{#TaskName}' -Settings $s"""; \
  Flags: runhidden waituntilterminated
Filename: "schtasks.exe"; Parameters: "/Run /TN ""{#TaskName}"""; StatusMsg: "Đang khởi động {#AppName}..."; Flags: runhidden waituntilterminated
Filename: "http://localhost:{#HttpPort}/webapp/"; Description: "Mở trang giám sát (http://localhost:{#HttpPort}/webapp/)"; Flags: postinstall shellexec nowait skipifsilent unchecked

[UninstallRun]
Filename: "schtasks.exe"; Parameters: "/End /TN ""{#TaskName}"""; Flags: runhidden waituntilterminated; RunOnceId: "EndTask"
Filename: "taskkill.exe"; Parameters: "/F /IM {#ExeName}"; Flags: runhidden waituntilterminated; RunOnceId: "KillExe"
Filename: "schtasks.exe"; Parameters: "/Delete /F /TN ""{#TaskName}"""; Flags: runhidden waituntilterminated; RunOnceId: "DelTask"
Filename: "netsh.exe"; Parameters: "advfirewall firewall delete rule name=""{#AppName} {#HttpPort}"""; Flags: runhidden waituntilterminated; RunOnceId: "DelFw"

[UninstallDelete]
Type: filesandordirs; Name: "{app}\Logs"
Type: files; Name: "{app}\.env"

[Code]
var
  DbPage: TInputQueryWizardPage;
  PicPage: TInputDirWizardPage;

function PrevAppDir: String;
begin
  Result := '';
  RegQueryStringValue(HKLM, 'Software\Microsoft\Windows\CurrentVersion\Uninstall\{6F0B8E2A-4C1D-4B7E-9A55-2D3C8E1F7A90}_is1',
    'InstallLocation', Result);
end;

{ Đọc giá trị KEY=... trong .env của lần cài trước (cài lại/cập nhật giữ cấu hình cũ) }
function OldEnv(const Key, Default: String): String;
var
  Lines: TArrayOfString;
  I: Integer;
  Dir, Line: String;
begin
  Result := Default;
  Dir := PrevAppDir;
  if (Dir = '') or not LoadStringsFromFile(AddBackslash(Dir) + '.env', Lines) then Exit;
  for I := 0 to GetArrayLength(Lines) - 1 do
  begin
    Line := Trim(Lines[I]);
    if Pos(Key + '=', Line) = 1 then
    begin
      Result := Copy(Line, Length(Key) + 2, MaxInt);
      Exit;
    end;
  end;
end;

procedure InitializeWizard;
begin
  DbPage := CreateInputQueryPage(wpSelectDir, 'Kết nối CSDL phần mềm cân',
    'Máy chủ SQL Server có CSDL datacanxe',
    'Cài trên máy chủ trạm cân: giữ 127.0.0.1. Tài khoản clientapp do bộ cài phần mềm cân tạo.' + #13#10 +
    'Cài im lặng: /DBSERVER=... /DBUSER=... /DBPASS=... /PICTURE=...');
  DbPage.Add('Máy chủ SQL (IP hoặc tên):', False);
  DbPage.Add('Cổng:', False);
  DbPage.Add('Tài khoản SQL:', False);
  DbPage.Add('Mật khẩu:', True);
  DbPage.Values[0] := ExpandConstant('{param:DBSERVER|' + OldEnv('DB_SERVER', '127.0.0.1') + '}');
  DbPage.Values[1] := ExpandConstant('{param:DBPORT|' + OldEnv('DB_PORT', '1433') + '}');
  DbPage.Values[2] := ExpandConstant('{param:DBUSER|' + OldEnv('DB_USERNAME', 'clientapp') + '}');
  DbPage.Values[3] := ExpandConstant('{param:DBPASS|' + OldEnv('DB_PASSWORD', '{#DefaultDbPassword}') + '}');

  PicPage := CreateInputDirPage(DbPage.ID, 'Thư mục ảnh', 'Nơi phần mềm cân lưu ảnh camera',
    'Phải trùng đường dẫn ảnh trong phần mềm cân (bảng imageprocess, mặc định C:\Picture).', False, '');
  PicPage.Add('');
  PicPage.Values[0] := ExpandConstant('{param:PICTURE|' + OldEnv('PICTURE_BASE_PATH', 'C:\Picture') + '}');
end;

function GetPicturePath(Param: String): String;
begin
  Result := RemoveBackslashUnlessRoot(PicPage.Values[0]);
end;

function NextButtonClick(CurPageID: Integer): Boolean;
begin
  Result := True;
  if (CurPageID = DbPage.ID) and ((Trim(DbPage.Values[0]) = '') or (Trim(DbPage.Values[2]) = '') or (DbPage.Values[3] = '')) then
  begin
    MsgBox('Hãy nhập máy chủ, tài khoản và mật khẩu SQL.', mbError, MB_OK);
    Result := False;
  end;
end;

function NeedsOdbcDriver: Boolean;
begin
  Result := not RegKeyExists(HKLM, 'SOFTWARE\ODBC\ODBCINST.INI\ODBC Driver 17 for SQL Server');
end;

{ Cài lại / cập nhật: dừng bản đang chạy để ghi đè được file }
function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Code: Integer;
begin
  Exec('schtasks.exe', '/End /TN "{#TaskName}"', '', SW_HIDE, ewWaitUntilTerminated, Code);
  Exec('taskkill.exe', '/F /IM {#ExeName}', '', SW_HIDE, ewWaitUntilTerminated, Code);
  Result := '';
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  Env, EnvFile: String;
  Code: Integer;
begin
  { ssInstall: trước khi chép file và trước các lệnh [Run] khởi động chương trình }
  if CurStep <> ssInstall then Exit;
  ForceDirectories(ExpandConstant('{app}'));
  EnvFile := ExpandConstant('{app}\.env');
  Env := '# Cau hinh NamLoc Web API (bo cai tao). Sua xong: schtasks /End /TN {#TaskName} roi schtasks /Run /TN {#TaskName}' + #13#10 +
         'DB_SERVER=' + Trim(DbPage.Values[0]) + #13#10 +
         'DB_PORT=' + Trim(DbPage.Values[1]) + #13#10 +
         'DB_NAME=datacanxe' + #13#10 +
         'DB_USERNAME=' + Trim(DbPage.Values[2]) + #13#10 +
         'DB_PASSWORD=' + DbPage.Values[3] + #13#10 +
         'DB_DRIVER=ODBC Driver 17 for SQL Server' + #13#10 +
         'DB_TRUSTED_CONNECTION=no' + #13#10 +
         'PICTURE_BASE_PATH=' + GetPicturePath('') + #13#10;
  SaveStringToFile(EnvFile, Env, False);
  { .env có mật khẩu DB: chỉ Administrators và SYSTEM đọc được }
  Exec('icacls.exe', '"' + EnvFile + '" /inheritance:r /grant:r *S-1-5-32-544:F *S-1-5-18:F',
       '', SW_HIDE, ewWaitUntilTerminated, Code);
end;
