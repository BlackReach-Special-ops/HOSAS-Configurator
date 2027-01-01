@echo off
setlocal
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Setup-Native.ps1" -Mode Prepare
set "RESULT=%ERRORLEVEL%"
if "%RESULT%"=="3010" goto :restart
if "%RESULT%"=="10" goto :complete
if not "%RESULT%"=="0" goto :failed
where py >nul 2>nul
if not errorlevel 1 (
  py -3 -c "import sys,tkinter; assert sys.version_info >= (3,10)" >nul 2>nul
  if not errorlevel 1 (
    py -3 setup.py
    goto :finished
  )
)
where python >nul 2>nul
if not errorlevel 1 (
  python -c "import sys,tkinter; assert sys.version_info >= (3,10)" >nul 2>nul
  if not errorlevel 1 (
    python setup.py
    goto :finished
  )
)
echo Python 3.10 or later with Tkinter is required. No existing Python is changed.
where winget >nul 2>nul
if errorlevel 1 goto :pythonmanual
choice /C YN /M "Install official Python from the Windows Package Manager"
if errorlevel 2 goto :pythonmanual
winget install --id Python.Python.3.14 --exact --source winget --scope user
if errorlevel 1 goto :failed
echo Python installer finished. Close this window and run Setup.cmd again.
pause
exit /b 3010
:pythonmanual
echo Install Python with Tkinter from https://www.python.org/downloads/windows/ then rerun Setup.cmd.
pause
exit /b 1
:restart
echo RESTART REQUIRED - Restart Windows and run this Setup.cmd again.
echo This is NOT a completed installation.
pause
exit /b 3010
:complete
echo Deployment files verified and Gremlin launch requested. Test activation before playing.
pause
exit /b 0
:failed
echo SETUP STOPPED - check the latest log under "%LOCALAPPDATA%\BlackReach-HOSAS\Native-Advanced".
pause
exit /b 1
:finished
set "RESULT=%ERRORLEVEL%"
if "%RESULT%"=="3010" goto :restart
if "%RESULT%"=="10" goto :complete
echo Setup window closed. If deployment was not reported, setup is incomplete.
pause
exit /b %RESULT%
