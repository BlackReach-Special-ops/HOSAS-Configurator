@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Setup-Native.ps1" -Mode Launch
if not "%ERRORLEVEL%"=="10" pause
