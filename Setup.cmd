@echo off
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Setup.ps1"
set "RESULT=%ERRORLEVEL%"
echo Setup exit code: %RESULT%
echo If setup requested a restart, restart Windows and run Setup.cmd again.
echo Exit code 0 alone does NOT mean deployment is complete.
echo Logs and rollback: "%LOCALAPPDATA%\BlackReach-HOSAS\Gremlin-0.6"
pause
exit /b %RESULT%
