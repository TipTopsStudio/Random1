@echo off
powershell -NoProfile -File "%~dp0tools\scan.ps1" %*
exit /b %errorlevel%
