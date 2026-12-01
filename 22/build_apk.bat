@echo off
echo ===================================================
echo   Sham Taxi V4 - APK Builder
echo ===================================================
call flutter create . --project-name sham_taxi --org sy.shamtaxi --platforms=android
call flutter pub get
call flutter build apk --release
echo.
echo ===================================================
echo File location: build\app\outputs\flutter-apk\app-release.apk
echo ===================================================
pause
