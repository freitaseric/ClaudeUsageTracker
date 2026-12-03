#!/bin/bash
# Compila o app em Release e instala em /Applications.
set -euo pipefail

cd "$(dirname "$0")"

APP_NAME="ClaudeUsageTracker"
BUILD_DIR="$(mktemp -d)"
trap 'rm -rf "$BUILD_DIR"' EXIT

echo "Compilando…"
xcodebuild -scheme "$APP_NAME" -configuration Release \
    -destination 'platform=macOS' -derivedDataPath "$BUILD_DIR" build -quiet

if pgrep -x "$APP_NAME" > /dev/null; then
    echo "Encerrando a versão em execução…"
    osascript -e "tell application \"$APP_NAME\" to quit" || pkill -x "$APP_NAME" || true
    sleep 1
fi

echo "Instalando em /Applications…"
rm -rf "/Applications/$APP_NAME.app"
cp -R "$BUILD_DIR/Build/Products/Release/$APP_NAME.app" /Applications/
codesign --verify --deep --strict "/Applications/$APP_NAME.app"

echo "Pronto. Abrindo…"
open "/Applications/$APP_NAME.app"
