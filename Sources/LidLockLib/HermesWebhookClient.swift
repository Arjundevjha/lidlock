import Foundation

public struct HermesAlertPayload: Codable, Equatable, Sendable {
    public let event: String
    public let device: String
    public let batteryLevel: Int
    public let isCharging: Bool
    public let clamshellActive: Bool
    public let prompt: String
    public let timestamp: String

    enum CodingKeys: String, CodingKey {
        case event
        case device
        case batteryLevel = "battery_level"
        case isCharging = "is_charging"
        case clamshellActive = "clamshell_active"
        case prompt
        case timestamp
    }

    public init(event: String,
                device: String = "macbook",
                batteryLevel: Int,
                isCharging: Bool,
                clamshellActive: Bool,
                prompt: String,
                timestamp: String = ISO8601DateFormatter().string(from: Date())) {
        self.event = event
        self.device = device
        self.batteryLevel = batteryLevel
        self.isCharging = isCharging
        self.clamshellActive = clamshellActive
        self.prompt = prompt
        self.timestamp = timestamp
    }
}

public enum HermesWebhookError: LocalizedError, Equatable {
    case invalidURL(String)
    case networkError(String)
    case serverError(statusCode: Int, body: String)

    public var errorDescription: String? {
        switch self {
        case .invalidURL(let url):
            return "Invalid Hermes webhook URL: \(url)"
        case .networkError(let msg):
            return "Network connection to Hermes gateway failed: \(msg)"
        case .serverError(let code, let body):
            return "Hermes gateway returned HTTP \(code): \(body)"
        }
    }
}

public protocol WebhookSessionProtocol: AnyObject {
    func executePost(url: URL, data: Data) async throws -> (data: Data, response: HTTPURLResponse)
}

public final class DefaultWebhookSession: WebhookSessionProtocol {
    private let session: URLSession

    public init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 6.0
        config.timeoutIntervalForResource = 10.0
        self.session = URLSession(configuration: config)
    }

    public func executePost(url: URL, data: Data) async throws -> (data: Data, response: HTTPURLResponse) {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("LidLock-Agent/1.0", forHTTPHeaderField: "User-Agent")
        request.httpBody = data

        let (responseData, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw HermesWebhookError.networkError("Invalid response type from gateway")
        }
        return (responseData, httpResponse)
    }
}

public final class MockWebhookSession: WebhookSessionProtocol {
    public var lastRequestedURL: URL?
    public var lastSentData: Data?
    public var simulatedStatusCode: Int = 200
    public var simulatedResponseBody: String = "{\"status\":\"ok\"}"
    public var shouldThrowError: Error?

    public init() {}

    public func executePost(url: URL, data: Data) async throws -> (data: Data, response: HTTPURLResponse) {
        if let error = shouldThrowError {
            throw error
        }
        self.lastRequestedURL = url
        self.lastSentData = data

        let response = HTTPURLResponse(url: url, statusCode: simulatedStatusCode, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"])!
        let data = simulatedResponseBody.data(using: .utf8) ?? Data()
        return (data, response)
    }
}

public final class HermesWebhookClient {
    private let session: WebhookSessionProtocol

    public init(session: WebhookSessionProtocol = DefaultWebhookSession()) {
        self.session = session
    }

    public func sendAlert(endpoint: String, payload: HermesAlertPayload) async throws -> (statusCode: Int, body: String) {
        guard let url = URL(string: endpoint) else {
            throw HermesWebhookError.invalidURL(endpoint)
        }

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let jsonData: Data
        do {
            jsonData = try encoder.encode(payload)
        } catch {
            throw HermesWebhookError.networkError("Failed to encode JSON payload: \(error.localizedDescription)")
        }

        do {
            let (data, response) = try await session.executePost(url: url, data: jsonData)
            let body = String(data: data, encoding: .utf8) ?? ""
            if (200...299).contains(response.statusCode) {
                return (response.statusCode, body)
            } else {
                throw HermesWebhookError.serverError(statusCode: response.statusCode, body: body)
            }
        } catch let err as HermesWebhookError {
            throw err
        } catch {
            throw HermesWebhookError.networkError(error.localizedDescription)
        }
    }

    public func sendTestPing(endpoint: String) async throws -> Bool {
        let payload = HermesAlertPayload(
            event: "test_ping",
            batteryLevel: 100,
            isCharging: true,
            clamshellActive: true,
            prompt: "[LidLock Test Alert] Verified connection from LidLock to Hermes Agent WhatsApp gateway."
        )
        let (status, _) = try await sendAlert(endpoint: endpoint, payload: payload)
        return (200...299).contains(status)
    }
}
