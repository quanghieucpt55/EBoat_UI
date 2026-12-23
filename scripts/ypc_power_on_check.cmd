@echo off
echo === System ===
wmic computersystem get Model,Manufacturer /value
wmic bios get SerialNumber,SMBIOSBIOSVersion,Manufacturer /value
echo === Boot/Power (best-effort) ===
powercfg /availablesleepstates
powercfg /devicequery wake_armed
echo === Last wake ===
powercfg /lastwake
echo === AutoAdminLogon ===
reg query "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon" /v AutoAdminLogon
reg query "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon" /v Shell
echo DONE
