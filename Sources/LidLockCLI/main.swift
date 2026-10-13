import Foundation
import LidLockLib

func printUsage() {
    print("""
    LidLock CLI - Remote Control Interface for Hermes Agent & macOS

    Usage:
      lidlock status      - Show current battery, power state, and clamshell awake status
      lidlock sleep       - Disengage closed-lid awake mode and put MacBook to sleep
      lidlock continue    - Acknowledge 15% alert and keep running until emergency floor
      lidlock wake        - Engage closed-lid awake mode
      lidlock disable     - Disengage closed-lid awake mode without sleeping
      lidlock test        - Send a test alert to Hermes Agent WhatsApp gateway
      lidlock help        - Show this help message
    """)
}

let args = CommandLine.arguments
guard args.count >= 2 else {
    printUsage()
    exit(1)
}

let command = args[1].lowercased()
let port = PreferencesManager.shared.localControlPort
let baseURL = "http://127.0.0.1:\(port)"

func executeHttp(method: String, path: String) {
    guard let url = URL(string: "\(baseURL)\(path)") else {
        print("Error: Invalid URL \(baseURL)\(path)")
        exit(1)
    }

    var request = URLRequest(url: url)
    request.httpMethod = method
    request.timeoutInterval = 3.0

    let semaphore = DispatchSemaphore(value: 0)
    let task = URLSession.shared.dataTask(with: request) { data, response, error in
        if let error = error {
            print("Error connecting to LidLock server: \(error.localizedDescription)")
            print("Is LidLock.app running in the menu bar?")
            exit(1)
        }

        if let data = data, let text = String(data: data, encoding: .utf8) {
            print(text)
        }
        semaphore.signal()
    }
    task.resume()
    semaphore.wait()
}

switch command {
case "status":
    executeHttp(method: "GET", path: "/status")

case "sleep":
    print("Requesting MacBook sleep...")
    executeHttp(method: "POST", path: "/sleep")

case "continue":
    print("Acknowledging alert, continuing execution...")
    executeHttp(method: "POST", path: "/continue")

case "wake", "enable":
    print("Enabling closed-lid awake mode...")
    executeHttp(method: "POST", path: "/wake")

case "disable":
    print("Disabling closed-lid awake mode...")
    executeHttp(method: "POST", path: "/disable")

case "test":
    let client = HermesWebhookClient()
    let endpoint = PreferencesManager.shared.hermesWebhookURL
    print("Sending test alert to \(endpoint)...")
    let sema = DispatchSemaphore(value: 0)
    Task {
        do {
            let ok = try await client.sendTestPing(endpoint: endpoint)
            print(ok ? "SUCCESS: Test alert accepted by Hermes gateway!" : "FAILED: Gateway did not return 2xx")
        } catch {
            print("ERROR: \(error.localizedDescription)")
        }
        sema.signal()
    }
    sema.wait()

case "help", "--help", "-h":
    printUsage()

default:
    print("Unknown command: \(command)")
    printUsage()
    exit(1)
}
