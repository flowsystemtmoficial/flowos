@echo off
setlocal

set SCRIPT_DIR=%~dp0
set CLI_PATH=%SCRIPT_DIR%scripts\ai-team\cli.js

set CMD=%1
set ARG1=%2
set ARG2=%3

if "%CMD%"=="" (
    echo [AI-TEAM A360] Uso:
    echo   .\a360 status [M]
    echo   .\a360 travas [M]
    echo   .\a360 zoning [M] [slot]
    echo   .\a360 vamos [M]
    echo   .\a360 unlock
    exit /b 0
)

if /i "%CMD%"=="travas" (
    node "%CLI_PATH%" verify-contracts %ARG1%
    exit /b %ERRORLEVEL%
)

if /i "%CMD%"=="vamos" (
    echo.
    echo 🤖 [A360 MODO C - AUTONOMO]
    echo Verificando travas e orquestrando milestone [%ARG1%]...
    node "%CLI_PATH%" lock %ARG1%
    node "%CLI_PATH%" verify-contracts %ARG1%
    node "%CLI_PATH%" scheduler %ARG1%
    echo.
    echo ⚡ ATENCAO:
    echo Para que o Antigravity codifique e integre os slots autonomamente,
    echo envie a instrucao no CHAT DO ANTIGRAVITY:
    echo   ^/a360:vamos %ARG1%
    echo.
    exit /b 0
)

node "%CLI_PATH%" %CMD% %ARG1% %ARG2%
