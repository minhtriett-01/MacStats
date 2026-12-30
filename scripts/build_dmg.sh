#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_BUNDLE="$ROOT_DIR/build/MacStats.app"
DMG_PATH="$ROOT_DIR/build/MacStats-Universal.dmg"
STAGING_DIR="$(mktemp -d -t macstats-dmg)"
trap 'rm -rf "$STAGING_DIR"' EXIT

if [[ ! -d "$APP_BUNDLE" ]]; then
  echo "Error: $APP_BUNDLE not found. Run ./scripts/build_app.sh first." >&2
  exit 1
fi

echo "==> Preparing DMG staging folder..."
cp -R "$APP_BUNDLE" "$STAGING_DIR/MacStats.app"
ln -s /Applications "$STAGING_DIR/Applications"

rm -f "$DMG_PATH"
echo "==> Creating $DMG_PATH..."
hdiutil create \
  -volname "MacStats" \
  -srcfolder "$STAGING_DIR" \
  -ov \
  -format UDZO \
  "$DMG_PATH"

echo "==> Created: $DMG_PATH"
ls -lh "$DMG_PATH"
