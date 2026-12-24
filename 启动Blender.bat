@echo off
setlocal
cd /d "%~dp0"
set PYTHONUTF8=1
python tools\dev.py blender
if errorlevel 1 (
  pause
  exit /b 1
)
