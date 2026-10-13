import Foundation

public final class PreferencesManager: ObservableObject {
    public static let shared = PreferencesManager()

    private enum Keys {
        static let alertThreshold = "lidlock_alert_threshold"
        static let emergencyFloor = "lidlock_emergency_floor"
        static let hermesWebhookURL = "lidlock_hermes_webhook_url"
        static let localControlPort = "lidlock_local_control_port"
        static let keepAwakeOnLaunch = "lidlock_keep_awake_on_launch"
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public var alertThreshold: Double {
        get {
            let val = defaults.double(forKey: Keys.alertThreshold)
            return val > 0 ? val : 15.0
        }
        set {
            defaults.set(newValue, forKey: Keys.alertThreshold)
        }
    }

    public var emergencyFloor: Double {
        get {
            let val = defaults.double(forKey: Keys.emergencyFloor)
            return val > 0 ? val : 4.0
        }
        set {
            defaults.set(newValue, forKey: Keys.emergencyFloor)
        }
    }

    public var hermesWebhookURL: String {
        get {
            let val = defaults.string(forKey: Keys.hermesWebhookURL)
            return (val != nil && !val!.isEmpty) ? val! : "http://127.0.0.1:8080/webhook"
        }
        set {
            defaults.set(newValue, forKey: Keys.hermesWebhookURL)
        }
    }

    public var localControlPort: UInt16 {
        get {
            let val = defaults.integer(forKey: Keys.localControlPort)
            return val > 0 && val <= 65535 ? UInt16(val) : 52488
        }
        set {
            defaults.set(Int(newValue), forKey: Keys.localControlPort)
        }
    }

    public var keepAwakeOnLaunch: Bool {
        get {
            return defaults.bool(forKey: Keys.keepAwakeOnLaunch)
        }
        set {
            defaults.set(newValue, forKey: Keys.keepAwakeOnLaunch)
        }
    }
}
