@echo off
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0Launcher.ps1" -Restore
if errorlevel 1 pause
