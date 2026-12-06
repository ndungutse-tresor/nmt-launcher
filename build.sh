#!/usr/bin/env bash
# Builds NMT Launcher on Linux/Kali. Run:  bash build.sh
set -e
cd "$(dirname "$0")"
flutter --version
# Adds the Gradle files for YOUR Flutter version (keeps the NMT files as they are).
# The --org and --project-name must stay exactly like this.
flutter create --platforms=android --org com.nmt --project-name nmt_launcher .
flutter pub get
flutter build apk --release
echo ""
echo "APK ready: build/app/outputs/flutter-apk/app-release.apk"
