#!/bin/zsh
# Builds build/Bonmot.app (universal: Apple silicon + Intel).
#   ./build.sh                     sign with your Apple Development / Developer ID
#                                  certificate if you have one, else ad-hoc
#   SIGN_IDENTITY="Developer ID Application: …" ./build.sh   (used by release.sh)
set -e
cd "${0:A:h}"
APP="build/Bonmot.app"
rm -rf build && mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" build/obj

for arch in arm64 x86_64; do
  swiftc -O -target $arch-apple-macos13.0 -o build/obj/Bonmot-$arch app/main.swift app/Drawing.swift
done
lipo -create -output "$APP/Contents/MacOS/Bonmot" build/obj/Bonmot-arm64 build/obj/Bonmot-x86_64

cp app/Info.plist "$APP/Contents/"
cp app/bonmot.sh "$APP/Contents/Resources/" && chmod +x "$APP/Contents/Resources/bonmot.sh"
# the icon script has top-level code, so run it as one file together with the shared shapes
cat app/Drawing.swift tools/make-icon.swift > build/obj/make-icon.swift
swift build/obj/make-icon.swift build/AppIcon.iconset docs/icon.png
iconutil -c icns -o "$APP/Contents/Resources/AppIcon.icns" build/AppIcon.iconset

xattr -cr "$APP"   # synced folders (iCloud, Dropbox…) add Finder metadata that codesign rejects

if [[ -z "$SIGN_IDENTITY" ]]; then
  SIGN_IDENTITY="$(security find-identity -v -p codesigning 2>/dev/null \
    | grep -oE '"(Developer ID Application|Apple Development): [^"]+"' | head -1 | tr -d '"')"
fi
if [[ -n "$SIGN_IDENTITY" ]]; then
  codesign --force --options runtime --timestamp=none --sign "$SIGN_IDENTITY" "$APP" >/dev/null 2>&1 \
    || codesign --force --options runtime --sign "$SIGN_IDENTITY" "$APP"
  echo "Built $APP (signed: $SIGN_IDENTITY)"
else
  codesign --force --sign - "$APP"
  echo "Built $APP (ad-hoc signed)"
fi
