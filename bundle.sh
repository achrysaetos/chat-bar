#!/bin/sh
set -e
cd "$(dirname "$0")"
swift build -c release
APP=build/ChatBar.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp .build/release/ChatBar "$APP/Contents/MacOS/"
cp Info.plist "$APP/Contents/"
codesign --force --sign - "$APP"
echo "Built $APP"

# `open` only reactivates a running copy, so quit it before launching the new build.
pkill -x ChatBar || true
while pgrep -x ChatBar >/dev/null; do sleep 0.1; done
rm -rf /Applications/ChatBar.app
cp -R "$APP" /Applications/
open /Applications/ChatBar.app
echo "Installed and launched /Applications/ChatBar.app"
