@echo off
setlocal
cd /d "%~dp0"
if not exist "build\reports" mkdir "build\reports"

set "GODOT="
if exist "Godot_v4.8-stable_win64.exe" set "GODOT=%CD%\Godot_v4.8-stable_win64.exe"
if not defined GODOT where godot >nul 2>&1 && for /f "delims=" %%I in ('where godot') do if not defined GODOT set "GODOT=%%I"
if not defined GODOT where Godot_v4.8-stable_win64.exe >nul 2>&1 && for /f "delims=" %%I in ('where Godot_v4.8-stable_win64.exe') do if not defined GODOT set "GODOT=%%I"

set "HAS_PACKS=0"
for /d %%D in ("DROP_PACKS_HERE\*") do if /I not "%%~nxD"=="" set "HAS_PACKS=1"
for %%Z in ("DROP_PACKS_HERE\*.zip") do set "HAS_PACKS=1"

if "%HAS_PACKS%"=="1" (
    py tools\hospital_asset_scanner.py > "build\reports\hospital_asset_scan.txt" 2>&1
    if errorlevel 1 (
        type "build\reports\hospital_asset_scan.txt"
        pause
        exit /b 1
    )
    type "build\reports\hospital_asset_scan.txt"
) else (
    > "build\reports\hospital_asset_scan.txt" echo No Fab packs found in DROP_PACKS_HERE; using clean fallback assets.
    type "build\reports\hospital_asset_scan.txt"
)

if not defined GODOT (
    echo Godot 4.8 was not found. Add it to PATH or place Godot_v4.8-stable_win64.exe beside this launcher.
    pause
    exit /b 1
)

"%GODOT%" --headless --editor --import --path .
if errorlevel 1 (
    echo Godot import failed.
    pause
    exit /b 1
)

"%GODOT%" --path .
endlocal
