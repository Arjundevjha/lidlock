# Implementation Plan - LidLock (macOS Clamshell Sleep Inhibit with Hermes Agent Integration)

Build a native macOS Menu Bar application and standalone package for a target MacBook that maintains system wakefulness when the lid is closed (closed-shell mode), monitors battery, alerts the user via Hermes Agent on WhatsApp at 15% battery, and accepts remote control commands from Hermes Agent.

## User Review Required

> [!IMPORTANT]
> **Strict Safety Invariant**: Absolutely NO modification of host system sleep settings (`pmset -a disablesleep`) will be performed on this build machine. All power management commands will be compiled into the binary payload for execution on the target MacBook only, and unit tests will run strictly against `MockPowerController`.

> [!NOTE]
> The target MacBook can run this application without Xcode installed. We will compile the Swift binaries into a complete, standalone `.app` bundle (`LidLock.app`) and produce a portable `.zip` archive with a quick-start guide (`HOW_TO_USE.md`).

---

## Proposed Changes

### 1. Project Initialization & Architecture Setup
- Initialize Swift Package Manager project with modular targets:
  - `LidLockLib`: Core domain logic (IOKit battery monitoring, Network framework HTTP server, Webhook client, Preferences).
  - `LidLockHelper`: The root helper binary (`pmset` mediator).
  - `LidLockCLI`: Command-line tool for Hermes Agent or scripts (`lidlock sleep`, `status`, `wake`).
  - `LidLockApp`: The native macOS Menu Bar SwiftUI application.
  - `LidLockTests`: Automated unit and integration test suite.

### 2. Core Library Implementation (`LidLockLib`)
- **`PowerControllerProtocol.swift`**: Defines `setClamshellAwake(Bool)`, `isClamshellAwake()`, `putSystemToSleep()`.
- **`MockPowerController.swift`**: Thread-safe in-memory mock for automated testing.
- **`SystemPowerController.swift`**: Executes `lidlock-helper` safely on the target Mac.
- **`BatteryMonitor.swift`**: Native `IOPowerSources` event-driven battery monitoring with hysteresis and state tracking.
- **`HermesWebhookClient.swift`**: Async `URLSession` client sending JSON alerts to Hermes gateway.
- **`LocalControlServer.swift`**: Zero-dependency local HTTP server using Apple's `Network.framework` (`NWListener`) on `127.0.0.1:52488`.
- **`PreferencesManager.swift`**: Persistent configuration store (alert threshold, emergency floor, webhook URL, control port).

### 3. Privileged Helper & CLI Tools
- **`LidLockHelper`**: Minimal C/Swift binary strictly validating `enable`, `disable`, and `status` commands.
- **`LidLockCLI`**: CLI tool allowing Hermes Agent to query `lidlock status` or execute `lidlock sleep`.

### 4. SwiftUI Menu Bar Application (`LidLockApp`)
- Native menu bar extra with live icon indicators (Active/Awake vs Inactive).
- Popover showing battery level, AC/Battery status, Hermes Gateway status with "Test Alert" button.
- Settings view for threshold, port, and webhook endpoint.
- Clean exit handler (`SIGTERM`, `SIGINT`, `applicationWillTerminate`) to guarantee sleep restoration.

### 5. Automated Verification & Testing
- Unit tests for battery thresholds, debounce hysteresis, and emergency floor.
- Webhook JSON formatting and mock HTTP delivery tests.
- Local HTTP control server loopback tests (`GET /status`, `POST /sleep`, `POST /continue`).

### 6. Build, Bundle Packaging & Documentation
- Build release binaries.
- Package into standalone `LidLock.app` bundle with `Info.plist` and assets.
- Generate `HOW_TO_USE.md` with 3-step setup instructions for the target MacBook.
- Archive into `LidLock.zip`.

---

## Verification Plan

### Automated Tests
1. Run full test suite:
   ```bash
   swift test
   ```
2. Validate zero system sleep modifications occurred on the build machine.
3. Validate local loopback HTTP server integration (`NWListener` on localhost).
4. Validate battery state machine edge cases.

### Build Verification
1. Build release binaries:
   ```bash
   swift build -c release
   ```
2. Verify bundle structure and permissions:
   ```bash
   ls -la LidLock.app/Contents/MacOS/
   ```
