@echo off
title Toolbox (PDF + YT)
cd /d "%~dp0"
"%~dp0python\python.exe" "%~dp0launcher.py"
if errorlevel 1 pause
