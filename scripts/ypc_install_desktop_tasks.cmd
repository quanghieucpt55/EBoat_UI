@echo off
set "DIR=C:\Users\Admin\Downloads\Release\Release"
set "WSCRIPT=wscript.exe"
set "HIDDEN=%DIR%\run_hidden.vbs"

schtasks /Delete /TN EBoatOpenDesktop /F >nul 2>&1
schtasks /Delete /TN EBoatRestoreShell /F >nul 2>&1
schtasks /Delete /TN EBoatRelaunch /F >nul 2>&1
schtasks /Delete /TN EBoatHMI /F >nul 2>&1

REM Cua so CMD an via run_hidden.vbs
schtasks /Create /TN EBoatOpenDesktop /TR "\"%WSCRIPT%\" //nologo //B \"%HIDDEN%\" \"%DIR%\ypc_open_desktop.cmd\"" /SC ONCE /ST 23:59 /SD 01/01/2099 /RL HIGHEST /F /IT
schtasks /Create /TN EBoatRestoreShell /TR "\"%WSCRIPT%\" //nologo //B \"%HIDDEN%\" \"%DIR%\ypc_restore_kiosk_shell.cmd\"" /SC ONCE /ST 23:59 /SD 01/01/2099 /RL HIGHEST /F /IT
schtasks /Create /TN EBoatRelaunch /TR "\"%WSCRIPT%\" //nologo //B \"%HIDDEN%\" \"%DIR%\ypc_relaunch_eboat.cmd\"" /SC ONCE /ST 23:59 /SD 01/01/2099 /RL HIGHEST /F /IT

REM Khi Winlogon Shell = eboat_shell.vbs thi KHONG tao task ONLOGON EBoatHMI —
REM neu bat ca hai se mo 2 instance, tranh COM1 → instance sau bao "Mat ket noi trung tam".
REM Chi bat lai EBoatHMI khi dang dung explorer.exe lam shell.
schtasks /Delete /TN EBoatHMI /F >nul 2>&1

echo DESKTOP_TASKS_HIDDEN_OK
schtasks /Query /FO TABLE | findstr /I EBoat
