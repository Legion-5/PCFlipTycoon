@echo off
title Rojo - PCFlipTycoon (leave this window open)
cd /d "%~dp0"
set "PATH=%USERPROFILE%\.rokit\bin;%PATH%"
rojo serve
echo.
echo Rojo stopped. Press any key to close.
pause >nul
