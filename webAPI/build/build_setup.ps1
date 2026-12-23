# Đóng gói NamLoc Web API thành bộ cài (giấu source):
#   1. Biên dịch backend bằng Nuitka (MSVC của Visual Studio) -> build\dist\main.dist\NamLocAPI.exe
#   2. Gom file vào build\stage: exe + thư viện, webAPP (config.js trỏ về chính server), run_service.cmd,
#      .env.template, msodbcsql.msi (ODBC Driver 17)
#   3. Gọi Inno Setup -> build\Output\NamLoc_WebAPI_Setup_<yyyyMMdd>.exe (có mật khẩu)
# Chạy:  powershell -ExecutionPolicy Bypass -File webAPI\build\build_setup.ps1 [-SkipCompile]
param(
    [switch]$SkipCompile,                 # dùng lại build\dist có sẵn (chỉ đóng gói lại)
    [string]$SetupPassword = '',          # bỏ trống: đọc build\setup_password.local.txt
    [string]$DbPassword = ''              # mật khẩu DB điền sẵn trong bộ cài; bỏ trống: đọc build\db_password.local.txt
)
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot                     # webAPI\build
$api = Split-Path $here                   # webAPI
$repo = Split-Path $api                   # WebNamLoc
$dist = Join-Path $here 'dist\main.dist'
$stage = Join-Path $here 'stage'
$version = '1.0.0'
$stamp = Get-Date -Format 'yyyyMMdd'

# 1. Nuitka
if (-not $SkipCompile) {
    Push-Location $api
    try {
        if (-not (Test-Path '.venv_build\Scripts\python.exe')) {
            Write-Host 'Tạo môi trường ảo .venv_build ...'
            python -m venv .venv_build
            if ($LASTEXITCODE -ne 0) { throw 'Không tạo được .venv_build (cần Python 3.11).' }
        }
        $py = Join-Path $api '.venv_build\Scripts\python.exe'
        & $py -m pip install --disable-pip-version-check -q -r requirements.txt nuitka ordered-set zstandard
        if ($LASTEXITCODE -ne 0) { throw 'pip install thất bại.' }
        if (Test-Path (Join-Path $here 'dist')) { Remove-Item -Recurse -Force (Join-Path $here 'dist') }
        # Có Visual Studio C++ (MSVC) thì dùng; không có thì Nuitka tự tải MinGW64 (lần đầu, cần Internet)
        $vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
        $hasMsvc = (Test-Path $vswhere) -and (& $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath)
        $compiler = if ($hasMsvc) { '--msvc=latest' } else { '--mingw64' }
        Write-Host "Biên dịch bằng Nuitka ($compiler, lần đầu mất 10-30 phút)..."
        $nuitkaArgs = @('-m', 'nuitka', '--standalone', $compiler, '--assume-yes-for-downloads',
            "--output-dir=$here\dist", '--output-filename=NamLocAPI.exe',
            '--company-name=NamLoc', '--product-name=NamLoc Web API',
            "--file-version=$version", "--product-version=$version",
            '--include-package=uvicorn', '--include-package=fastapi', '--include-package=starlette',
            '--include-package=anyio', '--include-package=sqlalchemy', '--include-module=sqlalchemy.dialects.mssql.pyodbc',
            '--include-package=pyodbc', '--include-package=pydantic', '--include-package=pydantic_core',
            '--include-package=dotenv', '--include-package=multipart', '--include-package=h11',
            '--include-package=httptools', '--include-package=websockets', '--include-package=requests',
            '--include-package=certifi', '--nofollow-import-to=*.tests', 'main.py')
        & $py @nuitkaArgs
        if ($LASTEXITCODE -ne 0) { throw 'Nuitka biên dịch thất bại.' }
    } finally { Pop-Location }
}
if (-not (Test-Path (Join-Path $dist 'NamLocAPI.exe'))) { throw "Không thấy NamLocAPI.exe trong $dist" }

# 2. Gom file
if (Test-Path $stage) { Remove-Item -Recurse -Force $stage }
robocopy $dist $stage /E /NFL /NDL /NJH /NJS /NP | Out-Null
if ($LASTEXITCODE -ge 8) { throw 'Chép kết quả Nuitka thất bại.' }
robocopy (Join-Path $repo 'webAPP') (Join-Path $stage 'webAPP') /E /NFL /NDL /NJH /NJS /NP | Out-Null
if ($LASTEXITCODE -ge 8) { throw 'Chép webAPP thất bại.' }
# webAPP được chính API phục vụ ở http://<máy>:8000/webapp/ -> gọi API về đúng máy đang mở trang,
# thay cho địa chỉ duckdns dùng khi phát triển
$cfg = Join-Path $stage 'webAPP\config.js'
$js = [IO.File]::ReadAllText($cfg, [Text.Encoding]::UTF8)
$js2 = [regex]::Replace($js, "apiBaseUrl:\s*'[^']*'", 'apiBaseUrl: window.location.origin')
if ($js2 -eq $js) { throw 'Không sửa được apiBaseUrl trong webAPP\config.js' }
[IO.File]::WriteAllText($cfg, $js2, (New-Object Text.UTF8Encoding $false))
Copy-Item (Join-Path $here 'run_service.cmd') $stage
Copy-Item (Join-Path $here 'env.template') (Join-Path $stage '.env.template')
$msi = @((Join-Path $here 'msodbcsql.msi'), (Join-Path $api 'msodbcsql.msi')) | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $msi) { throw 'Thiếu msodbcsql.msi (ODBC Driver 17 for SQL Server x64).' }
New-Item -ItemType Directory -Force (Join-Path $here 'prereqs') | Out-Null
Copy-Item $msi (Join-Path $here 'prereqs\msodbcsql.msi') -Force
Get-ChildItem $stage -Recurse -Filter '.env' | Remove-Item -Force   # không đóng gói .env của máy dev

# 3. Inno Setup
$iscc = @("${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe", "$env:ProgramFiles\Inno Setup 6\ISCC.exe",
          "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $iscc) { throw 'Chưa cài Inno Setup 6 (winget install JRSoftware.InnoSetup).' }
function Read-Local([string]$name) {
    $f = Join-Path $here $name
    if (Test-Path $f) { return ([IO.File]::ReadAllText($f, [Text.Encoding]::UTF8)).Trim() }
    return ''
}
if (-not $SetupPassword) { $SetupPassword = Read-Local 'setup_password.local.txt' }
if (-not $DbPassword) { $DbPassword = Read-Local 'db_password.local.txt' }
if (-not $SetupPassword) { throw 'Thiếu mật khẩu bộ cài: tạo build\setup_password.local.txt hoặc truyền -SetupPassword.' }
foreach ($v in $SetupPassword, $DbPassword) { if ($v.Contains('"')) { throw 'Mật khẩu không được chứa dấu ".' } }

& $iscc "/DAppVersion=$version" "/DBuildStamp=$stamp" "/DStageDir=$stage" "/DSetupPassword=$SetupPassword" "/DDefaultDbPassword=$DbPassword" (Join-Path $here 'installer.iss')
if ($LASTEXITCODE -ne 0) { throw 'Inno Setup báo lỗi.' }
Write-Host "Xong: $(Join-Path $here "Output\NamLoc_WebAPI_Setup_$stamp.exe")"
