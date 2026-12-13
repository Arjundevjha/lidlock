import Foundation
import LidLockLib

func runLidLockCoordinatorTests() {
    print("\n--- Running LidLockCoordinatorTests ---")

    // Test 1: Coordinator stays awake even when battery drops to 15%, 4%, and 1%
    do {
        let mockPower = MockPowerController(initialAwake: false)
        let mockBattery = MockBatteryMonitor(
            initialState: BatteryState(level: 80, isCharging: false, isACPower: false)
        )
        let suiteName = "com.lidlock.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let prefs = PreferencesManager(defaults: defaults)

        let coordinator = LidLockCoordinator(
            powerController: mockPower,
            batteryMonitor: mockBattery,
            preferences: prefs
        )
        coordinator.start()

        try? coordinator.setKeepAwake(true)
        assertTrue(coordinator.isAwakeActive, "Coordinator should be awake when enabled")
        assertTrue(mockPower.isClamshellAwake, "PowerController should be awake when enabled")

        for level in [15, 4, 1] {
            mockBattery.simulateStateChange(level: level, isCharging: false, isACPower: false)
            assertTrue(coordinator.isAwakeActive, "Coordinator must stay awake at \(level)% battery")
            assertTrue(mockPower.isClamshellAwake, "PowerController must stay awake at \(level)% battery")
            assertEqual(coordinator.currentBatteryState.level, level, "Battery level should update to \(level)%")
        }

        coordinator.stop()
        assertFalse(coordinator.isAwakeActive, "Coordinator should restore normal sleep on stop")
        assertFalse(mockPower.isClamshellAwake, "PowerController should restore normal sleep on stop")
    }

    // Test 2: Toggle keep awake & keepAwakeOnLaunch preference
    do {
        let mockPower = MockPowerController(initialAwake: false)
        let mockBattery = MockBatteryMonitor(
            initialState: BatteryState(level: 100, isCharging: true, isACPower: true)
        )
        let suiteName = "com.lidlock.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let prefs = PreferencesManager(defaults: defaults)
        prefs.keepAwakeOnLaunch = true

        let coordinator = LidLockCoordinator(
            powerController: mockPower,
            batteryMonitor: mockBattery,
            preferences: prefs
        )
        coordinator.start()

        assertTrue(coordinator.isAwakeActive, "Should keep awake on launch when preference is enabled")
        assertTrue(mockPower.isClamshellAwake, "PowerController should be awake on launch")

        try? coordinator.toggleKeepAwake()
        assertFalse(coordinator.isAwakeActive, "Toggle should disable awake mode")
        assertFalse(mockPower.isClamshellAwake, "PowerController should be disabled after toggle")

        try? coordinator.toggleKeepAwake()
        assertTrue(coordinator.isAwakeActive, "Toggle should re-enable awake mode")
        assertTrue(mockPower.isClamshellAwake, "PowerController should be re-enabled after toggle")

        coordinator.stop()
    }

    // Test 3: IOKitBatteryMonitor.readCurrentIOKitState() does not crash on repeated calls
    do {
        for _ in 0..<5 {
            let state = IOKitBatteryMonitor.readCurrentIOKitState()
            assertTrue(state.level >= 0 && state.level <= 100, "Battery level should be 0...100, got \(state.level)")
        }
    }

    // Test 4: SystemPowerController acquires both system and display idle-sleep assertions
    do {
        let tmpDir = FileManager.default.temporaryDirectory
        let mockHelper = tmpDir.appendingPathComponent("lidlock-test-helper-\(UUID().uuidString).sh")
        try "#!/bin/sh\nexit 0\n".write(to: mockHelper, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: mockHelper.path)
        defer { try? FileManager.default.removeItem(at: mockHelper) }

        func currentProcessAssertionLines() -> String {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
            process.arguments = ["-g", "assertions"]
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = pipe
            guard (try? process.run()) != nil else { return "" }
            process.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let output = String(data: data, encoding: .utf8) ?? ""
            let pidMarker = "pid \(ProcessInfo.processInfo.processIdentifier)("
            return output
                .components(separatedBy: .newlines)
                .filter { $0.contains(pidMarker) }
                .joined(separator: "\n")
        }

        let controller = SystemPowerController(helperPath: mockHelper.path)
        try controller.setClamshellAwake(true)
        let activeLines = currentProcessAssertionLines()
        assertTrue(activeLines.contains("PreventUserIdleSystemSleep"),
                   "Should hold PreventUserIdleSystemSleep assertion")
        assertTrue(activeLines.contains("PreventUserIdleDisplaySleep"),
                   "Should hold PreventUserIdleDisplaySleep assertion to prevent screen dimming/sleep")

        try controller.setClamshellAwake(false)
        let releasedLines = currentProcessAssertionLines()
        assertFalse(releasedLines.contains("PreventUserIdleSystemSleep"),
                    "Should release PreventUserIdleSystemSleep assertion")
        assertFalse(releasedLines.contains("PreventUserIdleDisplaySleep"),
                    "Should release PreventUserIdleDisplaySleep assertion")
    } catch {
        fail("SystemPowerController assertion test threw unexpected error: \(error)")
    }
}
