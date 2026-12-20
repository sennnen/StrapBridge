#!/bin/bash
# Build the recorder as a signed app, which macOS requires before it will allow Bluetooth.
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release --product StrapRecorder
app=build/StrapRecorder.app
mkdir -p "$app/Contents/MacOS"
cp "$(swift build -c release --show-bin-path)/StrapRecorder" "$app/Contents/MacOS/"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>StrapRecorder</string>
<key>CFBundleIdentifier</key><string>dev.strapbridge.recorder</string>
<key>CFBundleExecutable</key><string>StrapRecorder</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSUIElement</key><true/>
<key>NSBluetoothAlwaysUsageDescription</key><string>StrapBridge syncs your own strap to this Mac.</string>
</dict></plist>
PLIST
codesign --force --sign - "$app"
echo "$app"
