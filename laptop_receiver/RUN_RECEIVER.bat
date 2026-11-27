@echo off
cd /d "%~dp0"
title AirMouse UDP Receiver
echo ============================================
echo   Installing requirements & starting Receiver
echo ============================================
if exist "..\..\1_Quick_Web_AirMouse\.venv\Scripts\python.exe" (
    "..\..\1_Quick_Web_AirMouse\.venv\Scripts\python.exe" receiver.py
) else (
    py -3 -m pip install -r requirements.txt --quiet
    py -3 receiver.py
)
pause
