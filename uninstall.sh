#!/bin/bash
set -euo pipefail

ensure_sudo() {
  if [ "$(id -u)" -eq 0 ]; then
    return 0
  fi
  if [ -t 0 ]; then
    sudo -v
  elif [ -r /dev/tty ]; then
    sudo -v </dev/tty
  else
    echo "Error: Administrator password prompt requires an interactive terminal." >&2
    exit 1
  fi
}

echo "=========================================="
echo "           LidLock Uninstaller            "
echo "=========================================="

ensure_sudo

echo "==> Restoring normal macOS sleep..."
sudo /usr/bin/pmset -a disablesleep 0 2>/dev/null || true

echo "==> Quitting LidLock if running..."
killall LidLockApp 2>/dev/null || true

echo "==> Removing installed files & sudoers rules..."
sudo rm -rf /Applications/LidLock.app
sudo rm -f /usr/local/bin/lidlock-helper
sudo rm -f /etc/sudoers.d/lidlock

echo "✅ LidLock uninstalled cleanly."
