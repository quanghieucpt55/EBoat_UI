@echo off
REM Cai dat EBoat HMI tu khoi dong tren may YPC (Windows).
REM Chay 1 lan: chuot phai > Run as administrator. Go bo: install_ypc.bat /uninstall
setlocal
cd /d "%~dp0"

net session >nul 2>&1
if errorlevel 1 (
  echo [LOI] Can chay bang quyen Administrator: chuot phai file nay ^> Run as administrator.
  pause
  exit /b 1
)

if /i "%~1"=="/uninstall" (
  schtasks /Delete /TN "EBoatHMI" /F
  echo Da go tu khoi dong EBoat HMI.
  pause
  exit /b 0
)

if not exist "%~dp0appEBoatHMI.exe" (
  echo [LOI] Khong thay appEBoatHMI.exe trong %~dp0
  pause
  exit /b 1
)
if not exist "%~dp0run_ypc.bat" (
  echo [LOI] Khong thay run_ypc.bat trong %~dp0
  pause
  exit /b 1
)

echo [1/3] Cai Visual C++ Redistributable x64...
if exist "%~dp0vc_redist.x64.exe" (
  "%~dp0vc_redist.x64.exe" /install /quiet /norestart
  echo       xong ^(ma thoat %errorlevel%; 0 hoac 1638 = da co san^)
) else (
  echo       bo qua - khong co vc_redist.x64.exe, dung DLL kem theo thu muc
)

echo [2/3] Dang ky tu chay khi dang nhap Windows...
schtasks /Create /TN "EBoatHMI" /TR "\"%~dp0run_ypc.bat\"" /SC ONLOGON /RL HIGHEST /F
if errorlevel 1 (
  echo [LOI] Khong tao duoc tac vu tu khoi dong.
  pause
  exit /b 1
)

echo [3/3] Khong tat man hinh / khong ngu khi cam dien...
powercfg /change monitor-timeout-ac 0
powercfg /change standby-timeout-ac 0
powercfg /change hibernate-timeout-ac 0

echo.
echo Hoan tat. Buoc cuoi: bat tu dang nhap Windows.
echo Cua so netplwiz se mo: bo chon "Users must enter a user name and password..."
echo roi bam OK va nhap mat khau tai khoan. Sau do khoi dong lai may de kiem tra.
start "" netplwiz
pause
