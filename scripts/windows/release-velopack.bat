@echo off
setlocal EnableExtensions
title FGAOS GrillFlow Velopack

REM ============================================================
REM  Um clique: build Windows + pack Velopack + publish VPS
REM  Uso:
REM    release-velopack.bat
REM    release-velopack.bat bragas
REM    release-velopack.bat bragas local
REM ============================================================

set "SLUG=%~1"
if "%SLUG%"=="" set "SLUG=bragas"
set "BACKEND=%~2"
if "%BACKEND%"=="" set "BACKEND=vps"

REM Raiz do repo = scripts/windows/../..
set "SCRIPT_DIR=%~dp0"
for %%I in ("%SCRIPT_DIR%..\..") do set "ROOT=%%~fI"

REM Fallback dual-boot
if not exist "%ROOT%\run.sh" set "ROOT=C:\Users\dass\fgaos"
if not exist "%ROOT%\run.sh" (
  echo [ERRO] run.sh nao encontrado.
  echo Esperado em: %ROOT%
  pause
  exit /b 1
)

cd /d "%ROOT%"
echo.
echo ============================================================
echo  GrillFlow Velopack
echo  Pasta:   %ROOT%
echo  Slug:    %SLUG%
echo  Backend: %BACKEND%
echo ============================================================
echo.

REM --- Git Bash ---
set "BASH="
where bash >nul 2>&1 && for /f "delims=" %%B in ('where bash') do (
  set "BASH=%%B"
  goto :bash_found
)
if exist "C:\Program Files\Git\bin\bash.exe" set "BASH=C:\Program Files\Git\bin\bash.exe"
if exist "C:\Program Files (x86)\Git\bin\bash.exe" set "BASH=C:\Program Files (x86)\Git\bin\bash.exe"
:bash_found
if not defined BASH (
  echo [ERRO] Git Bash nao encontrado. Instale Git for Windows.
  pause
  exit /b 1
)

REM --- Checagens rapidas ---
where flutter >nul 2>&1 || (
  echo [ERRO] Flutter nao esta no PATH.
  pause
  exit /b 1
)
where node >nul 2>&1 || (
  echo [ERRO] Node.js nao esta no PATH.
  pause
  exit /b 1
)
where dotnet >nul 2>&1 || (
  echo [ERRO] .NET SDK nao encontrado. Instale .NET 8+.
  pause
  exit /b 1
)

echo [1/3] Habilitando Flutter Windows desktop...
call flutter config --enable-windows-desktop >nul 2>&1

echo [2/3] Garantindo ferramenta vpk...
dotnet tool update -g vpk >nul 2>&1
if errorlevel 1 dotnet tool install -g vpk
set "PATH=%PATH%;%USERPROFILE%\.dotnet\tools"

echo [3/3] Build + Velopack + publish...
echo.
"%BASH%" -lc "cd '%ROOT%' && export PATH=\"$PATH:$HOME/.dotnet/tools\" && ./run.sh grillflow wl-velopack -s '%SLUG%' --backend '%BACKEND%' -y"
set "EC=%ERRORLEVEL%"

echo.
if "%EC%"=="0" (
  echo ============================================================
  echo  OK. Setup em: frontend\build\velopack\%SLUG%\
  echo  Update URL: https://api.fgaos.com.br/downloads/windows/%SLUG%/
  echo ============================================================
) else (
  echo ============================================================
  echo  FALHOU ^(codigo %EC%^). Veja o log acima.
  echo  Se so o upload falhou, no Linux: ./run.sh grillflow velopack-publish -s %SLUG%
  echo ============================================================
)

echo.
pause
exit /b %EC%
