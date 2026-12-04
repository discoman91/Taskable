@echo off
rem Adapte le projet au poste Maison (voir bascule.ps1).
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0bascule.ps1" -Vers Maison %*
pause
