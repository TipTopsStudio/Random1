@echo off
powershell -NoProfile -File "%~dp0tools\build.ps1" -Target template_release
exit /b %errorlevel%
