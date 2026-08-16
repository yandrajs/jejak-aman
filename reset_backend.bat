@echo off
REM ============================================================
REM JEJAK AMAN - QUICK BACKEND RESET ONLY
REM Date: 2026-08-16
REM ============================================================

echo.
echo ========================================
echo  JEJAK AMAN - RESET BACKEND ONLY
echo ========================================
echo.

set GREEN=[92m
set YELLOW=[93m
set BLUE=[94m
set RED=[91m
set RESET=[0m

echo %YELLOW%This will reset backend database%RESET%
echo Mobile devices will NOT be touched.
echo.
echo What will be deleted:
echo   - All groups and group members
echo   - All hiking sessions
echo   - All GPS points
echo   - All safety events
echo   - Test users (except seeder users)
echo.

set /p confirm="Continue? (y/n): "
if /i not "%confirm%"=="y" (
    echo Cancelled.
    exit /b 0
)

echo.
echo %BLUE%Resetting database...%RESET%
cd BE
php artisan migrate:fresh --seed

if %errorlevel% neq 0 (
    echo %RED%Failed!%RESET%
    cd ..
    pause
    exit /b 1
)

echo.
echo %GREEN%Backend reset complete!%RESET%
echo.
echo %BLUE%Verification:%RESET%
php artisan tinker --execute="echo 'Users: ' . User::count();"
php artisan tinker --execute="echo 'Groups: ' . App\Models\Group::count();"
php artisan tinker --execute="echo 'Sessions: ' . App\Models\HikingSession::count();"

cd ..

echo.
echo %GREEN%Done!%RESET%
echo.
echo Available accounts:
echo   admin@jejakaman.test / password
echo   user@jejakaman.test / password
echo.
echo %YELLOW%Note: Mobile devices still have old tokens!%RESET%
echo Please logout and login again on all devices.
echo.
pause
