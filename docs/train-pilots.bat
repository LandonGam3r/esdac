@echo off
rem Lets the computer pilots practise against themselves. The game uses the result by itself at the next start.
cd /d "%~dp0"
set "OUT=%APPDATA%\Godot\app_userdata\WW2 Flight Test Bed\trained.txt"
set "IN=pilot.txt"
if exist "%OUT%" set "IN=%OUT%"
set MIN=60
set /p "MIN=How many minutes? Press Enter for 60: "
set /a THREADS=%NUMBER_OF_PROCESSORS%-1
if %THREADS% LSS 1 set THREADS=1
echo Every improvement is saved. Close this window to stop early.
train_pilots.exe %MIN% %THREADS% "%IN%" "%OUT%"
pause
