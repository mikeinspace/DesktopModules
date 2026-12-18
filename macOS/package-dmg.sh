#!/bin/zsh
set -euo pipefail
cd -- "${0:A:h}"
stage=$(mktemp -d "$PWD/build/dmg.XXXXXX")
ditto "build/Desktop Modules.app" "$stage/Desktop Modules.app"
codesign --verify --strict "$stage/Desktop Modules.app"
ln -s /Applications "$stage/Applications"
image="../dist/Desktop-Modules-macOS.dmg"
hdiutil create -ov -format UDZO -volname "Desktop Modules" -srcfolder "$stage" "$image"
hdiutil verify "$image"
