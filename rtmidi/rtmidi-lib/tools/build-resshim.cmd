@echo off
rem Bouwt resshim.exe (zie resshim.pas) met de 64-bit FPC van Lazarus.
rem Gebruik:  build-resshim.cmd [pad naar FPC-map met ppcx64.exe]
setlocal
set FPCBIN=%~1
if "%FPCBIN%"=="" set FPCBIN=C:\lazarus64\fpc\3.2.2\bin\x86_64-win64
if not exist "%FPCBIN%\fpc.exe" (
  echo fpc.exe niet gevonden in %FPCBIN%
  exit /b 1
)
cd /d "%~dp0"
"%FPCBIN%\fpc.exe" -Mdelphi -FU. -FE. resshim.pas
if errorlevel 1 exit /b 1
echo resshim.exe gebouwd in %~dp0
