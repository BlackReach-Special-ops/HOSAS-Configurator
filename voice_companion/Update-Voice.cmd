@echo off
setlocal
call "%~dp0Install-Voice.cmd" --skill-only
exit /b %ERRORLEVEL%
