@echo off
REM Wrapper cu — chuyen sang VBS an (khong hien CMD).
wscript.exe //nologo //B "%~dp0eboat_shell.vbs"
exit /b %ERRORLEVEL%
