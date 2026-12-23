@echo off
REM Thay shell Windows bang EBoat (VBS an, khong hien CMD). Can quyen Admin.
set "DIR=C:\Users\Admin\Downloads\Release\Release"
set "SHELLVBS=%DIR%\eboat_shell.vbs"
set "SHELLCMD=wscript.exe //nologo //B %SHELLVBS%"

if not exist "%DIR%\appEBoatHMI.exe" (
  echo [LOI] Khong thay appEBoatHMI.exe
  exit /b 1
)

copy /Y "%~dp0eboat_shell.vbs" "%SHELLVBS%" >nul
copy /Y "%~dp0eboat_shell.bat" "%DIR%\eboat_shell.bat" >nul
copy /Y "%~dp0run_hidden.vbs" "%DIR%\run_hidden.vbs" >nul

REM Backup shell cu
reg query "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon" /v Shell > "%DIR%\shell_backup.txt" 2>nul

reg add "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon" /v Shell /t REG_SZ /d "%SHELLCMD%" /f
if errorlevel 1 (
  echo [LOI] Khong ghi duoc Winlogon Shell
  exit /b 1
)

echo DONE - Shell = %SHELLCMD%
echo Khoi dong lai may de ap dung.
