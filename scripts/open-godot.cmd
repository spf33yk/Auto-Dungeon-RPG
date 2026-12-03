@echo off
cd /d "%~dp0.."
node scripts/godot.mjs edit
if errorlevel 1 pause
