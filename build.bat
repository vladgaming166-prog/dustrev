@echo off
setlocal EnableExtensions
cd /d "%~dp0"

echo DustRev Windows build
echo.

set "GODOT="
where godot >nul 2>&1 && set "GODOT=godot"
if not defined GODOT where godot.exe >nul 2>&1 && set "GODOT=godot.exe"
if not defined GODOT if exist "%ProgramFiles%\Godot\Godot.exe" set "GODOT=%ProgramFiles%\Godot\Godot.exe"
if not defined GODOT (
    echo Godot 4 was not found on PATH.
    echo Install Godot 4.7.2 and add the editor executable to PATH.
    echo https://godotengine.org/download/archive/4.7.2-stable/
    exit /b 1
)

set "VERSION="
for /f "delims=" %%V in ('"%GODOT%" --version') do set "VERSION=%%V"
echo Found %GODOT%  %VERSION%
echo %VERSION% | findstr /R /C:"^4\." >nul
if errorlevel 1 (
    echo This project needs Godot 4. The executable reported: %VERSION%
    exit /b 1
)

for /f "tokens=1-4 delims=." %%a in ("%VERSION%") do set "TEMPLATE=%%a.%%b.%%c.%%d"
set "TEMPLATE_DIR=%APPDATA%\Godot\export_templates\%TEMPLATE%"
set "TEMPLATE_EXE=%TEMPLATE_DIR%\windows_release_x86_64.exe"
if not exist "%TEMPLATE_EXE%" (
    echo Export templates for %TEMPLATE% were not found.
    echo Expected: %TEMPLATE_EXE%
    echo Download Godot_v%TEMPLATE%_export_templates.tpz from the matching Godot release,
    echo rename it to .zip, and extract it into:
    echo   %TEMPLATE_DIR%
    exit /b 1
)
echo Export templates: %TEMPLATE_DIR%
echo.

echo Importing resources...
"%GODOT%" --headless --path "%~dp0." --import --quit
if errorlevel 1 (
    echo Import failed.
    exit /b 1
)

echo Validating project...
"%GODOT%" --headless --path "%~dp0." res://scenes/dev/validate.tscn
if errorlevel 1 (
    echo Validation failed. The Windows build was not exported.
    exit /b 1
)

if not exist "dist" mkdir "dist"
echo Exporting Windows release...
"%GODOT%" --headless --path "%~dp0." --export-release "Windows Desktop" "%~dp0dist\DustRev.exe"
if errorlevel 1 (
    echo Export failed.
    exit /b 1
)
if not exist "dist\DustRev.exe" (
    echo dist\DustRev.exe was not created.
    exit /b 1
)
if not exist "dist\DustRev.pck" (
    echo dist\DustRev.pck was not created. The export preset must keep embed_pck disabled.
    exit /b 1
)

echo Packing portable zip...
powershell -NoProfile -Command "Compress-Archive -Force -Path 'dist\DustRev.exe','dist\DustRev.pck' -DestinationPath 'dist\DustRev-Windows.zip'"
if errorlevel 1 (
    echo Zip failed.
    exit /b 1
)
if not exist "dist\DustRev-Windows.zip" (
    echo dist\DustRev-Windows.zip was not created.
    exit /b 1
)

echo.
echo Portable build:
echo   dist\DustRev.exe
echo   dist\DustRev.pck
echo   dist\DustRev-Windows.zip
exit /b 0
