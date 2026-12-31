#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export CLANG_MODULE_CACHE_PATH="$PWD/.build/clang-cache"
ICON_WORK="$PWD/.build/icon-artwork"
ICON_SET="$ICON_WORK/Loopscape.iconset"
mkdir -p "$ICON_SET" Assets/AppIcon
swiftc scripts/draw-icon.swift -module-cache-path "$CLANG_MODULE_CACHE_PATH" -o "$ICON_WORK/draw-icon"
for points in 16 32 128 256 512; do
    "$ICON_WORK/draw-icon" "$points" "$ICON_SET/icon_${points}x${points}.png"
    "$ICON_WORK/draw-icon" "$((points * 2))" "$ICON_SET/icon_${points}x${points}@2x.png"
done
cp "$ICON_SET/icon_512x512@2x.png" Assets/AppIcon/Loopscape-1024.png
iconutil -c icns "$ICON_SET" -o Assets/AppIcon/Loopscape.icns
printf 'Generated Assets/AppIcon/Loopscape.icns (16–1024 pixels)\n'
