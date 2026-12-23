@echo off
reg query "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon" /v Shell
echo ---
tasklist | findstr /I explorer
echo ---
powershell -NoProfile -Command "if (Get-Process explorer -EA SilentlyContinue) { 'EXPLORER_PROCESS_OK' } else { 'NO_EXPLORER' }"
