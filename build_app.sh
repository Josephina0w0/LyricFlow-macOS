#!/bin/zsh
set -euo pipefail

PROJECT_DIR="${0:A:h}"
cd "$PROJECT_DIR"

BUILD_DIR="$PROJECT_DIR/.build/standalone-release"
mkdir -p "$BUILD_DIR"
SDK_PATH="$(xcrun --sdk macosx --show-sdk-path)"

for ARCH in arm64 x86_64; do
    xcrun swiftc -O -whole-module-optimization \
        -sdk "$SDK_PATH" \
        -target "$ARCH-apple-macosx13.0" \
        -framework AppKit \
        "$PROJECT_DIR"/Sources/LyricFlow/*.swift \
        -o "$BUILD_DIR/LyricFlow-$ARCH"
done

lipo -create \
    "$BUILD_DIR/LyricFlow-arm64" \
    "$BUILD_DIR/LyricFlow-x86_64" \
    -output "$BUILD_DIR/LyricFlow"

APP_DIR="$PROJECT_DIR/dist/流光歌词.app"
CONTENTS="$APP_DIR/Contents"
mkdir -p "$CONTENTS/MacOS" "$CONTENTS/Resources"
cp "$BUILD_DIR/LyricFlow" "$CONTENTS/MacOS/LyricFlow"
cp "$PROJECT_DIR/Resources/Info.plist" "$CONTENTS/Info.plist"
codesign --force --deep --sign - "$APP_DIR"

echo "$APP_DIR"
