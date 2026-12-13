import Foundation

public final class LidLockCoordinator: BatteryMonitorDelegate, ObservableObject {
    public let powerController: PowerControllerProtocol
    public let batteryMonitor: BatteryMonitorProtocol
    public let preferences: PreferencesManager

    @Published public private(set) var isAwakeActive: Bool = false
    @Published public private(set) var currentBatteryState: BatteryState
    @Published public private(set) var hasSleepPermission: Bool = false

    public var helperInstalled: Bool { hasSleepPermission }

    public init(powerController: PowerControllerProtocol,
                batteryMonitor: BatteryMonitorProtocol,
                preferences: PreferencesManager = PreferencesManager.shared) {
        self.powerController = powerController
        self.batteryMonitor = batteryMonitor
        self.preferences = preferences
        self.currentBatteryState = batteryMonitor.currentState
        self.isAwakeActive = powerController.isClamshellAwake

        batteryMonitor.delegate = self
    }

    public func start() {
        batteryMonitor.startMonitoring()
        refreshPermissionStatus()

        if preferences.keepAwakeOnLaunch && hasSleepPermission {
            try? setKeepAwake(true)
        }
    }

    public func refreshPermissionStatus() {
        self.hasSleepPermission = powerController.hasSleepPermission
    }

    public func grantSleepPermission() throws {
        try powerController.setupSleepPermission()
        self.hasSleepPermission = powerController.hasSleepPermission
    }

    public func stop() {
        batteryMonitor.stopMonitoring()
        // Always restore normal sleep on quit
        if isAwakeActive {
            try? powerController.setClamshellAwake(false)
            isAwakeActive = false
        }
    }

    public func setKeepAwake(_ active: Bool) throws {
        try powerController.setClamshellAwake(active)
        self.isAwakeActive = active
    }

    public func toggleKeepAwake() throws {
        try setKeepAwake(!isAwakeActive)
    }

    // MARK: - BatteryMonitorDelegate

    public func batteryStateDidChange(state: BatteryState) {
        if Thread.isMainThread {
            self.currentBatteryState = state
        } else {
            DispatchQueue.main.async {
                self.currentBatteryState = state
            }
        }
    }
}
