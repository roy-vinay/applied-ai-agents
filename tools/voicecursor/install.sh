#!/bin/bash
# Installs or updates VoiceCursor in /Applications, sets it up, and keeps your permissions across updates.
# Run it again any time to get the newest version:
#   curl -fsSL https://raw.githubusercontent.com/roy-vinay/applied-ai-agents/main/tools/voicecursor/install.sh | bash
set -euo pipefail

URL="https://github.com/roy-vinay/applied-ai-agents/releases/download/voicecursor-latest/VoiceCursor-macOS.zip"
DEST="/Applications/VoiceCursor.app"
BUNDLE_ID="io.github.roy-vinay.voicecursor"
IDENTITY="VoiceCursor Local Signing"
KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"
OPENSSL=/usr/bin/openssl
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

[ "$(uname)" = "Darwin" ] || { echo "VoiceCursor is a Mac app."; exit 1; }

echo "Downloading the latest VoiceCursor..."
curl -fL --progress-bar "$URL" -o "$TMP/VoiceCursor-macOS.zip"
ditto -x -k "$TMP/VoiceCursor-macOS.zip" "$TMP"

# --- A signing certificate that stays the same on this Mac ---------------------------------------------------
# macOS remembers permissions (Accessibility, microphone) by who signed an app. Downloads are signed differently
# each build, so macOS used to forget them on every update. Signing with one certificate kept in your login
# keychain fixes that. It's created once and never leaves this Mac.
have_identity() { security find-identity -p codesigning "$KEYCHAIN" 2>/dev/null | grep -q "\"$IDENTITY\""; }
if ! security find-certificate -c "$IDENTITY" "$KEYCHAIN" >/dev/null 2>&1; then
  echo "Creating a signing certificate for VoiceCursor on this Mac (one time)..."
  cat > "$TMP/cert.cnf" <<CNF
[req]
distinguished_name = dn
x509_extensions = ext
prompt = no
[dn]
CN = $IDENTITY
[ext]
basicConstraints = critical, CA:false
keyUsage = critical, digitalSignature
extendedKeyUsage = critical, codeSigning
CNF
  "$OPENSSL" req -x509 -newkey rsa:2048 -nodes -days 3650 -config "$TMP/cert.cnf" \
    -keyout "$TMP/key.pem" -out "$TMP/cert.pem" >/dev/null 2>&1
  "$OPENSSL" pkcs12 -export -inkey "$TMP/key.pem" -in "$TMP/cert.pem" -name "$IDENTITY" \
    -out "$TMP/identity.p12" -passout pass:voicecursor >/dev/null 2>&1
  security import "$TMP/identity.p12" -k "$KEYCHAIN" -P voicecursor -T /usr/bin/codesign >/dev/null
  echo "macOS will ask for your password once, to trust this certificate for signing apps."
  echo "If it asks whether codesign may use the \"$IDENTITY\" key, click Always Allow."
  security add-trusted-cert -r trustRoot -p codeSign -k "$KEYCHAIN" "$TMP/cert.pem" || true
fi

SIGNED_STABLY=0
if have_identity && codesign --force --sign "$IDENTITY" "$TMP/VoiceCursor.app" >/dev/null 2>&1; then
  SIGNED_STABLY=1
else
  echo "Couldn't sign with the local certificate; using a one-off signature (permissions reset on updates)."
fi

# --- Replace the app ---------------------------------------------------------------------------------------------
osascript -e 'quit app "VoiceCursor"' >/dev/null 2>&1 || true
sleep 1
pkill -x VoiceCursor >/dev/null 2>&1 || true

# Permissions only need clearing when the signer changes (the first stable install, or if signing failed).
RESET=0
if [ -d "$DEST" ]; then
  if [ "$SIGNED_STABLY" = 0 ] || ! codesign -dv "$DEST" 2>&1 | grep -q "Authority=$IDENTITY"; then RESET=1; fi
fi
rm -rf "$DEST"
mv "$TMP/VoiceCursor.app" "$DEST"
xattr -dr com.apple.quarantine "$DEST" 2>/dev/null || true
if [ "$RESET" = 1 ]; then
  for service in Accessibility Microphone SpeechRecognition; do
    tccutil reset "$service" "$BUNDLE_ID" >/dev/null 2>&1 || true
  done
fi

# --- Settings ----------------------------------------------------------------------------------------------------
defaults write "$BUNDLE_ID" previewFirst -bool false
defaults write "$BUNDLE_ID" setUpOnce -bool true
if ! defaults read "$BUNDLE_ID" userName >/dev/null 2>&1; then
  defaults write "$BUNDLE_ID" userName "$(id -F 2>/dev/null || whoami)"
fi

open "$DEST"
sleep 2

VERSION="$(defaults read "$DEST/Contents/Info" CFBundleShortVersionString 2>/dev/null || echo "")"
echo
echo "VoiceCursor $VERSION is installed and running (the grey circle on your screen)."
if [ "$RESET" = 1 ] || [ ! -f "$HOME/Library/Application Support/VoiceCursor/.permissions-set" ]; then
  # macOS doesn't let any script turn on Accessibility; only you can. Open the exact switch.
  open "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
  echo
  echo "One step, in the System Settings window that just opened: turn ON VoiceCursor under Accessibility."
  echo "The first time you click the circle, allow the microphone and speech recognition."
  if [ "$SIGNED_STABLY" = 1 ]; then
    mkdir -p "$HOME/Library/Application Support/VoiceCursor"
    touch "$HOME/Library/Application Support/VoiceCursor/.permissions-set"
    echo "You only do this once: future updates keep these permissions."
  fi
else
  echo "Your permissions carried over from the last version; nothing else to do."
fi
echo "Click in any text field, click the circle, talk, click it again."
