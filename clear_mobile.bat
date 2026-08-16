@echo off
REM ============================================================
REM JEJAK AMAN - QUICK CLEAR MOBILE ONLY
REM Date: 2026-08-16
REM ============================================================

set ADB=%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe

if not exist "%ADB%" (
    echo [31mADB not found at %ADB%[0m
    echo Please install Android SDK platform-tools.
    pause
    exit /b 1
)

echo.
echo ========================================
echo  JEJAK AMAN - CLEAR MOBILE DATA
echo ========================================
echo.

set GREEN=[92m
set YELLOW=[93m
set BLUE=[94m
set RESET=[0m

echo %YELLOW%This will clear app data on ALL connected devices%RESET%
echo Backend will NOT be touched.
echo.

echo %BLUE%Detecting devices...%RESET%
"%ADB%" devices
echo.

set device_count=0
for /f "tokens=1" %%i in ('"%ADB%" devices ^| findstr /v "List" ^| findstr /v "^$" ^| findstr "device"') do (
    set /a device_count+=1
)

if %device_count%==0 (
    echo %YELLOW%No devices found.%RESET%
    pause
    exit /b 0
)

echo Found %device_count% device(s)
echo.
set /p confirm="Clear app data on ALL devices? (y/n): "
if /i not "%confirm%"=="y" (
    echo Cancelled.
    exit /b 0
)

echo.
echo %BLUE%Clearing...%RESET%
for /f "tokens=1" %%i in ('"%ADB%" devices ^| findstr /v "List" ^| findstr /v "^$" ^| findstr "device"') do (
    echo Device: %%i
    "%ADB%" -s %%i shell pm clear com.example.ble_offline_poc
    echo %GREEN%  Cleared!%RESET%
    echo.
)

echo %GREEN%Done! App data cleared on all devices.%RESET%
echo You can now run the app fresh.
echo.
pause
