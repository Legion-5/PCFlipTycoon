@echo off
title Claude Code - PCFlipTycoon
cd /d "%~dp0"
set "PATH=%USERPROFILE%\.rokit\bin;%USERPROFILE%\.local\bin;%APPDATA%\npm;%PATH%"
claude --model opus --effort high "Read CLAUDE.md and docs/PLAN.md if it exists. Pull the latest changes from GitHub, then continue from where the project left off. If nothing has been started yet, begin with step 1 of 'How to work' in CLAUDE.md."
