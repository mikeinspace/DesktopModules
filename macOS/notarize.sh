#!/bin/zsh
# Run with a configured Developer ID identity and notarytool Keychain profile.
set -euo pipefail
cd -- "${0:A:h}"
: "${DESKTOP_MODULES_SIGNING_IDENTITY:?Set a Developer ID Application signing identity}"
: "${DESKTOP_MODULES_NOTARY_PROFILE:?Set the notarytool profile name}"
: "${DESKTOP_MODULES_FEED_URL:?Set the Sparkle feed URL}"
: "${DESKTOP_MODULES_UPDATE_PUBLIC_KEY:?Set the public Sparkle EdDSA key}"
[[ "$DESKTOP_MODULES_SIGNING_IDENTITY" != "-" ]]
./build.sh
app="build/release/Desktop Modules.app"
archive="../dist/Desktop Modules macOS.zip"
xcrun notarytool submit "$archive" --keychain-profile "$DESKTOP_MODULES_NOTARY_PROFILE" --wait
xcrun stapler staple "$app"
xcrun stapler validate "$app"
spctl --assess --type execute "$app"
ditto -c -k --keepParent "$app" "$archive"
unzip -tq "$archive"
