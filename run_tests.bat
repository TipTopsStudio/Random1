@echo off
powershell -NoProfile -File "%~dp0tools\test.ps1" %*
exit /b %errorlevel%
