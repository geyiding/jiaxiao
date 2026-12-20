@echo off
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Play-UrhoX.ps1" %*
if errorlevel 1 pause
