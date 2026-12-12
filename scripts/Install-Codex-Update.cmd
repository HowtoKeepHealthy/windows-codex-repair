@echo off
setlocal
set "PSModulePath=%SystemRoot%\System32\WindowsPowerShell\v1.0\Modules"
title Codex Store Update
echo Check the package details before typing UPDATE.
echo Save your work first. Close Codex from the system tray if possible.
echo.
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0Install-Codex.ps1" -Interactive
if errorlevel 1 echo Update failed. Keep this window open and note the error code.
echo.
pause
