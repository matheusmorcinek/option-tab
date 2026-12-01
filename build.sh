#!/usr/bin/env bash
# Builds OptionTab.app, installs it to ~/Applications and (re)launches it.
set -euo pipefail
cd "$(dirname "$0")"

BUNDLE_ID="dev.local.optiontab"
APP="build/OptionTab.app"
DEST="$HOME/Applications/OptionTab.app"

swift build -c release

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp .build/release/OptionTab "$APP/Contents/MacOS/"
cp Info.plist "$APP/Contents/"

# Ad-hoc signatures are pinned to the binary hash, so Accessibility/Screen Recording grants
# would reset on every rebuild. Pinning the designated requirement to the bundle id keeps them.
codesign --force --sign - --identifier "$BUNDLE_ID" \
  -r="designated => identifier \"$BUNDLE_ID\"" "$APP"

pkill -x OptionTab 2>/dev/null || true
mkdir -p "$HOME/Applications"
rm -rf "$DEST"
ditto "$APP" "$DEST"
open "$DEST"
echo "Installed and launched $DEST"
