#!/bin/bash
set -e

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$DIR"

NATIVE_ONLY=false
APP_VERSION="1.0.0"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --native)
      NATIVE_ONLY=true
      shift
      ;;
    --version)
      APP_VERSION="${2:?--version requires a value}"
      shift 2
      ;;
    *)
      echo "Unknown option: $1" >&2
      echo "Usage: $0 [--native] [--version <ver>]" >&2
      exit 1
      ;;
  esac
done

DIST_DIR="$DIR/dist"
APP_NAME="LidLock.app"
APP_DIR="$DIST_DIR/$APP_NAME"

echo "==> Creating application bundle structure..."
rm -rf "$DIST_DIR"
mkdir -p "$APP_DIR/Contents/MacOS"
mkdir -p "$APP_DIR/Contents/Helpers"
mkdir -p "$APP_DIR/Contents/Resources"

if [ "$NATIVE_ONLY" = true ]; then
  ARCH="$(uname -m)"
  echo "==> Building LidLock natively for $ARCH..."
  swift build -c release
  BIN_PATH="$(swift build -c release --show-bin-path)/LidLockApp"
  cp "$BIN_PATH" "$APP_DIR/Contents/MacOS/LidLockApp"
else
  echo "==> Building LidLock for Apple Silicon (arm64)..."
  swift build -c release --triple arm64-apple-macosx

  echo "==> Building LidLock for Intel (x86_64)..."
  swift build -c release --triple x86_64-apple-macosx

  ARM_DIR="$DIR/.build/arm64-apple-macosx/release"
  X86_DIR="$DIR/.build/x86_64-apple-macosx/release"

  echo "==> Creating Universal Binary (arm64 + x86_64 Intel)..."
  lipo -create "$ARM_DIR/LidLockApp" "$X86_DIR/LidLockApp" -output "$APP_DIR/Contents/MacOS/LidLockApp"
fi

chmod +x "$APP_DIR/Contents/MacOS/LidLockApp"

echo "==> Creating resilient lidlock-helper script (immune to AMFI Killed:9)..."
cat << 'EOF' > "$APP_DIR/Contents/Helpers/lidlock-helper"
#!/bin/bash
set -e

CMD="${1:-status}"

case "$CMD" in
  enable)
    if [ "$(id -u)" -eq 0 ]; then
      /usr/bin/pmset -a disablesleep 1
    else
      sudo /usr/bin/pmset -a disablesleep 1
    fi
    echo "OK: disablesleep set to 1"
    ;;
  disable)
    if [ "$(id -u)" -eq 0 ]; then
      /usr/bin/pmset -a disablesleep 0
    else
      sudo /usr/bin/pmset -a disablesleep 0
    fi
    echo "OK: disablesleep set to 0"
    ;;
  status)
    /usr/bin/pmset -g | grep -E "disablesleep|SleepDisabled" || echo "disablesleep 0"
    ;;
  *)
    echo "Usage: lidlock-helper <enable|disable|status>" >&2
    exit 1
    ;;
esac
EOF
chmod +x "$APP_DIR/Contents/Helpers/lidlock-helper"

echo "==> Generating Info.plist..."
cat << EOF > "$APP_DIR/Contents/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>LidLockApp</string>
    <key>CFBundleIdentifier</key>
    <string>com.lidlock.app</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>LidLock</string>
    <key>CFBundleDisplayName</key>
    <string>LidLock</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${APP_VERSION}</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
EOF

echo "APPL????" > "$APP_DIR/Contents/PkgInfo"

echo "==> Ad-hoc code signing app bundle..."
codesign --force --deep --sign - "$APP_DIR"

echo "==> Creating companion install script for target Mac..."
cat << 'EOF' > "$DIST_DIR/install.sh"
#!/bin/bash
set -e

echo "=========================================="
echo "    LidLock Installer for Target Mac      "
echo "=========================================="

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# 1. Install to /Applications
echo "==> Installing LidLock.app to /Applications..."
rm -rf /Applications/LidLock.app
cp -R "$SCRIPT_DIR/LidLock.app" /Applications/

# 2. Clear quarantine attribute
echo "==> Clearing quarantine attributes..."
xattr -r -d com.apple.quarantine /Applications/LidLock.app 2>/dev/null || true

# 3. Install helper to /usr/local/bin
echo "==> Installing helper tool to /usr/local/bin..."
sudo mkdir -p /usr/local/bin
sudo cp "$SCRIPT_DIR/LidLock.app/Contents/Helpers/lidlock-helper" /usr/local/bin/lidlock-helper
sudo chmod +x /usr/local/bin/lidlock-helper

# 4. Configure passwordless sudoers entry for pmset
echo "==> Configuring passwordless sudoers rule for pmset..."
SUDOERS_FILE="/etc/sudoers.d/lidlock"
TMP_SUDOERS="$(mktemp)"
cat << 'SUDO_EOF' > "$TMP_SUDOERS"
# LidLock permissions for clamshell sleep toggle
ALL ALL=(ALL) NOPASSWD: /usr/bin/pmset -a disablesleep 0, /usr/bin/pmset -a disablesleep 1, /usr/bin/pmset -g
SUDO_EOF

sudo chown root:wheel "$TMP_SUDOERS"
sudo chmod 0440 "$TMP_SUDOERS"
sudo /usr/sbin/visudo -cf "$TMP_SUDOERS" >/dev/null
sudo mv "$TMP_SUDOERS" "$SUDOERS_FILE"

echo "==> Verifying helper execution..."
/usr/local/bin/lidlock-helper status

echo ""
echo "=========================================="
echo "✅ Installation Complete!"
echo "LidLock is now installed and verified."
echo "=========================================="
open /Applications/LidLock.app
EOF
chmod +x "$DIST_DIR/install.sh"

echo "==> Creating companion uninstall script..."
cat << 'EOF' > "$DIST_DIR/uninstall.sh"
#!/bin/bash
set -e

echo "==> Restoring normal macOS sleep..."
sudo /usr/bin/pmset -a disablesleep 0 2>/dev/null || true

echo "==> Quitting LidLock if running..."
killall LidLockApp 2>/dev/null || true

echo "==> Removing installed files & sudoers rules..."
sudo rm -rf /Applications/LidLock.app
sudo rm -f /usr/local/bin/lidlock-helper
sudo rm -f /etc/sudoers.d/lidlock

echo "✅ LidLock uninstalled cleanly."
EOF
chmod +x "$DIST_DIR/uninstall.sh"

echo "==> Copying setup instructions..."
DOC_FILE=""
if [ -f "$DIR/README.md" ]; then
  cp "$DIR/README.md" "$DIST_DIR/README.md"
  DOC_FILE="README.md"
elif [ -f "$DIR/HOW_TO_USE.md" ]; then
  cp "$DIR/HOW_TO_USE.md" "$DIST_DIR/HOW_TO_USE.md"
  DOC_FILE="HOW_TO_USE.md"
fi

echo "==> Creating distributable zip archive..."
cd "$DIST_DIR"
rm -f "$DIR/LidLock.zip"
if [ -n "$DOC_FILE" ]; then
  zip -r -q "$DIR/LidLock.zip" "LidLock.app" "install.sh" "uninstall.sh" "$DOC_FILE"
else
  zip -r -q "$DIR/LidLock.zip" "LidLock.app" "install.sh" "uninstall.sh"
fi

echo ""
echo "======================================================="
echo "✅ Packaging complete and verified!"
echo "   Bundle:  $APP_DIR"
echo "   Archive: $DIR/LidLock.zip"
echo "======================================================="
