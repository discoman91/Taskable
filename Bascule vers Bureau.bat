@echo off
rem Adapte le projet au poste Bureau (voir bascule.ps1).
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0bascule.ps1" -Vers Bureau %*
pause
