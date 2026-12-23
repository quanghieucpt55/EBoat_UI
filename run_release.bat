@echo off
REM Ban Release — WebEngine nhanh hon Debug rat nhieu
cd /d "D:\Projects\EBoatHMI\build\Release"
if not exist "appEBoatHMI.exe" (
  echo Thieu appEBoatHMI.exe Release.
  pause
  exit /b 1
)
set "PATH=D:\Projects\EBoatHMI\build\Release;C:\Qt\6.11.2\msvc2022_64\bin;%PATH%"
set "QTWEBENGINE_CHROMIUM_FLAGS=--enable-gpu-rasterization --enable-zero-copy --ignore-gpu-blocklist --enable-features=CanvasOopRasterization"
start "" "D:\Projects\EBoatHMI\build\Release\appEBoatHMI.exe" --development
