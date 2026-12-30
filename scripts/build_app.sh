#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/MacStats.app"
UNIVERSAL=1
INSTALL=0
RELAUNCH=0

for arg in "$@"; do
  case "$arg" in
    --current-arch) UNIVERSAL=0 ;;
    --universal) UNIVERSAL=1 ;;
    --install) INSTALL=1 ;;
    --relaunch)
      INSTALL=1
      RELAUNCH=1
      ;;
    *)
      echo "Unknown option: $arg" >&2
      echo "Usage: $0 [--universal|--current-arch] [--install] [--relaunch]" >&2
      exit 1
      ;;
  esac
done

echo "==> Building MacStats (release)..."
cd "$ROOT_DIR"

EXTRA_BUILD_FLAGS=()
if [[ -n "${SWIFTPM_MODULECACHE_OVERRIDE:-}" ]]; then
  EXTRA_BUILD_FLAGS+=(--disable-sandbox --cache-path "$SWIFTPM_MODULECACHE_OVERRIDE")
fi

if [[ "$UNIVERSAL" -eq 1 ]]; then
  echo "    Target: Universal (arm64 + x86_64)"
  swift build ${EXTRA_BUILD_FLAGS[@]+"${EXTRA_BUILD_FLAGS[@]}"} -c release --arch arm64 --arch x86_64
  BINARY_PATH="$ROOT_DIR/.build/apple/Products/Release/MacStats"
else
  echo "    Target: Current architecture ($(uname -m))"
  swift build ${EXTRA_BUILD_FLAGS[@]+"${EXTRA_BUILD_FLAGS[@]}"} -c release
  BINARY_PATH="$ROOT_DIR/.build/release/MacStats"
fi

if [[ ! -f "$BINARY_PATH" ]]; then
  echo "Error: Built binary not found at $BINARY_PATH" >&2
  exit 1
fi

echo "==> Generating AppIcon.icns..."
mkdir -p "$BUILD_DIR"
ICON_PATH="$BUILD_DIR/AppIcon.icns"
swift "$ROOT_DIR/scripts/generate_icon.swift" "$ICON_PATH"

echo "==> Assembling MacStats.app..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"

cp "$BINARY_PATH" "$APP_BUNDLE/Contents/MacOS/MacStats"
chmod +x "$APP_BUNDLE/Contents/MacOS/MacStats"
cp "$ICON_PATH" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"

cat > "$APP_BUNDLE/Contents/Info.plist" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleDisplayName</key>
  <string>MacStats</string>
  <key>CFBundleExecutable</key>
  <string>MacStats</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundleIdentifier</key>
  <string>com.macstats.app</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>MacStats</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>1.0.0</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSApplicationCategoryType</key>
  <string>public.app-category.utilities</string>
  <key>LSMinimumSystemVersion</key>
  <string>13.0</string>
  <key>LSUIElement</key>
  <true/>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>NSPrincipalClass</key>
  <string>NSApplication</string>
  <key>NSLocationUsageDescription</key>
  <string>MacStats optionally uses location permission to display your current Wi-Fi network name (SSID).</string>
  <key>NSLocalizations</key>
  <array>
    <string>en</string>
    <string>vi</string>
  </array>
</dict>
</plist>
EOF

echo "==> Ad-hoc code signing..."
codesign --force --deep --sign - "$APP_BUNDLE"
codesign --verify --deep --strict --verbose=2 "$APP_BUNDLE"

echo "==> Done: $APP_BUNDLE"
if [[ "$INSTALL" -eq 1 ]]; then
  if [[ "$RELAUNCH" -eq 1 ]]; then
    echo "==> Stopping running MacPulse / MacStats..."
    pkill -x MacPulse 2>/dev/null || true
    pkill -x MacStats 2>/dev/null || true
    sleep 0.4
  fi
  echo "==> Installing to /Applications/MacStats.app..."
  if [[ -d /Applications/MacPulse.app ]]; then
    echo "    Removing stale /Applications/MacPulse.app..."
    rm -rf /Applications/MacPulse.app
  fi
  rm -rf /Applications/MacStats.app
  cp -R "$APP_BUNDLE" /Applications/MacStats.app
  echo "    Installed successfully!"
  if [[ "$RELAUNCH" -eq 1 ]]; then
    echo "==> Launching /Applications/MacStats.app..."
    open -a /Applications/MacStats.app
  fi
fi
