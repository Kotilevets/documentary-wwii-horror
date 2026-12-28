@echo off
setlocal
rem Internal candidate. Never use the original Witness user:// profile.
for %%I in ("%~dp0..\build") do set "BUILD=%%~fI"
set "PACK=%BUILD%\final113\WWII-Witness-113-final-audit-local.pck"
set "ENGINE_DIR=%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe"
set "ENGINE=%ENGINE_DIR%\Godot_v4.7.2-stable_win64.exe"
if not exist "%PACK%" (
  echo Candidate pack is missing. See docs\AUDIT_113.md.
  pause
  exit /b 1
)
if not exist "%ENGINE%" (
  echo Godot 4.7.2 was not found in the expected WinGet folder.
  pause
  exit /b 1
)
rem Keep shader-cache path short on Windows, still fully isolated from real saves.
set "PROFILE_ROOT=%LOCALAPPDATA%\WWII-Witness-Audit113"
set "PROFILE=%PROFILE_ROOT%\player"
if /I "%~1"=="--headless-test" (
  set "PROFILE=%PROFILE_ROOT%\headless-smoke"
  set "ENGINE=%ENGINE_DIR%\Godot_v4.7.2-stable_win64_console.exe"
)
if /I "%~1"=="--graphical-test" (
  set "PROFILE=%PROFILE_ROOT%\graphical-smoke"
  set "ENGINE=%ENGINE_DIR%\Godot_v4.7.2-stable_win64_console.exe"
)
if not exist "%PROFILE%" mkdir "%PROFILE%"
if not exist "%PROFILE%" (
  echo Cannot create isolated candidate profile.
  pause
  exit /b 1
)
set "APPDATA=%PROFILE%"
set "LOCALAPPDATA=%PROFILE%"
set "HOME=%PROFILE%"
set "XDG_DATA_HOME=%PROFILE%"
set "XDG_CONFIG_HOME=%PROFILE%"
set "XDG_CACHE_HOME=%PROFILE%"
pushd "%BUILD%"
if /I "%~1"=="--headless-test" (
  "%ENGINE%" --headless --main-pack "%PACK%" --quit-after 12
) else if /I "%~1"=="--graphical-test" (
  "%ENGINE%" --main-pack "%PACK%" --resolution 1280x720 --quit-after 120
) else (
  "%ENGINE%" --main-pack "%PACK%"
)
set "RESULT=%ERRORLEVEL%"
popd
exit /b %RESULT%
