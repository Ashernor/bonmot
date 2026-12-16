#!/bin/zsh
# Makes a signed, notarized dist/Bonmot.zip that anyone can download and open.
#
# One-time setup (Apple Developer Program):
#   1. Xcode → Settings → Accounts → Manage Certificates → + → "Developer ID Application"
#   2. Store notarization credentials in your Keychain (asks for an app-specific
#      password from account.apple.com):
#        xcrun notarytool store-credentials bonmot-notary --apple-id <you@…> --team-id <TEAMID>
#
#   ./release.sh            build, sign, notarize, staple → dist/Bonmot-<version>.zip
#   ./release.sh --publish  … and attach it to a GitHub release (needs gh)
set -e
cd "${0:A:h}"
PROFILE="${NOTARY_PROFILE:-bonmot-notary}"
IDENTITY="$(security find-identity -v -p codesigning | grep -oE '"Developer ID Application: [^"]+"' | head -1 | tr -d '"')"
[[ -n "$IDENTITY" ]] || { echo "No 'Developer ID Application' certificate found (see step 1 above)."; exit 1; }
VERSION="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' app/Info.plist)"

SIGN_IDENTITY="$IDENTITY" ./build.sh
codesign --force --options runtime --timestamp --sign "$IDENTITY" build/Bonmot.app
codesign --verify --strict --verbose=2 build/Bonmot.app

mkdir -p dist
ZIP="dist/Bonmot-$VERSION.zip"
rm -f "$ZIP"
ditto -c -k --keepParent build/Bonmot.app "$ZIP"
xcrun notarytool submit "$ZIP" --keychain-profile "$PROFILE" --wait
xcrun stapler staple build/Bonmot.app
rm -f "$ZIP" && ditto -c -k --keepParent build/Bonmot.app "$ZIP"
spctl --assess --type execute --verbose build/Bonmot.app
echo "Ready: $ZIP"

if [[ "$1" == "--publish" ]]; then
  gh release create "v$VERSION" "$ZIP" --title "Bonmot $VERSION" --generate-notes
fi
