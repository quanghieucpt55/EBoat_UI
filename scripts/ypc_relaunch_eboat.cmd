@echo off
REM Khoi dong lai EBoat fullscreen tren session man hinh.
taskkill /F /IM appEBoatHMI.exe /T >nul 2>&1
taskkill /F /IM explorer.exe >nul 2>&1
timeout /t 2 /nobreak >nul

cd /d "C:\Users\Admin\Downloads\Release\Release"
if not exist "appEBoatHMI.exe" (
  echo NO_EXE
  exit /b 1
)

start "" "C:\Users\Admin\Downloads\Release\Release\appEBoatHMI.exe" --ypc
timeout /t 3 /nobreak >nul

tasklist | find /I "appEBoatHMI.exe" >nul
if errorlevel 1 (
  echo FAIL
  exit /b 1
)

echo RELAUNCHED
exit /b 0
