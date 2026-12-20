@echo off
powershell -NoProfile -File "%~dp0tools\demo.ps1" 
exit /b %errorlevel%
