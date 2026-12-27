#!/bin/zsh
set -euo pipefail
unsetopt BG_NICE
cd -- "${0:A:h}"
build="$PWD/build"
module_cache="${DESKTOP_MODULES_MODULE_CACHE:-$PWD/module-cache}"
typeset -a linker signing
linker=()
signing=()
identity="${DESKTOP_MODULES_SIGNING_IDENTITY:--}"
if [[ "$identity" != "-" ]]; then
    signing=(--options runtime --timestamp)
fi
if [[ -n "${DESKTOP_MODULES_FEED_URL:-}" ]]; then
    [[ "$DESKTOP_MODULES_FEED_URL" == https://* && -n "${DESKTOP_MODULES_UPDATE_PUBLIC_KEY:-}" && "$identity" != "-" ]] || {
        echo "Provide an HTTPS feed, EdDSA public key and signing identity." >&2
        exit 1
    }
    sparkle="$build/sparkle-2.10.1"
    mkdir -p "$sparkle"
    if [[ ! -f "$sparkle/archive.tar.xz" ]]; then
        curl --fail --location --show-error --output "$sparkle/archive.tar.xz" https://github.com/sparkle-project/Sparkle/releases/download/2.10.1/Sparkle-2.10.1.tar.xz
    fi
    echo "1a856d2a9edb8e628de88121d7be04cf0e2167f8641650b78fca00b14244cf27  $sparkle/archive.tar.xz" | shasum -a 256 -c -
    tar -xf "$sparkle/archive.tar.xz" -C "$sparkle"
    linker=(-F "$sparkle" -framework Sparkle -Xlinker -rpath -Xlinker @executable_path/../Frameworks)
    build="$build/release"
fi
app="$build/Desktop Modules.app"
contents="$app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources" "$build/icon.iconset"

build_arch() {
    local arch="$1"
    xcrun swiftc -O -module-cache-path "$module_cache" -target "$arch-apple-macosx14.0" \
        -o "$build/DesktopModules-$arch" Sources/*.swift "${linker[@]}"
}

build_arch arm64 &
arm_job=$!
build_arch x86_64 &
intel_job=$!
wait "$intel_job"
wait "$arm_job"
lipo -create "$build/DesktopModules-x86_64" "$build/DesktopModules-arm64" \
    -output "$contents/MacOS/DesktopModules"
cp Info.plist "$contents/Info.plist"
if [[ -n "${DESKTOP_MODULES_FEED_URL:-}" ]]; then
    mkdir -p "$contents/Frameworks"
    framework="$contents/Frameworks/Sparkle.framework"
    ditto "$sparkle/Sparkle.framework" "$framework"
    cp "$sparkle/LICENSE" "$contents/Resources/Sparkle-LICENSE"
    plutil -insert SUFeedURL -string "$DESKTOP_MODULES_FEED_URL" "$contents/Info.plist"
    plutil -insert SUPublicEDKey -string "$DESKTOP_MODULES_UPDATE_PUBLIC_KEY" "$contents/Info.plist"
    for nested in "$framework"/Versions/B/XPCServices/*.xpc "$framework"/Versions/B/{Autoupdate,Updater.app} "$framework"; do
        codesign --force "${signing[@]}" --preserve-metadata=entitlements --sign "$identity" "$nested"
    done
fi
ditto Resources/RarePepe "$contents/Resources/RarePepe"
ditto Resources/Stems "$contents/Resources/Stems"
ditto Resources/Backgrounds "$contents/Resources/Backgrounds"
ditto Resources/CardPictures "$contents/Resources/CardPictures"
ditto Resources/WhitePaper "$contents/Resources/WhitePaper"
ditto Resources/Gita "$contents/Resources/Gita"
ditto Resources/Art "$contents/Resources/Art"
ditto Resources/Fonts "$contents/Resources/Fonts"
ditto Resources/Scenes "$contents/Resources/Scenes"
cp Resources/PlaybackCassette.png Resources/Leather.png Resources/VerdeAlpi.png Resources/Walnut.png Resources/GoldLeaf.png Resources/CrushedVelvet.png Resources/DamascusSteel.png Resources/IslandWeatherCloud.png Resources/Sahur.png Resources/Sahur.wav Resources/SahurNight.wav Resources/KitchenTimer.wav Resources/Puzzles.json Resources/Sky.json Resources/PondNotes.stack Resources/BlockByBlock.stack Resources/LowTide.stack Resources/WinterSky.stack "$contents/Resources/"
"$contents/MacOS/DesktopModules" --self-test
xcrun swift -target "$(uname -m)-apple-macosx14.0" -module-cache-path "$module_cache" DrawIcon.swift "$build/icon.png"
for points in 16 32 128 256 512; do
    sips -z "$points" "$points" "$build/icon.png" --out "$build/icon.iconset/icon_${points}x${points}.png" >/dev/null
    pixels=$((points * 2))
    sips -z "$pixels" "$pixels" "$build/icon.png" --out "$build/icon.iconset/icon_${points}x${points}@2x.png" >/dev/null
done
python3 PackIcon.py "$build/icon.iconset" "$contents/Resources/AppIcon.icns"
plutil -lint "$contents/Info.plist"
codesign --force "${signing[@]}" --sign "$identity" "$app"
codesign --verify --strict "$app"
mkdir -p ../dist
ditto -c -k --keepParent "$app" "../dist/Desktop Modules macOS.zip"
