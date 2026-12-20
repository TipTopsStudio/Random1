@echo off
powershell -NoProfile -File "%~dp0tools\setup.ps1" 
exit /b %errorlevel%
