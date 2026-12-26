# LidLock

[![License: MITNC-1.1](https://img.shields.io/badge/License-MITNC--1.1-red.svg)](https://github.com/the-shop/mitnc/blob/v1.1/LICENSE)

A lightweight macOS Menu Bar utility that forces your MacBook to stay awake — on battery or AC power, with the lid open or closed, and even when the screen is locked — with a single toggle.

## Requirements

- **macOS 13 (Ventura)** or later
- **Apple Silicon** or **Intel** Mac

---

## Install

Pick whichever method you prefer:

### 1. One-Line `curl` Install (Recommended)

```bash
curl -fsSL https://raw.githubusercontent.com/Arjundevjha/lidlock/main/install.sh | bash
```

Installs the latest universal release to `/Applications/LidLock.app` (or builds from source if no release is published yet), configures the scoped `pmset` helper, and launches LidLock in your Menu Bar.

### 2. Homebrew

```bash
brew tap Arjundevjha/lidlock https://github.com/Arjundevjha/lidlock
brew install --cask lidlock
```

After opening LidLock from Applications, click **"Grant Sleep Permission…"** in the Menu Bar popover to complete the one-time macOS administrator approval.

### 3. Clone & Build from Source

Requires Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/Arjundevjha/lidlock.git
cd lidlock
./install.sh
```

---

## Usage

Look for the laptop icon in the top-right macOS Menu Bar:

- **Force Never Sleep**: Toggle **ON** to keep your Mac awake at all times:
  - Runs on both **Battery** and **Power Adapter (AC)**
  - Stays awake with the **lid open or closed** (clamshell mode)
  - Stays awake even if the **screen is locked**
  - All running processes continue uninterrupted until you toggle it off or quit LidLock
- **One-Click Permission Setup**: If sleep permissions are ever missing (e.g., after a Homebrew install or macOS update), click **"Grant Sleep Permission…"** in the Menu Bar popover for a native macOS admin prompt — no Terminal needed.
- **Settings (⚙️)**:
  - **Keep Awake on App Launch**: Automatically turns Never Sleep ON whenever LidLock opens.
  - **Launch at Login**: Automatically starts LidLock when you log in to macOS.
- **Quit LidLock**: Always restores normal macOS sleep behavior (`disablesleep 0`) before exiting.

> **Note:** Software cannot prevent hardware power-off if your battery physically drains to `0%`.

---

## How It Works & Security

When **Force Never Sleep** is enabled, LidLock:
1. Acquires in-process `IOPMAssertion`s for both `PreventUserIdleSystemSleep` and `PreventUserIdleDisplaySleep` so macOS won't dim or sleep while idle.
2. Runs `/usr/local/bin/lidlock-helper enable` to set `pmset -a disablesleep 1` so closing the lid does not trigger clamshell sleep.

Because `pmset -a disablesleep` requires `root`, installation writes a strictly scoped sudoers rule at `/etc/sudoers.d/lidlock` (validated with `visudo -cf`) that **only** allows passwordless execution of:
- `/usr/bin/pmset -a disablesleep 0`
- `/usr/bin/pmset -a disablesleep 1`
- `/usr/bin/pmset -g`

No background daemon stays running with root privileges.

---

## Uninstall

Restores normal macOS sleep (`disablesleep 0`) and removes `LidLock.app`, `/usr/local/bin/lidlock-helper`, and `/etc/sudoers.d/lidlock`:

- **Via `curl`:**
  ```bash
  curl -fsSL https://raw.githubusercontent.com/Arjundevjha/lidlock/main/uninstall.sh | bash
  ```
- **From a cloned repo:**
  ```bash
  ./uninstall.sh
  ```
- **Via Homebrew:**
  ```bash
  brew uninstall --cask lidlock
  ```

---

## License

MITNC-1.1 — see [LICENSE](LICENSE).
