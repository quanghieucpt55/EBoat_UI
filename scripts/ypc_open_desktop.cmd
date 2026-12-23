@echo off
REM Mo desktop Windows day du (taskbar + nen) khi Shell dang la EBoat.
REM Goi qua run_hidden.vbs / scheduled task — khong hien CMD.
set "KIOSK_SHELL=wscript.exe //nologo //B C:\Users\Admin\Downloads\Release\Release\eboat_shell.vbs"

reg add "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon" /v Shell /t REG_SZ /d explorer.exe /f >nul
reg add "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon" /v AutoRestartShell /t REG_DWORD /d 1 /f >nul

taskkill /F /IM explorer.exe >nul 2>&1
timeout /t 1 /nobreak >nul

start "" "%SystemRoot%\explorer.exe"
timeout /t 2 /nobreak >nul

tasklist /FI "IMAGENAME eq explorer.exe" | find /I "explorer.exe" >nul
if errorlevel 1 start "" "%SystemRoot%\explorer.exe"

REM Tra registry ve EBoat (VBS an) cho lan boot sau.
reg add "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon" /v Shell /t REG_SZ /d "%KIOSK_SHELL%" /f >nul

exit /b 0
