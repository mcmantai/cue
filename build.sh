#!/bin/sh
# Builds "build/Cue Dev.app", for this Mac only. It has its own identifier, settings and shortcut, so it
# runs beside the released Cue. Set SIGN_IDENTITY to a Developer ID to build build/Cue.app for others.
set -e
cd "$(dirname "$0")"
if [ -n "${SIGN_IDENTITY:-}" ]; then NAME="Cue"; ICON="icon"; else NAME="Cue Dev"; ICON="icon-dev"; fi
A="build/$NAME.app"
mkdir -p "$A/Contents/MacOS" "$A/Contents/Resources"
swift build -c release --product cue
cp "$(swift build -c release --show-bin-path)/cue" "$A/Contents/MacOS/cue"
strip -x "$A/Contents/MacOS/cue"
cp app/Info.plist "$A/Contents/Info.plist"
cp "app/$ICON.icns" "$A/Contents/Resources/icon.icns"
if [ -n "${SIGN_IDENTITY:-}" ]; then
    codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$A"
else
    plutil -replace CFBundleName -string "$NAME" "$A/Contents/Info.plist"
    plutil -replace CFBundleDisplayName -string "$NAME" "$A/Contents/Info.plist"
    plutil -replace CFBundleIdentifier -string app.cue.launcher.dev "$A/Contents/Info.plist"
    codesign --force --sign - "$A"
fi
echo "Built $A"
