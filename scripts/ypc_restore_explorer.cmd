@echo off
reg add "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon" /v Shell /t REG_SZ /d explorer.exe /f
schtasks /Change /TN "EBoatHMI" /ENABLE >nul 2>&1
echo RESTORED explorer.exe - reboot de ap dung.
