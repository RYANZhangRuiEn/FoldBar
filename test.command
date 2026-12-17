#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
cache="${BUILD_CACHE:-$PWD/.build}/modules"
mkdir -p "$cache"
temporary="$(mktemp -d)"
trap 'rm -rf "$temporary"' EXIT
[[ $(grep -h 'statusItem(withLength:' Sources/*.swift | wc -l | tr -d ' ') == 1 ]] || { echo "菜单栏项数量不符"; exit 1; }
xcrun clang -fobjc-arc -fblocks -target arm64-apple-macosx27.0 -c Bridge/Visibility.m -o "$temporary/router.o"
xcrun swiftc -swift-version 5 -target arm64-apple-macosx27.0 -module-cache-path "${cache:A}" \
    -import-objc-header Bridge/Visibility.h "$temporary/router.o" -framework ApplicationServices \
    Sources/{Logic,Model,MenuBar,Shortcut,Drawer}.swift Tests/Checks.swift -o "$temporary/checks"
"$temporary/checks"
