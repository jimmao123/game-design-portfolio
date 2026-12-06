@echo off
chcp 65001 >nul
rem Headless auto playthrough of the main path
if not exist "%~dp0_test" mkdir "%~dp0_test"
"D:\SteamLibrary\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe" --headless --path "%~dp0." --fixed-fps 60 -- --autotest --report="%~dp0_test\report.txt"
if %errorlevel%==0 (echo PASS) else (echo FAIL)
type "%~dp0_test\report.txt"
pause
