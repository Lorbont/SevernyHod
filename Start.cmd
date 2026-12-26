@echo off
setlocal
cd /d "%~dp0"
if defined GODOT4 if exist "%GODOT4%" goto run
set "GODOT4=%USERPROFILE%\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64.exe"
if exist "%GODOT4%" goto run
for %%F in (godot4.exe godot.exe) do if not "%%~$PATH:F"=="" set "GODOT4=%%~$PATH:F"
if exist "%GODOT4%" goto run
echo Godot 4 not found. Set GODOT4 to the full executable path or import project.godot in Godot.
pause
exit /b 1
:run
if not exist ".godot\imported\railworker.glb-*.scn" start "" /wait "%GODOT4%" --headless --path "%CD%" --import
start "" "%GODOT4%" --path "%CD%" -- %*
