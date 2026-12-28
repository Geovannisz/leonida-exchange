@echo off
setlocal
"%~dp0tools\Leonida-Recover.exe" %*
set "rc=%errorlevel%"
if "%rc%"=="0" (timeout /t 10 >nul) else (pause)
exit /b %rc%
