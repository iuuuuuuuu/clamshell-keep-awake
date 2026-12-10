#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
APP="$ROOT/dist/ClamshellKeepAwake.app"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

swiftc -swift-version 5 -O \
  -framework AppKit \
  -framework Foundation \
  "$ROOT/Sources/main.swift" \
  -o "$APP/Contents/MacOS/ClamshellKeepAwake"

cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
chmod +x "$APP/Contents/MacOS/ClamshellKeepAwake"

codesign --force --deep --sign - "$APP" >/dev/null 2>&1 || true

echo "$APP"
