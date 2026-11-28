@echo off
setlocal
cd /d "%~dp0"
echo DustRev web build
where node >nul 2>&1
if errorlevel 1 (
  echo Node.js is not installed or not on PATH.
  pause
  exit /b 1
)
call npm install
if errorlevel 1 (
  echo Dependency install failed.
  pause
  exit /b 1
)
call npm run build
if errorlevel 1 (
  echo Build failed.
  pause
  exit /b 1
)
if not exist "web\dist\index.html" (
  echo Frontend output is missing: web\dist\index.html
  pause
  exit /b 1
)
if not exist "server\dist\index.js" (
  echo Backend output is missing: server\dist\index.js
  pause
  exit /b 1
)
echo.
echo Frontend dist: web\dist
echo Backend dist:  server\dist\index.js
echo Publishing web\dist does not deploy the multiplayer backend.
pause
exit /b 0
