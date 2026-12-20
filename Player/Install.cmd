@echo off
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0Launcher.ps1" -Install
if errorlevel 1 pause
