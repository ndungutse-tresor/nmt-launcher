@echo off
REM Builds NMT Launcher on Windows. Double-click this file or run: build.bat
cd /d "%~dp0"
call flutter --version
REM Adds the Gradle files for YOUR Flutter version (keeps the NMT files as they are).
REM The --org and --project-name must stay exactly like this.
call flutter create --platforms=android --org com.nmt --project-name nmt_launcher .
call flutter pub get
call flutter build apk --release
echo.
echo APK ready: build\app\outputs\flutter-apk\app-release.apk
pause
