# LidLock - Setup & User Guide for Target MacBook

Keep your MacBook awake and running with the lid closed (closed-shell / clamshell mode), monitor battery level in real-time, and remotely sleep or continue tasks via **Hermes Agent** and **WhatsApp**.

---

## 🚀 Quick Setup (Target MacBook)

### Step 1: Copy to Target Mac
AirDrop, copy via USB drive, or transfer `LidLock.zip` to the target MacBook, then double-click to unzip it.

### Step 2: Run 1-Click Installer
Open Terminal, navigate to the unzipped folder, and run:
```bash
./install.sh
```
* This installs `LidLock.app` into `/Applications/`.
* It installs `lidlock-helper` and `lidlock` (CLI) into `/usr/local/bin/`.
* It sets the one-time root setuid permission on the helper so `pmset -a disablesleep` can be toggled without password prompts.
* It launches `LidLock.app` immediately.

---

## 💻 How It Works

### 1. Menu Bar Control
* Look at the top right of your macOS Menu Bar:
  * 🔒 **Active (Green)**: MacBook stays awake and running when the lid is shut.
  * 💤 **Inactive**: Normal macOS sleep behavior.
* Click the menu bar icon to toggle awake mode ON or OFF.

### 2. Hermes Agent & WhatsApp Integration
* **At 15% Battery (Discharging)**:
  LidLock sends an automated HTTP POST webhook to Hermes Agent at `http://127.0.0.1:8080/webhook`:
  ```json
  {
    "event": "battery_threshold_reached",
    "device": "macbook",
    "battery_level": 15,
    "is_charging": false,
    "clamshell_active": true,
    "prompt": "⚠️ MacBook battery reached 15%. Closed-lid mode is active. Reply 'sleep' to sleep or 'continue' to keep running."
  }
  ```
* Hermes Agent sends you a message on WhatsApp.
* **If you reply "sleep"**:
  Hermes Agent runs:
  ```bash
  lidlock sleep
  ```
  *(or `curl -X POST http://127.0.0.1:52488/sleep`)*
  LidLock immediately disengages closed-lid mode and puts the MacBook safely to sleep.
* **If you reply "continue"**:
  Hermes Agent acknowledges, and the MacBook continues running your background tasks.
* **Emergency Fail-Safe Floor (4%)**:
  If you do not reply and the battery reaches 4%, LidLock automatically forces normal macOS sleep to prevent the lithium battery from experiencing an abrupt 0% power drop.

---

## 🛠️ CLI Commands for Hermes Agent

Hermes Agent can query and control LidLock at any time via bash tool:

| Command | Action |
|---------|--------|
| `lidlock status` | Returns JSON status of battery, power source, and clamshell awake mode |
| `lidlock sleep` | Re-enables sleep and commands MacBook to sleep immediately |
| `lidlock continue` | Acknowledges low-battery warning and keeps running |
| `lidlock wake` | Turns closed-lid awake mode ON |
| `lidlock disable` | Turns closed-lid awake mode OFF |
| `lidlock test` | Sends a test ping to Hermes WhatsApp gateway |

---

## ⚙️ Customizing Settings
Click the Menu Bar icon → click the **Gear (Settings)** icon:
* **Low Battery Alert Threshold**: Adjust from 5% to 30% (Default: 15%).
* **Emergency Safety Floor**: Adjust from 2% to 10% (Default: 4%).
* **Hermes Webhook URL**: Set your custom Hermes gateway URL or port.
* **Local Control Port**: Default `52488`.

---

## 🗑️ Clean Uninstallation
To restore default macOS sleep settings and remove all files:
```bash
./uninstall.sh
```
