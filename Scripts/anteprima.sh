#!/bin/zsh
# Rigenera docs/marea.gif, docs/marea.mp4 e docs/social.png con dati inventati. Richiede ffmpeg.
set -euo pipefail
cd "$(dirname "$0")/.."
xcodegen generate --quiet
xcodebuild -project Marea.xcodeproj -scheme Marea -configuration Debug -derivedDataPath build-test -destination "platform=macOS,arch=arm64" -quiet build
F=$(mktemp -d); trap 'rm -rf "$F"' EXIT
build-test/Build/Products/Debug/Marea.app/Contents/MacOS/Marea --anteprima "$F" -AppleLanguages '(en)' -AppleLocale en_US
ffmpeg -loglevel error -y -framerate 100/3 -i "$F/f%04d.png" -vf "scale=760:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=200[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle" docs/marea.gif
ffmpeg -loglevel error -y -framerate 100/3 -i "$F/f%04d.png" -c:v libx264 -pix_fmt yuv420p -crf 18 -movflags +faststart docs/marea.mp4
cp "$F/social.png" docs/social.png
