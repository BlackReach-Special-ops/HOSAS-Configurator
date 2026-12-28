@echo off
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Setup.ps1"
set "RESULT=%ERRORLEVEL%"
echo Setup exit code: %RESULT%
echo If setup did not display Deployment complete, resume after any requested restart.
echo Logs and rollback: "%LOCALAPPDATA%\BlackReach-HOSAS\Gremlin-0.6"
pause
exit /b %RESULT%
