import Foundation
import LidLockLib

func runBatteryThresholdTests() {
    print("\n--- Running BatteryThresholdTests ---")

    final class MockDelegate: BatteryMonitorDelegate {
        var thresholdEvents: [(level: Int, state: BatteryState)] = []
        var emergencyEvents: [(level: Int, state: BatteryState)] = []
        var stateChanges: [BatteryState] = []

        func batteryDidReachThreshold(level: Int, state: BatteryState) {
            thresholdEvents.append((level, state))
        }

        func batteryDidReachEmergencyFloor(level: Int, state: BatteryState) {
            emergencyEvents.append((level, state))
        }

        func batteryStateDidChange(state: BatteryState) {
            stateChanges.append(state)
        }
    }

    // Test 1: Battery threshold crossing and hysteresis
    do {
        let monitor = MockBatteryMonitor(threshold: 15.0, emergencyFloor: 4.0)
        let delegate = MockDelegate()
        monitor.delegate = delegate
        monitor.startMonitoring()

        // 1. Fully charged on AC
        monitor.simulateStateChange(level: 100, isCharging: true, isACPower: true)
        assertEqual(delegate.thresholdEvents.count, 0, "No alert on full AC")
        assertFalse(monitor.isAlertDispatched, "Alert should not be dispatched")

        // 2. Unplugged, draining to 50%
        monitor.simulateStateChange(level: 50, isCharging: false, isACPower: false)
        assertEqual(delegate.thresholdEvents.count, 0, "No alert at 50%")
        assertFalse(monitor.isAlertDispatched)

        // 3. Draining to 16% (just above threshold)
        monitor.simulateStateChange(level: 16, isCharging: false, isACPower: false)
        assertEqual(delegate.thresholdEvents.count, 0, "No alert at 16%")
        assertFalse(monitor.isAlertDispatched)

        // 4. Hitting threshold at 15%
        monitor.simulateStateChange(level: 15, isCharging: false, isACPower: false)
        assertEqual(delegate.thresholdEvents.count, 1, "Alert must fire at 15%")
        assertEqual(delegate.thresholdEvents[0].level, 15)
        assertTrue(monitor.isAlertDispatched, "isAlertDispatched should be true")

        // 5. Draining further to 14%, 12%, 10% (should NOT re-fire duplicate alert)
        monitor.simulateStateChange(level: 14, isCharging: false, isACPower: false)
        monitor.simulateStateChange(level: 12, isCharging: false, isACPower: false)
        monitor.simulateStateChange(level: 10, isCharging: false, isACPower: false)
        assertEqual(delegate.thresholdEvents.count, 1, "Should not spam duplicate alerts while continuing to discharge")

        // 6. Plugged back into AC and charged to 16% (below rearm threshold of 15 + 2 = 17%)
        monitor.simulateStateChange(level: 16, isCharging: true, isACPower: true)
        assertTrue(monitor.isAlertDispatched, "Should remain dispatched until safely above threshold + hysteresis")

        // 7. Charged to 18% (exceeds 17%, re-arms)
        monitor.simulateStateChange(level: 18, isCharging: true, isACPower: true)
        assertFalse(monitor.isAlertDispatched, "Should re-arm alert once charged above threshold + 2%")

        // 8. Unplugged again and discharges back down to 15%
        monitor.simulateStateChange(level: 15, isCharging: false, isACPower: false)
        assertEqual(delegate.thresholdEvents.count, 2, "Should fire new alert after rearming")
    }

    // Test 2: Emergency floor cutoff
    do {
        let monitor = MockBatteryMonitor(threshold: 15.0, emergencyFloor: 4.0)
        let delegate = MockDelegate()
        monitor.delegate = delegate
        monitor.startMonitoring()

        // Discharge down through threshold to emergency floor
        monitor.simulateStateChange(level: 15, isCharging: false, isACPower: false)
        assertEqual(delegate.thresholdEvents.count, 1)
        assertEqual(delegate.emergencyEvents.count, 0)

        // Hits 4%
        monitor.simulateStateChange(level: 4, isCharging: false, isACPower: false)
        assertEqual(delegate.emergencyEvents.count, 1, "Emergency alert should fire at 4%")
        assertEqual(delegate.emergencyEvents[0].level, 4)
        assertTrue(monitor.isEmergencyDispatched, "isEmergencyDispatched should be true")

        // Drops to 3%
        monitor.simulateStateChange(level: 3, isCharging: false, isACPower: false)
        assertEqual(delegate.emergencyEvents.count, 1, "Emergency alert should fire only once")
    }
}
