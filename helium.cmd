@echo off
rem Helium for Windows: runs helium.ps1 with Windows PowerShell.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0helium.ps1" %*
exit /b %ERRORLEVEL%
