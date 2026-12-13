#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")"

VER=1.0
APP=build/WindowSnap.app
MIN_MACOS=11.0
SIGN_ID="${CODESIGN_ID:--}"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

swiftc -O -target "arm64-apple-macos${MIN_MACOS}" -o build/WindowSnap-arm64 main.swift
swiftc -O -target "x86_64-apple-macos${MIN_MACOS}" -o build/WindowSnap-x86_64 main.swift
lipo -create build/WindowSnap-arm64 build/WindowSnap-x86_64 -output "$APP/Contents/MacOS/WindowSnap"
rm -f build/WindowSnap-arm64 build/WindowSnap-x86_64

if [[ ! -f build/AppIcon.icns || icon.swift -nt build/AppIcon.icns ]]; then
  rm -rf build/icon.iconset
  mkdir -p build/icon.iconset
  swiftc -o build/icongen icon.swift
  build/icongen build/icon1024.png
  for sz in 16 32 128 256 512; do
    sips -z "$sz" "$sz" build/icon1024.png --out "build/icon.iconset/icon_${sz}x${sz}.png" >/dev/null
    sips -z $((sz*2)) $((sz*2)) build/icon1024.png --out "build/icon.iconset/icon_${sz}x${sz}@2x.png" >/dev/null
  done
  iconutil -c icns build/icon.iconset -o build/AppIcon.icns
fi
cp build/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>WindowSnap</string>
<key>CFBundleDisplayName</key><string>WindowSnap</string>
<key>CFBundleIdentifier</key><string>com.jorgegalician.windowsnap</string>
<key>CFBundleExecutable</key><string>WindowSnap</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>${VER}</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>${MIN_MACOS}</string>
<key>LSUIElement</key><true/>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
P

strip -x "$APP/Contents/MacOS/WindowSnap"
if [[ "$SIGN_ID" == "-" ]]; then
  codesign --force --sign - "$APP"
else
  codesign --force --options runtime --timestamp --sign "$SIGN_ID" "$APP"
fi
rm -f "build/WindowSnap-${VER}.zip"
ditto -c -k --keepParent "$APP" "build/WindowSnap-${VER}.zip"
du -sh "$APP" "build/WindowSnap-${VER}.zip"
