#!/bin/bash
# Make a local test disk image. Does not install, notarize or publish the app.
set -euo pipefail
cd "$(dirname "$0")/.."
app="${1:-$PWD/dist/macos/OmniDeck.app}"
image="${2:-$PWD/dist/macos/OmniDeck-macOS-Alpha.dmg}"
if [[ ! -d "$app" || "${image##*.}" != dmg || -e "$image" || -L "$image" ]]; then
    echo "Usage: macos/dmg.sh [path/to/OmniDeck.app] [new/file.dmg]" >&2
    exit 1
fi
if [[ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$app/Contents/Info.plist")" != com.github.Lucciannoo.OmniDeck.mac.alpha ]]; then
    echo "Expected the OmniDeck macOS Alpha bundle." >&2
    exit 1
fi
codesign --verify --strict --deep "$app"
"$app/Contents/MacOS/OmniDeck" --check-package
mkdir -p "$(dirname "$image")"
stage="$(mktemp -d "$(dirname "$image")/.omnideck-image.XXXXXXXX")"
trap 'rm -rf "$stage"' EXIT
mkdir "$stage/volume"
ditto "$app" "$stage/volume/OmniDeck.app"
codesign --verify --strict --deep "$stage/volume/OmniDeck.app"
ln -s /Applications "$stage/volume/Applications"
hdiutil create -quiet -volname 'OmniDeck macOS Alpha' -srcfolder "$stage/volume" \
    -format UDZO -fs HFS+ "$stage/omnideck.dmg"
hdiutil verify -quiet "$stage/omnideck.dmg"
mv -n "$stage/omnideck.dmg" "$image"
test ! -e "$stage/omnideck.dmg"
echo "Verified: $image"
