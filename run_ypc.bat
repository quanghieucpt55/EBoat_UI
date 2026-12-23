@echo off
REM Khoi dong EBoat HMI che do man hinh van hanh (kiosk) tren may YPC.
REM Dat file nay cung thu muc voi appEBoatHMI.exe (thu muc da deploy Qt).
cd /d "%~dp0"
if not exist "appEBoatHMI.exe" (
  echo Khong tim thay appEBoatHMI.exe trong %~dp0
  exit /b 1
)

REM Mo EBoat ngay khi dang nhap — khong cho timeout.
REM Neu thinh thoang WebEngine loi GPU luc cold-boot, them lai timeout ngan.

set "PATH=%~dp0;%PATH%"
set "QTWEBENGINE_CHROMIUM_FLAGS=--enable-gpu-rasterization --enable-zero-copy --ignore-gpu-blocklist --enable-features=CanvasOopRasterization"
start "" "%~dp0appEBoatHMI.exe" --ypc
