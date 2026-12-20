@echo off
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0Publisher\Release.ps1"
if errorlevel 1 pause
