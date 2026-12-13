# LidLock — How to Install & Use

Force your MacBook to never sleep when LidLock is enabled — whether on battery or AC power, with the lid open or closed, or even when the screen is locked.

---

## 📦 1. Installation

1. Copy **`LidLock.zip`** to your MacBook and unzip it.
2. Open **Terminal** in the unzipped folder and run:
   ```bash
   ./install.sh
   ```
   *It will prompt for your Mac password **once**.*
   * This installs `LidLock.app` into `/Applications`.
   * It installs `/usr/local/bin/lidlock-helper` and configures a passwordless sudoers rule for `/usr/bin/pmset` so LidLock can toggle system sleep without password prompts.
   * It clears macOS Gatekeeper quarantine attributes and launches `LidLock` in your Menu Bar.

---

## 🖥️ 2. Menu Bar Controls

Look for the laptop icon (`💻` / `🔒💻`) in your top-right Mac Menu Bar:
* **Force Never Sleep**: Toggle **ON** to keep the MacBook awake at all times:
  * Runs on both **Battery** and **Power Adapter (AC)**.
  * Stays awake with the **lid open or closed** (clamshell mode).
  * Stays awake even if the **screen locks** (idle lock or manual lock).
  * All running processes continue uninterrupted until you toggle it off, quit LidLock, or the battery physically runs out of power.
* **Battery Status**: Displays the current battery percentage and power source (AC vs. Battery).
* **Settings (⚙️)**:
  * **Keep Awake on App Launch**: Automatically activates Never Sleep mode whenever LidLock opens.
* **Quit LidLock**: Restores normal macOS sleep behavior and exits the app.

---

## 🗑️ Uninstalling

To restore default macOS sleep settings and remove all installed files:
```bash
./uninstall.sh
```
