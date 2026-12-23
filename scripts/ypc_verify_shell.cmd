@echo off
reg query "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon" /v Shell
echo ---
type C:\Users\Admin\Downloads\Release\Release\eboat_shell.bat
echo ---
schtasks /Query /TN EBoatHMI /FO LIST | findstr /I "Status Task"
