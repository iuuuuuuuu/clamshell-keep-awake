#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
APP="$ROOT/dist/不眠盒.app"
BUILD="$ROOT/.build"

rm -rf "$APP" "$BUILD"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$BUILD"

HOST_ARCH="$(uname -m)"
ARCHS=("$HOST_ARCH")
# The release artifact is universal; build both slices on Apple Silicon.
if [ "$HOST_ARCH" = "arm64" ]; then
  ARCHS=(arm64 x86_64)
fi

BINARIES=()
for arch in "${ARCHS[@]}"; do
  out="$BUILD/ClamshellKeepAwake-$arch"
  swiftc -swift-version 5 -O -target "$arch-apple-macosx13.0" \
    -framework AppKit \
    -framework Foundation \
    "$ROOT/Sources/main.swift" \
    -o "$out"
  BINARIES+=("$out")
done

if [ "${#BINARIES[@]}" -gt 1 ]; then
  lipo -create "${BINARIES[@]}" -output "$APP/Contents/MacOS/ClamshellKeepAwake"
else
  cp "${BINARIES[0]}" "$APP/Contents/MacOS/ClamshellKeepAwake"
fi

cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
cp "$ROOT/Resources/install-sudoers.sh" "$APP/Contents/Resources/install-sudoers.sh"
chmod +x "$APP/Contents/Resources/install-sudoers.sh"
chmod +x "$APP/Contents/MacOS/ClamshellKeepAwake"

codesign --force --deep --sign - "$APP" >/dev/null 2>&1 || true

rm -rf "$BUILD"
echo "$APP"
