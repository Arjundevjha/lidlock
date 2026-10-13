import Foundation
import LidLockLib

func runHermesWebhookTests() async {
    print("\n--- Running HermesWebhookTests ---")

    // Test 1: Payload Serialization
    do {
        let payload = HermesAlertPayload(
            event: "battery_threshold_reached",
            device: "macbook",
            batteryLevel: 15,
            isCharging: false,
            clamshellActive: true,
            prompt: "Test battery alert prompt",
            timestamp: "2026-10-13T12:00:00Z"
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(payload),
              let jsonString = String(data: data, encoding: .utf8) else {
            fail("Failed to encode HermesAlertPayload")
            return
        }

        assertTrue(jsonString.contains("\"battery_level\":15"), "JSON contains battery_level")
        assertTrue(jsonString.contains("\"clamshell_active\":true"), "JSON contains clamshell_active")
        assertTrue(jsonString.contains("\"device\":\"macbook\""), "JSON contains device")
        assertTrue(jsonString.contains("\"event\":\"battery_threshold_reached\""), "JSON contains event")
        assertTrue(jsonString.contains("\"is_charging\":false"), "JSON contains is_charging")
        assertTrue(jsonString.contains("\"prompt\":\"Test battery alert prompt\""), "JSON contains prompt")
    }

    // Test 2: Successful Webhook Delivery
    do {
        let mockSession = MockWebhookSession()
        mockSession.simulatedStatusCode = 200
        mockSession.simulatedResponseBody = "{\"status\":\"delivered\",\"recipient\":\"whatsapp\"}"

        let client = HermesWebhookClient(session: mockSession)
        let payload = HermesAlertPayload(
            event: "battery_threshold_reached",
            batteryLevel: 15,
            isCharging: false,
            clamshellActive: true,
            prompt: "Battery is low"
        )

        do {
            let (status, body) = try await client.sendAlert(endpoint: "http://127.0.0.1:8080/webhook", payload: payload)
            assertEqual(status, 200, "Response status code is 200")
            assertTrue(body.contains("whatsapp"), "Response body contains whatsapp")
            assertEqual(mockSession.lastRequestedURL?.absoluteString, "http://127.0.0.1:8080/webhook")
            assertNotNil(mockSession.lastSentData, "Sent data should not be nil")
        } catch {
            fail("sendAlert threw unexpected error: \(error)")
        }
    }

    // Test 3: Server Error Handling
    do {
        let mockSession = MockWebhookSession()
        mockSession.simulatedStatusCode = 502
        mockSession.simulatedResponseBody = "{\"error\":\"bad_gateway\"}"

        let client = HermesWebhookClient(session: mockSession)
        let payload = HermesAlertPayload(
            event: "battery_threshold_reached",
            batteryLevel: 15,
            isCharging: false,
            clamshellActive: true,
            prompt: "Battery is low"
        )

        do {
            _ = try await client.sendAlert(endpoint: "http://127.0.0.1:8080/webhook", payload: payload)
            fail("Expected HermesWebhookError.serverError but call succeeded")
        } catch let HermesWebhookError.serverError(code, body) {
            assertEqual(code, 502, "Error status code matches")
            assertTrue(body.contains("bad_gateway"), "Error body matches")
        } catch {
            fail("Unexpected error type: \(error)")
        }
    }

    // Test 4: Invalid URL Handling
    do {
        let client = HermesWebhookClient(session: MockWebhookSession())
        let payload = HermesAlertPayload(
            event: "test",
            batteryLevel: 50,
            isCharging: false,
            clamshellActive: true,
            prompt: "test"
        )

        do {
            _ = try await client.sendAlert(endpoint: "", payload: payload)
            fail("Expected invalidURL error")
        } catch let HermesWebhookError.invalidURL(url) {
            assertEqual(url, "", "Invalid URL detected")
        } catch {
            fail("Unexpected error: \(error)")
        }
    }
}
