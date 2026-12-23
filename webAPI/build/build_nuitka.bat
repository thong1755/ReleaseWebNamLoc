@echo off
REM ============================================================================
REM  Build NamLoc Web API -> NamLocAPI.exe (Nuitka standalone, giau source)
REM  Chay file nay tren MAY DEV (may ban), KHONG phai may khach.
REM  Yeu cau: Python 3.11 + Internet (Nuitka tu tai MinGW64 lan dau).
REM ============================================================================
setlocal enabledelayedexpansion

REM --- Ve thu muc webAPI (cha cua thu muc build) ---
cd /d "%~dp0\.."
echo [i] Thu muc lam viec: %CD%

REM --- 1. Tao/ kich hoat venv danh rieng cho build ---
if not exist ".venv_build" (
    echo [i] Tao moi truong ao .venv_build ...
    python -m venv .venv_build || goto :err
)
call ".venv_build\Scripts\activate.bat" || goto :err

python -m pip install --upgrade pip || goto :err
echo [i] Cai dependencies cua ung dung ...
pip install -r requirements.txt || goto :err
echo [i] Cai Nuitka ...
pip install nuitka || goto :err

REM --- 2. Don output cu ---
if exist "build\dist" rmdir /s /q "build\dist"

REM --- 3. Bien dich bang Nuitka ---
echo [i] Bat dau bien dich (lan dau co the mat 10-20 phut)...
python -m nuitka ^
  --standalone ^
  --assume-yes-for-downloads ^
  --output-dir=build\dist ^
  --output-filename=NamLocAPI.exe ^
  --company-name=NamLoc ^
  --product-name="NamLoc Web API" ^
  --file-version=1.0.0 ^
  --product-version=1.0.0 ^
  --include-package=uvicorn ^
  --include-package=fastapi ^
  --include-package=starlette ^
  --include-package=anyio ^
  --include-package=sqlalchemy ^
  --include-module=sqlalchemy.dialects.mssql.pyodbc ^
  --include-package=pyodbc ^
  --include-package=pydantic ^
  --include-package=pydantic_core ^
  --include-package=dotenv ^
  --include-package=multipart ^
  --include-package=h11 ^
  --include-package=httptools ^
  --include-package=websockets ^
  --include-package=requests ^
  --include-package=certifi ^
  main.py || goto :err

REM Nuitka xuat ra: build\dist\main.dist\  (chua NamLocAPI.exe + thu vien)
set "DIST=build\dist\main.dist"
if not exist "%DIST%\NamLocAPI.exe" (
    echo [ERROR] Khong tim thay NamLocAPI.exe trong %DIST%
    goto :err
)

REM --- 4. Copy webAPP (Flutter) vao canh exe ---
echo [i] Copy webAPP ...
xcopy /e /i /y "..\webAPP" "%DIST%\webAPP" >nul || goto :err

REM --- 5. Copy cac asset cho installer vao canh exe de Inno gom 1 cho ---
echo [i] Copy asset cho installer ...
if exist "build\msodbcsql.msi" copy /y "build\msodbcsql.msi" "%DIST%\" >nul
if exist "build\nssm.exe"      copy /y "build\nssm.exe"      "%DIST%\" >nul
if exist "build\env.template"  copy /y "build\env.template"  "%DIST%\.env.template" >nul

echo.
echo [OK] Build xong! Ket qua o: %CD%\%DIST%
echo     Buoc tiep theo: mo build\installer.iss bang Inno Setup de tao setup.exe
echo.
goto :eof

:err
echo.
echo [ERROR] Build that bai. Xem log ben tren.
exit /b 1
