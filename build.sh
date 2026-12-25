#!/bin/sh
# Builds build/Cue.app, signed for this Mac only. Set SIGN_IDENTITY to a Developer ID to sign it for others.
set -e
export PATH="$HOME/.blood/bin:$PATH"
cd "$(dirname "$0")"
A="build/Cue.app"
mkdir -p "$A/Contents/MacOS" "$A/Contents/Resources"
blood build cue.main --release -o "$A/Contents/MacOS/cue"
cp app/Info.plist "$A/Contents/Info.plist"
cp app/icon.icns "$A/Contents/Resources/icon.icns"
if [ -n "${SIGN_IDENTITY:-}" ]; then
    codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$A"
else
    codesign --force --sign - "$A"
fi
echo "Built $A"
