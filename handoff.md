# Session Handoff: LidLock macOS Clamshell Wake Utility & Hermes WhatsApp Integration

## Executive Summary
1. **Goal Accomplished**: Created `LidLock`, a native macOS Menu Bar application and helper utility suite that keeps a target MacBook awake with the lid closed (closed-shell / clamshell mode) on both battery and AC power, integrates with Hermes Agent via WhatsApp webhook alerts at 15% battery, provides local HTTP and CLI control endpoints (`lidlock sleep`), and includes an automatic 4% emergency sleep fail-safe floor.
2. **Zero Host Interference Guaranteed**: Absolutely zero power modifications (`pmset`) were executed on the build machine. All power assertions were tested using dependency-injected mocks (`MockPowerController`).
3. **100% Test Pass Rate**: 55/55 assertions passed in the test runner (`swift run lidlock-tests`).
4. **Standalone Packaging Complete**:
   - Location: `/Users/abc/Desktop/lidlock`
   - Release Bundle: `/Users/abc/Desktop/lidlock/dist/LidLock.app`
   - Distributable Archive: `/Users/abc/Desktop/lidlock/LidLock.zip` (240 KB, ready to AirDrop / transfer to target MacBook)
   - Setup Guide: `/Users/abc/Desktop/lidlock/HOW_TO_USE.md`

---

## Active State of Codebase Files
- **Package Manifest**: `Package.swift` (Configured with targets `LidLockLib`, `LidLockApp`, `LidLockHelper`, `LidLockCLI`, `LidLockTests`).
- **Core Library (`Sources/LidLockLib/`)**:
  - `PowerController.swift`: `PowerControllerProtocol`, `MockPowerController` (testing), `SystemPowerController` (invokes `lidlock-helper`).
  - `BatteryMonitor.swift`: Native IOKit power source push event monitor (`IOKitBatteryMonitor`), `MockBatteryMonitor`, and `BatteryStateMachine` with hysteresis.
  - `HermesWebhookClient.swift`: Asynchronous `URLSession` webhook client with `HermesAlertPayload` serialization and test ping.
  - `LocalControlServer.swift`: Embedded HTTP server using Apple's `Network.framework` (`NWListener`) on loopback port 52488 (`GET /status`, `POST /sleep`, `POST /continue`, `POST /wake`).
  - `LidLockCoordinator.swift`: Central orchestrator linking power control, battery monitoring, and Hermes webhook dispatch.
  - `PreferencesManager.swift`: Persistent settings in `UserDefaults` (thresholds, URLs, ports).
- **Helper & CLI (`Sources/`)**:
  - `LidLockHelper/main.swift`: Secure root helper for `pmset -a disablesleep 0|1`.
  - `LidLockCLI/main.swift`: CLI tool for Hermes Agent (`lidlock status`, `lidlock sleep`, `lidlock test`).
- **Menu Bar Application (`Sources/LidLockApp/`)**:
  - `LidLockApp.swift`: `@main` entrypoint with `MenuBarExtra(.window)` and lifecycle termination cleanup.
  - `AppView.swift`: SwiftUI status popover with live battery gauge, wake toggle switch, Hermes status & Test Alert button, and settings drawer.
- **Automated Tests (`Tests/LidLockTests/`)**:
  - `TestHarness.swift`: Lightweight test runner and assertions (`assertTrue`, `assertEqual`).
  - `BatteryThresholdTests.swift`: Hysteresis, 15% threshold crossing, and emergency floor tests.
  - `HermesWebhookTests.swift`: JSON serialization and mock delivery tests.
  - `LocalControlServerTests.swift`: HTTP routing and command execution tests.
  - `LidLockCoordinatorTests.swift`: End-to-end integration tests.
  - `main.swift`: Test suite coordinator runner.
- **Distribution & Docs**:
  - `scripts/package.sh`: Packaging script for `.app` bundle, `install.sh`, `uninstall.sh`, and `LidLock.zip`.
  - `HOW_TO_USE.md`: Complete 3-step setup guide and Hermes configuration instructions for target Mac.
  - `docs/superpowers/specs/2026-10-13-lidlock-clamshell-awake-design.md`: Approved design spec.
  - `implementation_plan.md` & `task.md`: Plan and milestone tracking.
  - `graphify-out/`: Graphify knowledge graph (186 nodes, 406 edges).

---

## Key Technical Decisions
1. **`pmset -a disablesleep 1` for Closed-Shell Wakefulness**: Standard user-space assertions (`IOPMAssertion`) only prevent idle sleep while the display is open. `pmset disablesleep 1` disables system-level sleep entirely, keeping the CPU and Hermes Agent running with the clamshell closed even on battery power.
2. **Frictionless Root Helper (`setuid root 4755`)**: To avoid prompting the user for an admin password on every toggle, `install.sh` configures `lidlock-helper` with setuid root, strictly white-listing commands `enable`, `disable`, and `status`.
3. **Loopback Control API (`NWListener`)**: Zero-dependency embedded HTTP server on `127.0.0.1:52488` allows Hermes Agent to trigger `POST /sleep` or inspect `GET /status` using standard `curl` or the bundled `lidlock` CLI tool.
4. **Battery Debounce Hysteresis**: Prevents repeated webhook spam while the battery continues discharging below 15%; only re-arms after plugging into AC power and charging back above 17%.
5. **Emergency Fail-Safe Floor (4%)**: Automatically disengages closed-lid mode if battery hits 4% without response from WhatsApp, protecting the Mac from a hard 0% discharge.

---

## Immediate Next Steps for User
1. Transfer `/Users/abc/Desktop/lidlock/LidLock.zip` to the target MacBook.
2. Unzip and run `./install.sh` in Terminal on the target MacBook.
3. Verify menu bar icon appears and test the WhatsApp webhook ping from the popover or via `lidlock test`.
