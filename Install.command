#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
if [[ "$(/usr/bin/uname -s)" != Darwin || "$(/usr/bin/sw_vers -productVersion)" != 27.* ]]; then
    echo "此更新仅适用于运行 macOS 27 的 Apple 芯片 Mac。"
    exit 2
fi
if ! xcrun --sdk macosx --show-sdk-version | grep -q '^27\.'; then
    echo "需要带 macOS 27 SDK 的 Xcode 或 Command Line Tools。原应用未改动。"
    exit 2
fi
folder="$HOME/Applications"
target="$folder/FoldBar.app"
mkdir -p "$folder"
if [[ -L "$target" ]] || { [[ -e "$target" ]] && [[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$target/Contents/Info.plist")" != local.ryan.FoldBar ]]; }; then
    echo "目标是链接或其他同名应用，未改动。"
    exit 2
fi
work="$(mktemp -d "$folder/.FoldBar-install.XXXXXXXX")"
trap 'if [[ ! -e "$work/previous" ]]; then rm -rf "$work"; else echo "已保留旧版 $work/previous"; fi' EXIT
export BUILD_CACHE="$work/cache" OUTPUT_DIR="$work/new"
echo "1/3  正在检查收纳规则、浮栏位置和系统接口…"
/bin/zsh ./test.command
echo "2/3  正在本机编译并验证签名…"
/bin/zsh ./build.command
xcrun swiftc -swift-version 5 -target arm64-apple-macosx27.0 -module-cache-path "$BUILD_CACHE/modules" Tools/Instance.swift -o "$work/instance"
echo "3/3  正在更新个人应用程序文件夹…"
if [[ -d "$target" ]]; then
    backups="$HOME/Library/Application Support/FoldBar/Backups"
    mkdir -p "$backups"
    backup="$backups/FoldBar-$(date +%Y%m%d-%H%M%S)-$$.zip"
    ditto -c -k --keepParent "$target" "$backup"
    unzip -tq "$backup"
    echo "原应用备份在 $backup"
fi
"$work/instance" quit "$target"
if [[ -d "$target" ]]; then mv "$target" "$work/previous"; fi
if mv "$OUTPUT_DIR/FoldBar.app" "$target" && codesign --verify --strict "$target" &&
   /usr/bin/open "$target" && sleep 3 && "$work/instance" running "$target"; then
    if [[ -d "$work/previous" ]]; then rm -rf "$work/previous"; fi
    echo "FoldBar 1.2 已启动。首次升级请勾选要收纳的应用，然后点「完成整理」。"
else
    echo "启动检查未通过，正在还原。"
    "$work/instance" quit "$target"
    if [[ -d "$target" ]]; then mv "$target" "$work/failed"; fi
    if [[ -d "$work/previous" ]]; then
        mv "$work/previous" "$target"
        /usr/bin/open "$target"
    fi
    exit 1
fi
