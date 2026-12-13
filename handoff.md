# Session Handoff: LidLock macOS Never-Sleep Menu Bar Utility

## Executive Summary
1. **In-App Polish & Zero-Friction Setup**:
   - Added `hasSleepPermission` and `setupSleepPermission()` to `SystemPowerController` (`Sources/LidLockLib/PowerController.swift`), enabling one-click native macOS admin permission setup (`NSAppleScript` + `visudo -cf` validation) directly from the Menu Bar UI.
   - Added `LaunchAtLoginManager` (`Sources/LidLockLib/LaunchAtLoginManager.swift`) backed by `SMAppService.mainApp` and exposed a **Launch at Login** toggle in `AppView.swift`.
   - Removed the unused `Sources/LidLockHelper` Swift executable target from `Package.swift`.
2. **Open-Source Distribution Channels**:
   - **One-line `curl` & Clone/Build**: Root `install.sh` and `uninstall.sh` support both `curl -fsSL ... | bash` (with `/dev/tty` sudo handling and GitHub Release binary fast path + source fallback) and local `./install.sh` source builds.
   - **Homebrew Cask**: Added `Casks/lidlock.rb` with quarantine removal, clean uninstall restoring `pmset -a disablesleep 0`, and caveats.
   - **Packaging**: Updated `scripts/package.sh` to support `--native`, `--version <ver>`, `visudo -cf` validation, and universal `arm64` + `x86_64` builds.
3. **CI, Release & Documentation**:
   - Added `.github/workflows/ci.yml` (`swift build` + `swift run lidlock-tests` on `macos-latest`) and `.github/workflows/release.yml` (universal `LidLock.zip` + SHA-256 on `v*` tags).
   - Replaced `HOW_TO_USE.md` with `README.md`, added MIT `LICENSE`, and updated `.gitignore`.

---

## Active State of Codebase Files
- **Branch**: `feat/open-source-distribution`
- **Core Library**: `Sources/LidLockLib/` (`PowerController.swift`, `BatteryMonitor.swift`, `LidLockCoordinator.swift`, `PreferencesManager.swift`, `LaunchAtLoginManager.swift`)
- **Menu Bar App**: `Sources/LidLockApp/` (`LidLockApp.swift`, `AppView.swift`)
- **Tests**: `Tests/LidLockTests/` (`main.swift`, `LidLockCoordinatorTests.swift`, `TestHarness.swift`)
- **Install & Packaging**: `install.sh`, `uninstall.sh`, `scripts/package.sh`, `Casks/lidlock.rb`
- **CI/CD & Docs**: `.github/workflows/ci.yml`, `.github/workflows/release.yml`, `README.md`, `LICENSE`
