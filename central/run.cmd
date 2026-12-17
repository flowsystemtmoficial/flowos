@echo off
REM Atalho CMD -> PowerShell (FGA OS Dashboard C#)
setlocal
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0run.ps1" %*
exit /b %ERRORLEVEL%
