# Session Handoff: LidLock macOS Never-Sleep Menu Bar Utility

## Executive Summary
1. **Hermes & Remote Control Removed**:
   - Removed all Hermes Agent integration (`HermesWebhookClient.swift`, `HermesWebhookTests.swift`, webhook URL preferences, test alert UI/logic).
   - Removed the `lidlock` CLI (`Sources/LidLockCLI`) and `LocalControlServer` (port `52488`), making LidLock a pure macOS Menu Bar app.
   - Removed the 15% low-battery alert threshold and 4% emergency sleep floor.
2. **Force Never Sleep Behavior**:
   - When enabled, LidLock activates `pmset -a disablesleep 1` via `lidlock-helper` AND holds in-process `IOPMAssertion`s for both `kIOPMAssertionTypePreventUserIdleSystemSleep` and `kIOPMAssertionTypePreventUserIdleDisplaySleep`.
   - Prevents screen dimming, display sleep, and system sleep when idle, on both battery and AC power, with the lid open or closed, and even when the screen is manually locked, until toggled off or LidLock is quit.
   - Note: Software cannot prevent hardware power-off if the battery physically drains to 0%.
3. **Verification**:
   - `swift run lidlock-tests`: 28 assertions passed, 0 failed (including assertion checks for both `PreventUserIdleSystemSleep` and `PreventUserIdleDisplaySleep`).
   - `./scripts/package.sh`: Built universal (`arm64` + `x86_64`) `dist/LidLock.app` and `LidLock.zip`, installed to `/Applications/LidLock.app`, and verified live `pmset -g assertions`.

---

## Active State of Codebase Files
- **Repository Location**: `/Users/abc/Desktop/lidlock`
- **Universal Package**: `/Users/abc/Desktop/lidlock/dist/LidLock.app` & `/Users/abc/Desktop/lidlock/LidLock.zip`
- **Core Library**: `Sources/LidLockLib/` (`PowerController.swift`, `BatteryMonitor.swift`, `LidLockCoordinator.swift`, `PreferencesManager.swift`)
- **Menu Bar App**: `Sources/LidLockApp/` (`LidLockApp.swift`, `AppView.swift`)
- **Tests**: `Tests/LidLockTests/` (`main.swift`, `LidLockCoordinatorTests.swift`, `TestHarness.swift`)
- **Setup Guide**: `/Users/abc/Desktop/lidlock/HOW_TO_USE.md`
