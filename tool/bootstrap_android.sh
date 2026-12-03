#!/usr/bin/env bash
# Adds the Gradle wrapper (gradlew + wrapper jar) that cannot be stored in this repo
# template. Safe to run repeatedly. Requires the Flutter SDK on PATH.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ -f android/gradlew ] && [ -f android/gradle/wrapper/gradle-wrapper.jar ]; then
  echo "Gradle wrapper already present."
  exit 0
fi
tmp="$(mktemp -d)"
( cd "$tmp" && flutter create --platforms=android --project-name chess_royale_tmp --org com.chessroyale tmpapp >/dev/null )
cp "$tmp/tmpapp/android/gradlew" android/gradlew
cp "$tmp/tmpapp/android/gradlew.bat" android/gradlew.bat
mkdir -p android/gradle/wrapper
cp "$tmp/tmpapp/android/gradle/wrapper/gradle-wrapper.jar" android/gradle/wrapper/gradle-wrapper.jar
chmod +x android/gradlew
rm -rf "$tmp"
echo "Gradle wrapper installed."
