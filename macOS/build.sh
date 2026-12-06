#!/bin/zsh
set -euo pipefail
unsetopt BG_NICE
cd -- "${0:A:h}"
build="$PWD/build"
module_cache="${DESKTOP_MODULES_MODULE_CACHE:-$PWD/module-cache}"
app="$build/Desktop Modules.app"
contents="$app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources" "$build/icon.iconset"
mkdir -p "$contents/Resources/SpaceMono"
cp ../assets/SpaceMono/{SpaceMono-Regular.ttf,SpaceMono-Bold.ttf,OFL.txt} "$contents/Resources/SpaceMono/"

build_arch() {
    local arch="$1"
    xcrun swiftc -O -module-cache-path "$module_cache" -target "$arch-apple-macosx14.0" \
        -o "$build/DesktopModules-$arch" Sources/*.swift
}

build_arch arm64 &
arm_job=$!
build_arch x86_64 &
intel_job=$!
wait "$intel_job"
wait "$arm_job"
lipo -create "$build/DesktopModules-x86_64" "$build/DesktopModules-arm64" \
    -output "$contents/MacOS/DesktopModules"
"$contents/MacOS/DesktopModules" --self-test

cp Info.plist "$contents/Info.plist"
xcrun swift -target "$(uname -m)-apple-macosx14.0" -module-cache-path "$module_cache" DrawIcon.swift "$build/icon.png"
for points in 16 32 128 256 512; do
    sips -z "$points" "$points" "$build/icon.png" --out "$build/icon.iconset/icon_${points}x${points}.png" >/dev/null
    pixels=$((points * 2))
    sips -z "$pixels" "$pixels" "$build/icon.png" --out "$build/icon.iconset/icon_${points}x${points}@2x.png" >/dev/null
done
python3 PackIcon.py "$build/icon.iconset" "$contents/Resources/AppIcon.icns"
plutil -lint "$contents/Info.plist"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
mkdir -p ../dist
ditto -c -k --keepParent "$app" "../dist/Desktop Modules macOS.zip"
