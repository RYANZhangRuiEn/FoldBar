#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
# The build is independent of Xcode projects or third-party packages.
base="$PWD"
out="${OUTPUT_DIR:-$base/build}"
cache="${BUILD_CACHE:-$base/.build}"
mkdir -p "$out" "$cache/modules"
stage="$(mktemp -d "$cache/FoldBar.XXXXXXXX")"
trap 'rm -rf "$stage"' EXIT
app="$stage/FoldBar.app"
swift_cache="$cache/modules"
opts=(-swift-version 5 -target arm64-apple-macosx27.0 -module-cache-path "${swift_cache:A}")
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
plutil -lint Info.plist
cp Info.plist "$app/Contents"
xcrun swiftc "${opts[@]}" Sources/Artwork.swift Tools/Icon.swift -o "$stage/icon"
"$stage/icon" "$app/Contents/Resources/FoldBar.icns"
xcrun clang -fobjc-arc -fblocks -target arm64-apple-macosx27.0 -c Bridge/Visibility.m -o "$stage/router.o"
xcrun swiftc "${opts[@]}" -import-objc-header Bridge/Visibility.h "$stage/router.o" -framework ApplicationServices -O -whole-module-optimization -module-name FoldBar Sources/*.swift -o "$app/Contents/MacOS/FoldBar"
codesign --force --sign - --options runtime --timestamp=none "$app"
codesign --verify --deep --strict --verbose=2 "$app"
candidate="$(mktemp -d "$out/temp.XXXXXXXX")"
ditto "$app" "$candidate/FoldBar.app"
codesign --verify --deep --strict "$candidate/FoldBar.app"
if [[ -e "$out/FoldBar.app" ]]; then
    if [[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$out/FoldBar.app/Contents/Info.plist")" != local.ryan.FoldBar ]]; then
        echo "同名文件已存在，未覆盖。"
        exit 2
    fi
    mv "$out/FoldBar.app" "$candidate/previous.app"
fi
if ! mv "$candidate/FoldBar.app" "$out/FoldBar.app"; then
    [[ ! -d "$candidate/previous.app" ]] || mv "$candidate/previous.app" "$out/FoldBar.app"
    exit 1
fi
rm -rf "$candidate"
codesign --verify --deep --strict "$out/FoldBar.app"
echo "已构建 $out/FoldBar.app"
