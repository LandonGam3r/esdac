@echo off
rem A second way to draw the game, for when the normal start fails. Slower to start the first time.
start "" "%~dp0WW2FlightTestBed.exe" --rendering-driver d3d12
