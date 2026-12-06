@echo off
setlocal
set UE=D:\UE_5.8
set PROJ=%~dp0..\RE9CareCenter.uproject
echo === Build editor module ===
call "%UE%\Engine\Build\BatchFiles\Build.bat" RE9CareCenterEditor Win64 Development -Project="%PROJ%" -WaitMutex
if errorlevel 1 exit /b 1
echo === Generate level (headless) ===
"%UE%\Engine\Binaries\Win64\UnrealEditor-Cmd.exe" "%PROJ%" -run=pythonscript -script="%~dp0make_level.py" -unattended -nullrhi -nosplash -nop4 -stdout -FullStdOutLogOutput
