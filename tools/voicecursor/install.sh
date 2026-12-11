#!/bin/bash
# Installs or updates VoiceCursor in /Applications. Run it again any time to get the newest version:
#   curl -fsSL https://raw.githubusercontent.com/roy-vinay/applied-ai-agents/main/tools/voicecursor/install.sh | bash
set -euo pipefail

URL="https://github.com/roy-vinay/applied-ai-agents/releases/download/voicecursor-latest/VoiceCursor-macOS.zip"
DEST="/Applications/VoiceCursor.app"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

[ "$(uname)" = "Darwin" ] || { echo "VoiceCursor is a Mac app."; exit 1; }

echo "Downloading the latest VoiceCursor..."
curl -fL --progress-bar "$URL" -o "$TMP/VoiceCursor-macOS.zip"
ditto -x -k "$TMP/VoiceCursor-macOS.zip" "$TMP"

# Quit the running copy so it can be replaced. Your style profile and dictionary are kept.
osascript -e 'quit app "VoiceCursor"' >/dev/null 2>&1 || true
sleep 1
pkill -x VoiceCursor >/dev/null 2>&1 || true

UPDATING=0
[ -d "$DEST" ] && UPDATING=1
rm -rf "$DEST"
mv "$TMP/VoiceCursor.app" "$DEST"
if [ "$UPDATING" = 1 ]; then
  # The app isn't signed with a fixed identity yet, so macOS treats each update as a new app and quietly
  # stops honoring permissions given to the old one. Clear them so macOS asks again.
  for service in Accessibility Microphone SpeechRecognition; do
    tccutil reset "$service" io.github.roy-vinay.voicecursor >/dev/null 2>&1 || true
  done
  echo "Permissions were reset for the new version; VoiceCursor will ask again."
fi
xattr -dr com.apple.quarantine "$DEST" 2>/dev/null || true

# Settings: type straight at the cursor (no preview window), and your name for sign-offs.
DOMAIN=io.github.roy-vinay.voicecursor
defaults write "$DOMAIN" previewFirst -bool false
defaults write "$DOMAIN" setUpOnce -bool true
if ! defaults read "$DOMAIN" userName >/dev/null 2>&1; then
  defaults write "$DOMAIN" userName "$(id -F 2>/dev/null || whoami)"
fi

open "$DEST"
sleep 2

# macOS doesn't let any script turn on Accessibility; only you can. Open the exact switch.
open "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"

VERSION="$(defaults read "$DEST/Contents/Info" CFBundleShortVersionString 2>/dev/null || echo "")"
cat <<MSG

VoiceCursor $VERSION is installed and running (the grey circle on your screen).

One step left, in the System Settings window that just opened:
  turn ON VoiceCursor under Accessibility. If it's already listed, switch it off and on again.

The first time you click the circle, allow the microphone and speech recognition when macOS asks.
Then: click in any text field, click the circle, talk, click it again.
MSG
