@echo off
rem The other way to draw the game, for when the normal start fails.
start "" "%~dp0LoadPath.exe" --rendering-driver vulkan -- switched
