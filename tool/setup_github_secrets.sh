#!/usr/bin/env bash
# Uploads the Android signing key to this repo's GitHub Actions secrets
# (encrypted; never visible in the repo). Run once, from the project folder,
# after `gh auth login` and after the repo exists on GitHub.
set -euo pipefail

KEYSTORE="${KEYSTORE:-$HOME/.android-keys/accounting-release.jks}"
PROPS="android/key.properties"

[ -f "$KEYSTORE" ] || { echo "Keystore not found: $KEYSTORE"; exit 1; }
[ -f "$PROPS" ] || { echo "Missing $PROPS (run from the project folder)"; exit 1; }

base64 -w0 "$KEYSTORE" | gh secret set ANDROID_KEYSTORE_BASE64
grep '^storePassword=' "$PROPS" | cut -d= -f2- | tr -d '\n' | gh secret set ANDROID_KEYSTORE_PASSWORD

echo "Done. Secrets now on GitHub:"
gh secret list
