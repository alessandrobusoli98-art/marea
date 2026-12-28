#!/bin/zsh
# Crea build/Marea-VERSIONE.dmg firmato e autenticato da Apple.
# Richiede un certificato Developer ID in Firma.local.xcconfig e un profilo notarytool: PROFILO_NOTARILE=nome Scripts/dmg.sh
set -euo pipefail
cd "$(dirname "$0")/.."
: "${PROFILO_NOTARILE:?indica il profilo notarytool}"
Scripts/build.sh
APP=build/Build/Products/Release/Marea.app
V=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$APP/Contents/Info.plist")
DMG=build/Marea-$V.dmg
FIRMA=$(sed -n 's/^CODE_SIGN_IDENTITY = //p' Firma.local.xcconfig)
S=$(mktemp -d); trap 'rm -rf "$S"' EXIT
# --timestamp e niente get-task-allow: condizioni di Apple per l'autenticazione.
codesign --force --options runtime --timestamp --sign "$FIRMA" "$APP"
ditto "$APP" "$S/Marea.app"; ln -s /Applications "$S/Applications"; rm -f "$DMG"
hdiutil create -volname Marea -srcfolder "$S" -format UDZO -quiet "$DMG"
codesign --timestamp --sign "$FIRMA" "$DMG"
xcrun notarytool submit "$DMG" --keychain-profile "$PROFILO_NOTARILE" --wait
xcrun stapler staple "$DMG"
shasum -a 256 "$DMG"
