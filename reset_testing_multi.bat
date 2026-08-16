@echo off
REM ============================================================
REM JEJAK AMAN - RESET TESTING (MULTI-DEVICE)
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
echo  Multi-Device Support
echo ========================================
echo.

set RED=[91m
set GREEN=[92m
set YELLOW=[93m
set BLUE=[94m
set RESET=[0m

echo %YELLOW%WARNING: This will delete ALL testing data!%RESET%
echo.
echo What will be deleted:
echo   - Backend: All groups, sessions, GPS points
echo   - Mobile: All app data on ALL connected devices
echo.
set /p confirm="Continue? (y/n): "
if /i not "%confirm%"=="y" (
    echo %RED%Cancelled.%RESET%
    exit /b 0
)

echo.
echo %BLUE%[1/5] Resetting Backend Database...%RESET%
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
echo %BLUE%[2/5] Detecting Connected Devices...%RESET%
"%ADB%" devices
echo.

REM Count devices
set device_count=0
for /f "tokens=1" %%i in ('"%ADB%" devices ^| findstr /v "List" ^| findstr /v "^$" ^| findstr "device"') do (
    set /a device_count+=1
)

if %device_count%==0 (
    echo %YELLOW%No Android devices detected.%RESET%
    echo Skipping mobile data clear...
    goto :verification
)

echo Found %device_count% device(s)
echo.
set /p clear_mobile="Clear mobile app data on ALL devices? (y/n): "
if /i not "%clear_mobile%"=="y" goto :verification

echo.
echo %BLUE%[3/5] Clearing Mobile App Data on ALL Devices...%RESET%
for /f "tokens=1" %%i in ('"%ADB%" devices ^| findstr /v "List" ^| findstr /v "^$" ^| findstr "device"') do (
    echo Clearing data on device: %%i
    "%ADB%" -s %%i shell pm clear com.example.ble_offline_poc
    if %errorlevel% neq 0 (
        echo %YELLOW%  - Failed to clear %%i%RESET%
    ) else (
        echo %GREEN%  - Cleared %%i%RESET%
    )
)

:verification
echo.
echo %BLUE%[4/5] Verification...%RESET%
echo.
echo Backend Status:
cd BE
echo - Users:
php artisan tinker --execute="echo '  Total: ' . User::count();"
echo - Groups:
php artisan tinker --execute="echo '  Total: ' . App\Models\Group::count();"
echo - Sessions:
php artisan tinker --execute="echo '  Total: ' . App\Models\HikingSession::count();"
cd ..

echo.
echo %BLUE%[5/5] Summary%RESET%
echo.
echo %GREEN%========================================%RESET%
echo %GREEN% RESET COMPLETE!%RESET%
echo %GREEN%========================================%RESET%
echo.
echo Backend: %GREEN%Clean%RESET% (seeder data only)
echo Mobile:  %GREEN%Clean%RESET% (%device_count% device(s) cleared)
echo.
echo %YELLOW%Next Steps:%RESET%
echo.
echo 1. Start Backend:
echo    cd BE
echo    php artisan serve --host=0.0.0.0 --port=8000
echo.
echo 2. Start Ngrok:
echo    ngrok http 8000
echo.
echo 3. Run Mobile (Device A):
echo    cd FE_MOBILE
echo    flutter run -d DEVICE_A_ID --dart-define=API_BASE_URL=https://YOUR_NGROK_URL/api/v1
echo.
echo 4. Run Mobile (Device B):
echo    flutter run -d DEVICE_B_ID --dart-define=API_BASE_URL=https://YOUR_NGROK_URL/api/v1
echo.
echo %YELLOW%Demo Accounts (from seeder):%RESET%
echo   Admin: admin@jejakaman.test / password
echo   User:  user@jejakaman.test / password
echo.
echo %YELLOW%Register New Users:%RESET%
echo   Or register fresh users for testing:
echo   - Device A: Register as "Andi"
echo   - Device B: Register as "Budi"
echo.
pause
