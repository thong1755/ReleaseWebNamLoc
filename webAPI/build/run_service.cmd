@echo off
REM Chay NamLocAPI.exe nen (Scheduled Task "NamLocAPI", tai khoan SYSTEM, luc khoi dong may).
REM Chuong trinh dung (vd SQL Server chua san sang luc khoi dong) thi 10 giay sau chay lai.
cd /d "%~dp0"
if not exist "Logs" mkdir "Logs"
:loop
echo [%date% %time%] Khoi dong NamLocAPI >> "Logs\api.log"
"%~dp0NamLocAPI.exe" >> "Logs\api.log" 2>&1
echo [%date% %time%] NamLocAPI dung (ma %errorlevel%), chay lai sau 10 giay >> "Logs\api.log"
timeout /t 10 /nobreak >nul
goto loop
