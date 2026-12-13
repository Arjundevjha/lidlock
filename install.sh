#!/bin/bash
set -euo pipefail

REPO="Arjundevjha/lidlock"
BRANCH="main"
FROM_SOURCE=false

for arg in "$@"; do
  case "$arg" in
    --from-source)
      FROM_SOURCE=true
      ;;
    -h|--help)
      echo "Usage: install.sh [--from-source]"
      exit 0
      ;;
    *)
      echo "Unknown option: $arg" >&2
      exit 1
      ;;
  esac
done

ensure_sudo() {
  if [ "$(id -u)" -eq 0 ]; then
    return 0
  fi
  echo "==> Requesting administrator permission (one-time setup for sleep toggle)..."
  if [ -t 0 ]; then
    sudo -v
  elif [ -r /dev/tty ]; then
    sudo -v </dev/tty
  else
    echo "Error: Administrator password prompt requires an interactive terminal." >&2
    echo "Please run this script in Terminal.app." >&2
    exit 1
  fi
}

require_swift() {
  if ! command -v swift >/dev/null 2>&1; then
    echo "Error: Swift toolchain not found." >&2
    echo "Install Xcode Command Line Tools by running:" >&2
    echo "  xcode-select --install" >&2
    exit 1
  fi
}

install_bundle_dir() {
  local bundle_parent="$1"
  local app_src="$bundle_parent/LidLock.app"
  local helper_src="$app_src/Contents/Helpers/lidlock-helper"

  if [ ! -d "$app_src" ]; then
    echo "Error: LidLock.app not found in $bundle_parent" >&2
    exit 1
  fi

  ensure_sudo

  echo "==> Quitting any running LidLock instance..."
  killall LidLockApp 2>/dev/null || true

  echo "==> Installing LidLock.app to /Applications..."
  sudo rm -rf /Applications/LidLock.app
  sudo cp -R "$app_src" /Applications/LidLock.app

  echo "==> Clearing quarantine attributes..."
  sudo xattr -r -d com.apple.quarantine /Applications/LidLock.app 2>/dev/null || true

  echo "==> Installing helper tool to /usr/local/bin..."
  sudo mkdir -p /usr/local/bin
  sudo cp "$helper_src" /usr/local/bin/lidlock-helper
  sudo chown root:wheel /usr/local/bin/lidlock-helper
  sudo chmod 755 /usr/local/bin/lidlock-helper

  echo "==> Configuring scoped passwordless sudoers rule for pmset..."
  local sudoers_file="/etc/sudoers.d/lidlock"
  local tmp_sudoers
  tmp_sudoers="$(mktemp)"
  cat << 'SUDO_EOF' > "$tmp_sudoers"
# LidLock permissions for clamshell sleep toggle
ALL ALL=(ALL) NOPASSWD: /usr/bin/pmset -a disablesleep 0, /usr/bin/pmset -a disablesleep 1, /usr/bin/pmset -g
SUDO_EOF

  sudo chown root:wheel "$tmp_sudoers"
  sudo chmod 0440 "$tmp_sudoers"
  sudo /usr/sbin/visudo -cf "$tmp_sudoers" >/dev/null
  sudo mv "$tmp_sudoers" "$sudoers_file"

  echo "==> Verifying helper execution..."
  /usr/local/bin/lidlock-helper status

  echo ""
  echo "=========================================="
  echo "✅ LidLock installed successfully!"
  echo "Look for the laptop icon in your Menu Bar."
  echo "=========================================="
  open /Applications/LidLock.app
}

echo "=========================================="
echo "            LidLock Installer             "
echo "=========================================="

SCRIPT_DIR=""
if [ -n "${BASH_SOURCE[0]:-}" ] && [ -f "${BASH_SOURCE[0]}" ]; then
  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi

if [ -n "$SCRIPT_DIR" ] && [ -f "$SCRIPT_DIR/Package.swift" ] && [ -f "$SCRIPT_DIR/scripts/package.sh" ]; then
  echo "==> Detected local LidLock repository at $SCRIPT_DIR"
  require_swift
  cd "$SCRIPT_DIR"
  "$SCRIPT_DIR/scripts/package.sh" --native
  install_bundle_dir "$SCRIPT_DIR/dist"
  exit 0
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

if [ "$FROM_SOURCE" = false ]; then
  echo "==> Checking latest GitHub Release for ${REPO}..."
  RELEASE_URL="$(curl -fsSL "https://api.github.com/repos/${REPO}/releases/latest" 2>/dev/null \
    | grep -Eo 'https://[^"]+/LidLock\.zip' | head -n 1 || true)"

  if [ -n "$RELEASE_URL" ]; then
    echo "==> Downloading prebuilt release: $RELEASE_URL"
    curl -fsSL "$RELEASE_URL" -o "$TMP_DIR/LidLock.zip"
    unzip -q "$TMP_DIR/LidLock.zip" -d "$TMP_DIR"
    if [ -d "$TMP_DIR/LidLock.app" ]; then
      install_bundle_dir "$TMP_DIR"
      exit 0
    fi
  fi
  echo "==> No prebuilt release found; building from source..."
fi

if ! command -v git >/dev/null 2>&1; then
  echo "Error: git is required to build from source." >&2
  exit 1
fi
require_swift

echo "==> Cloning ${REPO} (${BRANCH})..."
git clone --depth 1 --branch "$BRANCH" "https://github.com/${REPO}.git" "$TMP_DIR/repo"
cd "$TMP_DIR/repo"
./scripts/package.sh --native
install_bundle_dir "$TMP_DIR/repo/dist"
