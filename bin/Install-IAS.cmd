@echo off
rem Instala el CLI ias: anade esta carpeta bin al PATH del usuario, prepara config.json
rem y comprueba los requisitos. Ejecutalo desde el clon de IA-SKILLS (~\.ias\bin\Install-IAS.cmd).
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0install-ias.ps1" %*
set "IAS_EXIT=%ERRORLEVEL%"
if "%~1"=="" if not defined IAS_NO_PAUSE pause
exit /b %IAS_EXIT%
