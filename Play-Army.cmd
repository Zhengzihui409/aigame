@echo off
setlocal
cd /d "%~dp0"
if exist ".env.local" for /f "tokens=1,* delims==" %%A in (.env.local) do if "%%A"=="AIGAME_TOOLS_ROOT" set "AIGAME_TOOLS_ROOT=%%B"
set "GODOT=%AIGAME_TOOLS_ROOT%\Godot-4.8\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT%" (
  echo Please open game\project.godot with Godot 4.8.
  pause
  exit /b 1
)
if not exist "game\.godot\imported" (
  "%GODOT%" --headless --path game --import
  if errorlevel 1 exit /b 1
)
"%GODOT%" --path game res://army.tscn %*
exit /b %errorlevel%
