@echo off
setlocal
cd /d "%~dp0"
where py >nul 2>nul
if not errorlevel 1 (
  py -3 setup.py
  goto :finished
)
where python >nul 2>nul
if not errorlevel 1 (
  python setup.py
  goto :finished
)
echo Python 3.10 or later with Tkinter is required. Download from https://www.python.org/downloads/windows/
:finished
echo.
pause
