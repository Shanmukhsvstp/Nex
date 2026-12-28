#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ "$(uname -s)" != Darwin ]]; then
  echo "Run this on a Mac with Xcode, CocoaPods, and Flutter installed."
  exit 1
fi
for cmd in flutter xcodebuild pod; do
  command -v "$cmd" >/dev/null || { echo "Install $cmd first."; exit 1; }
done
flutter precache --ios
flutter pub get --enforce-lockfile
flutter build ios --config-only --no-codesign --debug
(cd ios && pod install)
echo "In Xcode, select Runner > Signing & Capabilities. Choose your team and a unique bundle identifier. Select your iPhone and press Run."
open ios/Runner.xcworkspace
