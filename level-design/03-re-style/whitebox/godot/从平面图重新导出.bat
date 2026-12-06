@echo off
rem Regenerate data/level.json from make_plans.py
python "%~dp0tools\export_level.py"
pause
