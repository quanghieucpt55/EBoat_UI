@echo off
cd /d "D:\Projects\EBoatHMI\build\Desktop_Qt_6_11_2_MSVC2022_64bit_Debug"
set "PATH=C:\Qt\6.11.2\msvc2022_64\bin;%PATH%"
REM GPU raster — gần Chrome hơn; KHÔNG dùng --disable-gpu
set "QTWEBENGINE_CHROMIUM_FLAGS=--enable-gpu-rasterization --enable-zero-copy --ignore-gpu-blocklist --enable-features=CanvasOopRasterization"
start "" "D:\Projects\EBoatHMI\build\Desktop_Qt_6_11_2_MSVC2022_64bit_Debug\appEBoatHMI.exe" --development
