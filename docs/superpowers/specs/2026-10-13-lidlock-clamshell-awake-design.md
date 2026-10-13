# Design Specification: LidLock (macOS Clamshell Sleep Inhibit Utility with Hermes Agent Integration)

**Date:** 2026-10-13  
**Status:** Approved by User  
**Target Platform:** macOS 12+ (Apple Silicon arm64 & Intel x86_64)  
**Destination:** Portable standalone application (`LidLock.app`) to be deployed on a remote/separate MacBook running Hermes Agent.  
**Strict Safety Rule:** Zero modifications to host system power settings (`pmset`) on the build machine. All power management commands are strictly packaged for execution on the target machine only.

---

## 1. Executive Summary & Problem Statement
By default, macOS forces a MacBook into clamshell sleep when the lid is closed unless connected simultaneously to AC power, an external display, and external keyboard/mouse peripherals. Standard user-space power assertions (`IOPMAssertionCreateWithName`) only prevent idle display sleep while the lid remains open.

`LidLock` is a lightweight, native macOS Menu Bar application that:
1. Prevents clamshell sleep on both AC power and battery power by controlling `pmset -a disablesleep 1/0` via an isolated, audited helper.
2. Monitors battery level in real-time using native `IOPowerSources` push events with zero polling overhead.
3. Dispatches an automated HTTP webhook alert to a local **Hermes Agent** gateway when battery level drops to 15% (configurable).
4. Listens on a local HTTP control endpoint and CLI command (`http://localhost:52488` / `lidlock sleep`) so Hermes Agent can programmatically put the MacBook to sleep after asking the user on WhatsApp.
5. Implements a critical emergency shutoff floor (default 4%) to prevent total battery exhaustion if the user does not respond.

---

## 2. Architecture & Components

```
+-----------------------------------------------------------------------------------+
|                              Target MacBook                                       |
|                                                                                   |
|  +-----------------------------------------------------------------------------+  |
|  |                           LidLock.app (Swift / SwiftUI)                     |  |
|  |                                                                             |  |
|  |  [ Status Item UI ] <---> [ App State & Config ]                            |  |
|  |          |                        |                                         |  |
|  |          v                        v                                         |  |
|  |  [ PowerController ]     [ BatteryMonitor (IOKit) ]                         |  |
|  |          |                        |                                         |  |
|  |          |                        | (Discharging & Battery <= 15%)          |  |
|  |          |                        v                                         |  |
|  |          |               [ HermesWebhookClient ]                            |  |
|  |          |                        |                                         |  |
|  |          |                        v (POST http://localhost:8080/webhook)    |  |
|  |  [ LocalHttpServer ]     [ Hermes Agent Gateway ]                           |  |
|  |    (:52488)                       |                                         |  |
|  |      ^                            v (Sends WhatsApp text to User)           |  |
|  |      |                   [ User on WhatsApp ]                               |  |
|  |      |                            |                                         |  |
|  |      |                            v (Replies "sleep")                       |  |
|  |      +---- (POST /sleep) ---------+                                         |  |
|  |                                                                             |  |
|  |  [ Privileged Helper ]                                                      |  |
|  |    /usr/local/bin/lidlock-helper -> executes `pmset -a disablesleep 0|1`    |  |
|  +-----------------------------------------------------------------------------+  |
+-----------------------------------------------------------------------------------+
```

### Component Breakdown
1. **`LidLockApp` & Status Bar Controller (`StatusBarItemController.swift`)**:
   - Manages the `NSStatusItem` in the macOS menu bar.
   - Dynamic icon: `lock.laptopcomputer` / `bolt.fill` (Active Awake) vs `moon.zzz` (Normal Sleep / Inactive).
   - Hosts the SwiftUI popover for settings, battery status, and manual overrides.

2. **`PowerControllerProtocol` & Implementations**:
   - `MockPowerController`: Used in unit tests and development; records state transitions without running any system commands.
   - `SystemPowerController`: Interacts with `lidlock-helper` to toggle `pmset -a disablesleep 1` (Active) and `pmset -a disablesleep 0` (Inactive/Restored).
   - Lifecycle protection: Guarantees sleep restoration on `NSApplication.willTerminateNotification` and POSIX signal handlers (`SIGTERM`, `SIGINT`).

3. **`BatteryMonitor` (`BatteryMonitor.swift`)**:
   - Uses `IOPowerSources.h` run loop notifications (`IOPSNotificationCreateRunLoopSource`).
   - Emits battery percentage, external power status (AC vs Battery), and state of charge.
   - State machine with hysteresis: Fires low-battery trigger once per discharge cycle; resets trigger only when connected to AC power and charged back above threshold + 2%.

4. **`HermesWebhookClient` (`HermesWebhookClient.swift`)**:
   - Asynchronous `URLSession` client.
   - Sends structured JSON to configured gateway URL (default: `http://127.0.0.1:8080/webhook`).
   - Configurable timeout (5 seconds) with retry handling and diagnostic test button.

5. **`LocalControlServer` (`LocalControlServer.swift`)**:
   - Lightweight embedded HTTP server (using `NWListener` from Apple's Network framework - zero external dependencies).
   - Port 52488 (configurable in preferences).
   - Routes:
     - `POST /sleep`: Triggers sleep reversion (`pmset -a disablesleep 0`) and puts system to sleep.
     - `POST /continue`: Acknowledges the low-battery warning and keeps running.
     - `POST /wake`: Re-engages closed-lid awake mode.
     - `GET /status`: Returns JSON status:
       ```json
       {
         "clamshell_awake": true,
         "battery_level": 15,
         "is_charging": false,
         "power_source": "Battery",
         "threshold": 15,
         "emergency_floor": 4
       }
       ```

6. **Privileged Helper Tool (`lidlock-helper`)**:
   - Minimal C/Swift command-line binary.
   - Installs with `setuid root` permissions via macOS `AuthorizationExecuteWithPrivileges` / `SMAppService` or a 1-click guided authorization on the target Mac.
   - Whitelist validation: Strictly accepts only arguments `enable` or `disable`.

---

## 3. Data Flow & Event Sequences

### Sequence A: Low Battery Notification via WhatsApp
1. MacBook is running on battery with lid closed (`pmset -a disablesleep 1` is active).
2. Battery drains to <= 15%.
3. `BatteryMonitor` detects threshold crossing while `isCharging == false`.
4. `BatteryMonitor` marks `alertDispatched = true` and calls `HermesWebhookClient.sendAlert(...)`.
5. Webhook sends:
   ```json
   {
     "event": "battery_threshold_reached",
     "device": "macbook",
     "battery_level": 15,
     "is_charging": false,
     "clamshell_active": true,
     "prompt": "MacBook battery reached 15%. Closed-lid mode is active. Reply 'sleep' to sleep or 'continue' to keep running."
   }
   ```
6. Hermes Agent receives payload on local gateway, formats WhatsApp text, and messages the user.

### Sequence B: Remote Sleep Command Execution
1. User replies "sleep" to Hermes on WhatsApp.
2. Hermes Agent executes an HTTP request to `http://localhost:52488/sleep` (or runs `lidlock sleep` in shell).
3. `LocalControlServer` parses request and invokes `PowerController.setClamshellAwake(false)`.
4. `PowerController` runs `lidlock-helper disable` -> executes `pmset -a disablesleep 0`.
5. `PowerController` invokes `pmset sleepnow` or `IOPMSleepSystem(kIOPMNullConnect)`.
6. macOS safely goes to sleep.

### Sequence C: Emergency Shutoff Fail-Safe
1. If no response is received from the user and battery continues to drain down to the emergency floor (4%):
2. `BatteryMonitor` immediately forces `PowerController.setClamshellAwake(false)`.
3. Dispatches an emergency webhook to Hermes: `"event": "emergency_sleep_forced"`.
4. Allows macOS to hibernate/sleep naturally before battery hits 0% hardware shutdown.

---

## 4. User Interface & Menu Bar UX

### Menu Bar Popover Layout
```
+-----------------------------------------------------+
|  LidLock                                     [● ON] |
|  Keep Awake (Closed Clamshell)                      |
|                                                     |
|  Power: Discharging (78%)                           |
|  [==========================......] 78%             |
|                                                     |
|  -------------------------------------------------  |
|  Hermes Agent Gateway:                              |
|  URL: http://127.0.0.1:8080/webhook                 |
|  Status: Connected                    [Test Alert]  |
|                                                     |
|  v Settings                                         |
|    Low Battery Alert:         [ 15% ]               |
|    Emergency Sleep Floor:     [  4% ]               |
|    Local Control Port:        [ 52488 ]             |
|                                                     |
|  -------------------------------------------------  |
|  Helper Status: Installed & Authorized              |
|  [Quit LidLock] (Restores Normal Sleep)             |
+-----------------------------------------------------+
```

---

## 5. Security & Isolation Invariants

1. **Host Build Machine Safety**:
   - Absolutely no invocation of `pmset -a disablesleep` on this build machine.
   - Unit tests run strictly against `MockPowerController`.
2. **Target Machine Security**:
   - `lidlock-helper` binary validates inputs strictly against an enum (`enable`, `disable`, `status`). It does not accept arbitrary shell commands or command injection vectors.
   - `LocalControlServer` binds strictly to `127.0.0.1` (loopback only), preventing remote network access from the LAN.
3. **Clean Teardown Invariant**:
   - Under any crash, kill signal, or exit, `LidLock` ensures `pmset -a disablesleep 0` is executed to prevent a permanently un-sleepable Mac.

---

## 6. Testing Strategy

1. **Unit Testing (`Tests/LidLockTests/`)**:
   - `BatteryThresholdTests`: Tests threshold crossings (16% -> 15% triggers, 15% -> 14% does not retrigger, plug into AC rearms trigger).
   - `WebhookPayloadTests`: Verifies JSON schema serialization, encoding, and error handling.
   - `LocalControlServerTests`: Tests HTTP GET `/status`, POST `/sleep`, POST `/continue` on localhost.
2. **Portability & Build Verification**:
   - Compiled using Swift Package Manager (`swift build -c release`).
   - Packaged into `LidLock.app` bundle with `Info.plist`, entitlements, and helper binary.
   - Packaged into `LidLock.zip` ready for AirDrop / transfer to target MacBook.
