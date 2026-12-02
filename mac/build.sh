#!/bin/bash
# Builds "ACX Raid Macro.app" for Mac (Apple silicon and Intel) and zips it.
# Needs a Mac with the Xcode command line tools. GitHub runs this for every change (see .github/workflows/mac.yml).
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="ACX Raid Macro"
OUT="build"
rm -rf "$OUT"
mkdir -p "$OUT"

SDK="$(xcrun --sdk macosx --show-sdk-path)"
for ARCH in arm64 x86_64; do
    echo "Compiling for $ARCH"
    xcrun swiftc -O -swift-version 5 -target "$ARCH-apple-macos11.0" -sdk "$SDK" \
        Sources/*.swift -o "$OUT/acx-$ARCH"
done
lipo -create "$OUT/acx-arm64" "$OUT/acx-x86_64" -output "$OUT/acx-universal"

APP="$OUT/$APP_NAME.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$OUT/acx-universal" "$APP/Contents/MacOS/$APP_NAME"
chmod +x "$APP/Contents/MacOS/$APP_NAME"
cp Info.plist "$APP/Contents/Info.plist"
cp Resources/logo.png "$APP/Contents/Resources/logo.png"

ICONSET="$OUT/AppIcon.iconset"
mkdir -p "$ICONSET"
for S in 16 32 128 256 512; do
    D=$((S * 2))
    sips -z "$S" "$S" Resources/icon-1024.png --out "$ICONSET/icon_${S}x${S}.png" >/dev/null
    sips -z "$D" "$D" Resources/icon-1024.png --out "$ICONSET/icon_${S}x${S}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"

# Not signed by a paid Apple developer account: "ad-hoc" signing is what lets it start at all on Apple silicon.
codesign --force --deep --sign - "$APP"
codesign --verify --verbose "$APP"

(cd "$OUT" && ditto -c -k --keepParent "$APP_NAME.app" "ACX-Raid-Macro-mac.zip")
rm -rf "$ICONSET" "$OUT"/acx-*
lipo -archs "$APP/Contents/MacOS/$APP_NAME"
echo "Built $OUT/ACX-Raid-Macro-mac.zip"
