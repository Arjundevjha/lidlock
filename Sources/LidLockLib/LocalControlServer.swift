import Foundation
import Network

public final class LocalControlServer {
    public let port: UInt16
    private var listener: NWListener?
    private let powerController: PowerControllerProtocol
    private let batteryMonitor: BatteryMonitorProtocol
    private let queue = DispatchQueue(label: "com.lidlock.controlserver", qos: .userInitiated)

    public var isRunning: Bool {
        return listener?.state == .ready
    }

    public var onSleepRequested: (() -> Void)?
    public var onContinueRequested: (() -> Void)?
    public var onWakeRequested: (() -> Void)?

    public init(port: UInt16 = 52488,
                powerController: PowerControllerProtocol,
                batteryMonitor: BatteryMonitorProtocol) {
        self.port = port
        self.powerController = powerController
        self.batteryMonitor = batteryMonitor
    }

    public func start() throws {
        guard let nwPort = NWEndpoint.Port(rawValue: port) else {
            throw NSError(domain: "LocalControlServer", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid port \(port)"])
        }

        let parameters = NWParameters.tcp
        let listener = try NWListener(using: parameters, on: nwPort)
        self.listener = listener

        listener.stateUpdateHandler = { state in
            switch state {
            case .ready:
                break
            case .failed(let error):
                print("[LocalControlServer] Failed: \(error)")
            case .cancelled:
                break
            default:
                break
            }
        }

        listener.newConnectionHandler = { [weak self] connection in
            self?.handleConnection(connection)
        }

        listener.start(queue: queue)
    }

    public func stop() {
        listener?.cancel()
        listener = nil
    }

    private func handleConnection(_ connection: NWConnection) {
        connection.start(queue: queue)
        receiveNextChunk(connection: connection)
    }

    private func receiveNextChunk(connection: NWConnection) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 4096) { [weak self] content, _, isComplete, error in
            guard let self = self else { return }

            if let data = content, !data.isEmpty, let requestString = String(data: data, encoding: .utf8) {
                let response = self.processHttpRequest(requestString)
                connection.send(content: response.data(using: .utf8), completion: .contentProcessed({ _ in
                    connection.cancel()
                }))
            } else if isComplete || error != nil {
                connection.cancel()
            }
        }
    }

    public func processHttpRequest(_ rawRequest: String) -> String {
        let lines = rawRequest.components(separatedBy: "\r\n")
        guard let firstLine = lines.first else {
            return makeHttpResponse(statusCode: 400, statusText: "Bad Request", body: "{\"error\":\"empty_request\"}")
        }

        let parts = firstLine.split(separator: " ")
        guard parts.count >= 2 else {
            return makeHttpResponse(statusCode: 400, statusText: "Bad Request", body: "{\"error\":\"invalid_http_request\"}")
        }

        let method = String(parts[0]).uppercased()
        let path = String(parts[1])

        switch (method, path) {
        case ("GET", "/status"), ("GET", "/"):
            let state = batteryMonitor.currentState
            let json: [String: Any] = [
                "clamshell_awake": powerController.isClamshellAwake,
                "battery_level": state.level,
                "is_charging": state.isCharging,
                "power_source": state.isACPower ? "AC" : "Battery",
                "time_remaining_minutes": state.timeRemainingMinutes as Any,
                "threshold": batteryMonitor.threshold,
                "emergency_floor": batteryMonitor.emergencyFloor,
                "alert_dispatched": batteryMonitor.isAlertDispatched
            ]
            let jsonData = (try? JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted])) ?? Data()
            let body = String(data: jsonData, encoding: .utf8) ?? "{}"
            return makeHttpResponse(statusCode: 200, statusText: "OK", body: body)

        case ("POST", "/sleep"):
            onSleepRequested?()
            do {
                try powerController.putSystemToSleep()
                let body = "{\"status\":\"ok\",\"action\":\"sleep_initiated\",\"clamshell_awake\":false}"
                return makeHttpResponse(statusCode: 200, statusText: "OK", body: body)
            } catch {
                let body = "{\"status\":\"error\",\"message\":\"\(error.localizedDescription)\"}"
                return makeHttpResponse(statusCode: 500, statusText: "Internal Server Error", body: body)
            }

        case ("POST", "/continue"):
            onContinueRequested?()
            let body = "{\"status\":\"ok\",\"action\":\"continue\",\"message\":\"Keep awake mode remains active.\"}"
            return makeHttpResponse(statusCode: 200, statusText: "OK", body: body)

        case ("POST", "/wake"), ("POST", "/enable"):
            onWakeRequested?()
            do {
                try powerController.setClamshellAwake(true)
                let body = "{\"status\":\"ok\",\"action\":\"clamshell_awake_enabled\",\"clamshell_awake\":true}"
                return makeHttpResponse(statusCode: 200, statusText: "OK", body: body)
            } catch {
                let body = "{\"status\":\"error\",\"message\":\"\(error.localizedDescription)\"}"
                return makeHttpResponse(statusCode: 500, statusText: "Internal Server Error", body: body)
            }

        case ("POST", "/disable"):
            do {
                try powerController.setClamshellAwake(false)
                let body = "{\"status\":\"ok\",\"action\":\"clamshell_awake_disabled\",\"clamshell_awake\":false}"
                return makeHttpResponse(statusCode: 200, statusText: "OK", body: body)
            } catch {
                let body = "{\"status\":\"error\",\"message\":\"\(error.localizedDescription)\"}"
                return makeHttpResponse(statusCode: 500, statusText: "Internal Server Error", body: body)
            }

        default:
            return makeHttpResponse(statusCode: 404, statusText: "Not Found", body: "{\"error\":\"not_found\",\"path\":\"\(path)\"}")
        }
    }

    private func makeHttpResponse(statusCode: Int, statusText: String, body: String) -> String {
        let bodyData = body.data(using: .utf8) ?? Data()
        let headers = [
            "HTTP/1.1 \(statusCode) \(statusText)",
            "Content-Type: application/json; charset=utf-8",
            "Content-Length: \(bodyData.count)",
            "Connection: close"
        ].joined(separator: "\r\n")

        return "\(headers)\r\n\r\n\(body)"
    }
}
