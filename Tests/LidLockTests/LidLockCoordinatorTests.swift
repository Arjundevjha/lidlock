import Foundation
import LidLockLib

func runLidLockCoordinatorTests() async {
    print("\n--- Running LidLockCoordinatorTests ---")

    // Test 1: Coordinator alerts on low battery
    do {
        let mockPower = MockPowerController(initialAwake: true)
        let mockBattery = MockBatteryMonitor(
            initialState: BatteryState(level: 20, isCharging: false, isACPower: false),
            threshold: 15.0,
            emergencyFloor: 4.0
        )
        let mockSession = MockWebhookSession()
        mockSession.simulatedStatusCode = 200
        mockSession.simulatedResponseBody = "{\"status\":\"ok\"}"
        let webhookClient = HermesWebhookClient(session: mockSession)

        let coordinator = LidLockCoordinator(
            powerController: mockPower,
            batteryMonitor: mockBattery,
            webhookClient: webhookClient
        )
        coordinator.start()

        // Battery discharges to 15%
        mockBattery.simulateStateChange(level: 15, isCharging: false, isACPower: false)

        // Give the async task a brief moment to execute
        try? await Task.sleep(nanoseconds: 100_000_000)

        assertNotNil(mockSession.lastRequestedURL, "Request URL was captured")
        assertNotNil(mockSession.lastSentData, "Sent data was captured")
        if let data = mockSession.lastSentData, let json = String(data: data, encoding: .utf8) {
            assertTrue(json.contains("battery_threshold_reached"), "Event is battery_threshold_reached")
            assertTrue(json.contains("\"battery_level\":15") || json.contains("\"battery_level\" : 15") || json.contains("\"battery_level\": 15"), "Level is 15")
        }

        coordinator.stop()
    }

    // Test 2: Coordinator forces sleep at emergency floor
    do {
        let mockPower = MockPowerController(initialAwake: true)
        let mockBattery = MockBatteryMonitor(
            initialState: BatteryState(level: 10, isCharging: false, isACPower: false),
            threshold: 15.0,
            emergencyFloor: 4.0
        )
        let mockSession = MockWebhookSession()
        let webhookClient = HermesWebhookClient(session: mockSession)

        let coordinator = LidLockCoordinator(
            powerController: mockPower,
            batteryMonitor: mockBattery,
            webhookClient: webhookClient
        )
        coordinator.start()
        try? coordinator.setKeepAwake(true)
        assertTrue(mockPower.isClamshellAwake, "Initially awake")

        // Drop to emergency floor 4%
        mockBattery.simulateStateChange(level: 4, isCharging: false, isACPower: false)

        try? await Task.sleep(nanoseconds: 100_000_000)

        assertFalse(mockPower.isClamshellAwake, "Clamshell awake must be disabled when emergency floor is reached")

        coordinator.stop()
    }
}
