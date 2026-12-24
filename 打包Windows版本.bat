@echo off
setlocal
cd /d "%~dp0"
set PYTHONUTF8=1
python tools\dev.py build
if errorlevel 1 (
  pause
  exit /b 1
)
echo Done.
python -c "import time; time.sleep(2)"
exit /b 0
