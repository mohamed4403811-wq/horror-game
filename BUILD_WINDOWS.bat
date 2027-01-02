@echo off
setlocal
cd /d "%~dp0"

set "GODOT="
if exist "Godot_v4.8-stable_win64.exe" set "GODOT=%CD%\Godot_v4.8-stable_win64.exe"
if not defined GODOT where godot >nul 2>&1 && for /f "delims=" %%I in ('where godot') do if not defined GODOT set "GODOT=%%I"
if not defined GODOT where Godot_v4.8-stable_win64.exe >nul 2>&1 && for /f "delims=" %%I in ('where Godot_v4.8-stable_win64.exe') do if not defined GODOT set "GODOT=%%I"
if not defined GODOT (
    echo Godot 4.8 was not found. Add it to PATH or place Godot_v4.8-stable_win64.exe beside this launcher.
    exit /b 1
)

if not exist "build\reports" mkdir "build\reports"
py tools\hospital_asset_scanner.py > "build\reports\hospital_asset_scan.txt" 2>&1
if errorlevel 1 (
    type "build\reports\hospital_asset_scan.txt"
    exit /b 1
)
py -m py_compile tools\hospital_asset_scanner.py tools\fetch_hd_assets.py tools\generate_hd_decals.py tools\generate_branding_assets.py
if errorlevel 1 exit /b 1

"%GODOT%" --headless --editor --import --path .
if errorlevel 1 exit /b 1

for %%S in (verify_phase_9d2.gd verify_phase_9e.gd verify_phase_11.gd verify_phase_12.gd verify_phase_16a.gd) do (
    echo Running %%S
    "%GODOT%" --headless --verbose --path . --script "res://tools/%%S"
    if errorlevel 1 exit /b 1
)

if not exist "build\windows" mkdir "build\windows"
"%GODOT%" --headless --export-release "Windows Desktop" "build\windows\WARD9.exe"
if errorlevel 1 exit /b 1

if exist "HOW_TO_PLAY_WARD9.txt" copy /Y "HOW_TO_PLAY_WARD9.txt" "build\windows\HOW_TO_PLAY_WARD9.txt" >nul
echo BUILD_WINDOWS_OK
endlocal
