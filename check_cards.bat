@echo off
rem Double-click after editing cards
call "%USERPROFILE%\bin\godot.cmd" --headless --path "%~dp0." --script res://tests/check_cards.gd
pause
