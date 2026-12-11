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
open "$DEST"

VERSION="$(defaults read "$DEST/Contents/Info" CFBundleShortVersionString 2>/dev/null || echo "")"
echo "VoiceCursor $VERSION is installed. Click where you want to write, then click the floating VoiceCursor logo and talk. Drag the logo anywhere."
