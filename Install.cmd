@echo off
setlocal EnableExtensions DisableDelayedExpansion
set "PSModulePath="
set "LX_PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if exist "%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe" set "LX_PS=%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%LX_PS%" goto :missing
if not exist "%~dp0Install.ps1" goto :missing
if not exist "%~dp0languages.psv" goto :missing
if not exist "%~dp0managed.sha256" goto :missing
if "%~1"=="" goto :normal
if not "%~2"=="" goto :normal
if not exist "%~1" goto :normal
"%LX_PS%" -NoProfile -ExecutionPolicy Bypass -STA -File "%~dp0Install.ps1" -AutoRepair -Drop -Runner "%~f1"
goto :finish
:normal
"%LX_PS%" -NoProfile -ExecutionPolicy Bypass -STA -File "%~dp0Install.ps1" -AutoRepair %*
:finish
if not errorlevel 1 exit /b 0
if "%~1"=="" pause
exit /b 1
:missing
echo Leonida Exchange - ZIP: Extract All / Windows PowerShell 5.1 x64
pause
exit /b 1
