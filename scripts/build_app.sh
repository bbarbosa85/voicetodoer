#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="VoiceTodoer"
APP_BUNDLE="$ROOT_DIR/dist/${APP_NAME}.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

cd "$ROOT_DIR"

echo "Compilando $APP_NAME..."
swift build

BIN_PATH="$(swift build --show-bin-path)/$APP_NAME"

rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

cp "$BIN_PATH" "$MACOS_DIR/$APP_NAME"
cp "$ROOT_DIR/Resources/Info.plist" "$CONTENTS_DIR/Info.plist"
if [ -f "$ROOT_DIR/Resources/AppIcon.icns" ]; then
    cp "$ROOT_DIR/Resources/AppIcon.icns" "$RESOURCES_DIR/AppIcon.icns"
fi
if [ -d "$ROOT_DIR/Resources/Sounds" ]; then
    cp -R "$ROOT_DIR/Resources/Sounds" "$RESOURCES_DIR/"
fi

# Usa certificado Apple Development se disponível para preservar permissões (TCC) entre builds
SIGN_IDENTITY=$(security find-identity -v -p codesigning | awk -F'"' '/Apple Development/ {print $2; exit}')
if [ -n "$SIGN_IDENTITY" ]; then
    echo "Assinando com: $SIGN_IDENTITY"
    codesign --force --deep --sign "$SIGN_IDENTITY" "$APP_BUNDLE"
else
    echo "Assinando ad-hoc (sem certificado Apple Development encontrado)"
    codesign --force --deep --sign - "$APP_BUNDLE"
fi

echo "App gerado em: $APP_BUNDLE"
echo "Reiniciando $APP_NAME..."
pkill -x "$APP_NAME" >/dev/null 2>&1 || true
sleep 0.8
open -n "$APP_BUNDLE"
