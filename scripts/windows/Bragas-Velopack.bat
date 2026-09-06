@echo off
REM Atalho Desktop: Bragas Espetinhos — um clique
set "HERE=%~dp0"
if exist "%HERE%..\..\scripts\windows\release-velopack.bat" (
  call "%HERE%..\..\scripts\windows\release-velopack.bat" bragas vps
) else if exist "C:\Users\dass\fgaos\scripts\windows\release-velopack.bat" (
  call "C:\Users\dass\fgaos\scripts\windows\release-velopack.bat" bragas vps
) else (
  echo Script nao encontrado. Abra C:\Users\dass\fgaos\scripts\windows\release-velopack.bat
  pause
)
