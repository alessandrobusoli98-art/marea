#!/bin/zsh
# Compila Marea; con --installa la mette in /Applications e la avvia.
set -euo pipefail
cd "$(dirname "$0")/.."
xcodegen generate --quiet
xcodebuild -project Marea.xcodeproj -scheme Marea -configuration Release -derivedDataPath build ONLY_ACTIVE_ARCH=YES -destination "platform=macOS,arch=arm64" -quiet build
APP=build/Build/Products/Release/Marea.app
codesign --verify --deep --strict "$APP"
[[ "${1:-}" == "--installa" ]] || exit 0
pkill -x Marea 2>/dev/null || true
sleep 0.5
rm -rf /Applications/Marea.app
ditto "$APP" /Applications/Marea.app
open /Applications/Marea.app
echo "Installata in /Applications/Marea.app"
