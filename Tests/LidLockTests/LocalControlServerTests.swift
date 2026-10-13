import Foundation
import LidLockLib

func runLocalControlServerTests() {
    print("\n--- Running LocalControlServerTests ---")

    // Test 1: Status endpoint
    do {
        let mockPower = MockPowerController(initialAwake: true)
        let mockBattery = MockBatteryMonitor(
            initialState: BatteryState(level: 15, isCharging: false, isACPower: false, timeRemainingMinutes: 45),
            threshold: 15.0,
            emergencyFloor: 4.0
        )
        let server = LocalControlServer(port: 52488, powerController: mockPower, batteryMonitor: mockBattery)

        let response = server.processHttpRequest("GET /status HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n")

        assertTrue(response.contains("HTTP/1.1 200 OK"), "Status returns 200")
        assertTrue(response.contains("\"clamshell_awake\" : true") || response.contains("\"clamshell_awake\": true"), "Contains clamshell_awake")
        assertTrue(response.contains("\"battery_level\" : 15") || response.contains("\"battery_level\": 15"), "Contains battery_level")
        assertTrue(response.contains("\"power_source\" : \"Battery\"") || response.contains("\"power_source\": \"Battery\""), "Contains power_source")
    }

    // Test 2: Sleep endpoint triggers power controller
    do {
        let mockPower = MockPowerController(initialAwake: true)
        let mockBattery = MockBatteryMonitor()
        let server = LocalControlServer(port: 52488, powerController: mockPower, batteryMonitor: mockBattery)

        var sleepHookCalled = false
        server.onSleepRequested = {
            sleepHookCalled = true
        }

        let response = server.processHttpRequest("POST /sleep HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n")

        assertTrue(response.contains("HTTP/1.1 200 OK"), "Sleep returns 200")
        assertTrue(response.contains("sleep_initiated"), "Contains sleep_initiated")
        assertTrue(sleepHookCalled, "onSleepRequested hook invoked")
        assertEqual(mockPower.putSystemToSleepCalls, 1, "putSystemToSleep called once")
    }

    // Test 3: Continue endpoint
    do {
        let mockPower = MockPowerController(initialAwake: true)
        let mockBattery = MockBatteryMonitor()
        let server = LocalControlServer(port: 52488, powerController: mockPower, batteryMonitor: mockBattery)

        var continueHookCalled = false
        server.onContinueRequested = {
            continueHookCalled = true
        }

        let response = server.processHttpRequest("POST /continue HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n")

        assertTrue(response.contains("HTTP/1.1 200 OK"), "Continue returns 200")
        assertTrue(response.contains("continue"), "Body contains continue")
        assertTrue(continueHookCalled, "onContinueRequested hook invoked")
    }

    // Test 4: Wake and Disable endpoints
    do {
        let mockPower = MockPowerController(initialAwake: false)
        let mockBattery = MockBatteryMonitor()
        let server = LocalControlServer(port: 52488, powerController: mockPower, batteryMonitor: mockBattery)

        let wakeResp = server.processHttpRequest("POST /wake HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n")
        assertTrue(wakeResp.contains("HTTP/1.1 200 OK"), "Wake returns 200")
        assertTrue(mockPower.isClamshellAwake, "Mock power is awake")

        let disableResp = server.processHttpRequest("POST /disable HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n")
        assertTrue(disableResp.contains("HTTP/1.1 200 OK"), "Disable returns 200")
        assertFalse(mockPower.isClamshellAwake, "Mock power is not awake")
    }

    // Test 5: Not found
    do {
        let mockPower = MockPowerController()
        let mockBattery = MockBatteryMonitor()
        let server = LocalControlServer(port: 52488, powerController: mockPower, batteryMonitor: mockBattery)

        let response = server.processHttpRequest("GET /unknown/path HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n")
        assertTrue(response.contains("HTTP/1.1 404 Not Found"), "Returns 404")
        assertTrue(response.contains("\"not_found\""), "Body contains not_found")
    }
}
