import Foundation

public final class PreferencesManager: ObservableObject {
    public static let shared = PreferencesManager()

    private enum Keys {
        static let keepAwakeOnLaunch = "lidlock_keep_awake_on_launch"
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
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
