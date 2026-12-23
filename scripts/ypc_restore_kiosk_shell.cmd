@echo off
REM Tra Winlogon Shell ve EBoat (VBS an) cho lan boot sau — khong tat Explorer hien tai.
set "SHELLCMD=wscript.exe //nologo //B C:\Users\Admin\Downloads\Release\Release\eboat_shell.vbs"
reg add "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon" /v Shell /t REG_SZ /d "%SHELLCMD%" /f >nul
exit /b 0
