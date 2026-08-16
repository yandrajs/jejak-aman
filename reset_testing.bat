@echo off
REM ============================================================
REM JEJAK AMAN - RESET TESTING ENVIRONMENT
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
echo  JEJAK AMAN - RESET TESTING
echo ========================================
echo.

REM Colors for output
set RED=[91m
set GREEN=[92m
set YELLOW=[93m
set BLUE=[94m
set RESET=[0m

echo %YELLOW%WARNING: This will delete ALL testing data!%RESET%
echo.
echo What will be deleted:
echo   - Backend: All groups, sessions, GPS points
echo   - Mobile: All app data (token, SQLite, cache)
echo.
set /p confirm="Continue? (y/n): "
if /i not "%confirm%"=="y" (
    echo %RED%Cancelled.%RESET%
    exit /b 0
)

echo.
echo %BLUE%[1/4] Resetting Backend Database...%RESET%
cd BE
php artisan migrate:fresh --seed
if %errorlevel% neq 0 (
    echo %RED%Backend reset failed!%RESET%
    cd ..
    pause
    exit /b 1
)
echo %GREEN%Backend reset complete!%RESET%
cd ..

echo.
echo %BLUE%[2/4] Detecting Connected Devices...%RESET%
"%ADB%" devices
echo.

REM Get device list
for /f "tokens=1" %%i in ('"%ADB%" devices ^| findstr /v "List" ^| findstr /v "^$"') do (
    set device=%%i
    goto :found_device
)

:found_device
if "%device%"=="" (
    echo %YELLOW%No Android devices detected.%RESET%
    echo Skipping mobile data clear...
    goto :end_mobile
)

echo Found device: %device%
echo.
set /p clear_mobile="Clear mobile app data on this device? (y/n): "
if /i not "%clear_mobile%"=="y" goto :end_mobile

echo.
echo %BLUE%[3/4] Clearing Mobile App Data...%RESET%
"%ADB%" -s %device% shell pm clear com.example.ble_offline_poc
if %errorlevel% neq 0 (
    echo %YELLOW%Failed to clear app data. App might not be installed.%RESET%
) else (
    echo %GREEN%Mobile app data cleared!%RESET%
)

:end_mobile

echo.
echo %BLUE%[4/4] Verification...%RESET%
echo.
echo Backend Users:
cd BE
php artisan tinker --execute="echo User::count() . ' users';"
echo.
echo Backend Groups:
php artisan tinker --execute="echo App\Models\Group::count() . ' groups';"
cd ..

echo.
echo %GREEN%========================================%RESET%
echo %GREEN% RESET COMPLETE!%RESET%
echo %GREEN%========================================%RESET%
echo.
echo Next steps:
echo   1. Start backend: cd BE ^&^& php artisan serve --host=0.0.0.0 --port=8000
echo   2. Start ngrok: ngrok http 8000
echo   3. Run mobile app with new API_BASE_URL
echo.
echo Demo accounts (from seeder):
echo   Admin: admin@jejakaman.test / password
echo   User:  user@jejakaman.test / password
echo.
pause
