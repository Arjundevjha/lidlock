import Foundation

public final class LidLockCoordinator: BatteryMonitorDelegate, ObservableObject {
    public let powerController: PowerControllerProtocol
    public let batteryMonitor: BatteryMonitorProtocol
    public let webhookClient: HermesWebhookClient
    public let controlServer: LocalControlServer
    public let preferences: PreferencesManager

    @Published public private(set) var isAwakeActive: Bool = false
    @Published public private(set) var currentBatteryState: BatteryState
    @Published public private(set) var lastAlertMessage: String?
    @Published public private(set) var lastAlertTime: Date?
    @Published public private(set) var lastAlertSuccess: Bool = false
    @Published public private(set) var helperInstalled: Bool = false

    public init(powerController: PowerControllerProtocol,
                batteryMonitor: BatteryMonitorProtocol,
                webhookClient: HermesWebhookClient = HermesWebhookClient(),
                preferences: PreferencesManager = PreferencesManager.shared) {
        self.powerController = powerController
        self.batteryMonitor = batteryMonitor
        self.webhookClient = webhookClient
        self.preferences = preferences
        self.currentBatteryState = batteryMonitor.currentState
        self.isAwakeActive = powerController.isClamshellAwake

        self.controlServer = LocalControlServer(
            port: preferences.localControlPort,
            powerController: powerController,
            batteryMonitor: batteryMonitor
        )

        batteryMonitor.delegate = self
        setupControlServerHandlers()
    }

    public func start() {
        batteryMonitor.threshold = preferences.alertThreshold
        batteryMonitor.emergencyFloor = preferences.emergencyFloor
        batteryMonitor.startMonitoring()

        if let sysPower = powerController as? SystemPowerController {
            self.helperInstalled = sysPower.isHelperInstalled()
        } else {
            self.helperInstalled = true
        }

        do {
            try controlServer.start()
        } catch {
            print("[LidLockCoordinator] Failed to start control server: \(error)")
        }

        if preferences.keepAwakeOnLaunch {
            try? setKeepAwake(true)
        }
    }

    public func stop() {
        batteryMonitor.stopMonitoring()
        controlServer.stop()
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

    public func sendTestAlert() async -> (success: Bool, message: String) {
        do {
            let ok = try await webhookClient.sendTestPing(endpoint: preferences.hermesWebhookURL)
            await MainActor.run {
                self.lastAlertSuccess = ok
                self.lastAlertTime = Date()
                self.lastAlertMessage = "Test alert delivered successfully to Hermes gateway."
            }
            return (ok, "Test alert delivered successfully.")
        } catch {
            await MainActor.run {
                self.lastAlertSuccess = false
                self.lastAlertTime = Date()
                self.lastAlertMessage = error.localizedDescription
            }
            return (false, error.localizedDescription)
        }
    }

    private func setupControlServerHandlers() {
        controlServer.onSleepRequested = { [weak self] in
            DispatchQueue.main.async {
                self?.isAwakeActive = false
            }
        }
        controlServer.onWakeRequested = { [weak self] in
            DispatchQueue.main.async {
                self?.isAwakeActive = true
            }
        }
        controlServer.onContinueRequested = {
            print("[LidLockCoordinator] User chose to continue via Hermes Agent.")
        }
    }

    // MARK: - BatteryMonitorDelegate

    public func batteryDidReachThreshold(level: Int, state: BatteryState) {
        print("[LidLockCoordinator] Battery reached threshold: \(level)%")

        let prompt = "⚠️ MacBook battery reached \(level)%. Closed-lid mode is currently active. Reply 'sleep' to sleep or 'continue' to keep running."
        let payload = HermesAlertPayload(
            event: "battery_threshold_reached",
            device: "macbook",
            batteryLevel: level,
            isCharging: state.isCharging,
            clamshellActive: isAwakeActive,
            prompt: prompt
        )

        Task {
            do {
                let (_, body) = try await webhookClient.sendAlert(endpoint: preferences.hermesWebhookURL, payload: payload)
                await MainActor.run {
                    self.lastAlertSuccess = true
                    self.lastAlertTime = Date()
                    self.lastAlertMessage = "Dispatched 15% alert to Hermes: \(body)"
                }
            } catch {
                await MainActor.run {
                    self.lastAlertSuccess = false
                    self.lastAlertTime = Date()
                    self.lastAlertMessage = "Failed to dispatch alert: \(error.localizedDescription)"
                }
            }
        }
    }

    public func batteryDidReachEmergencyFloor(level: Int, state: BatteryState) {
        print("[LidLockCoordinator] Battery reached emergency floor: \(level)%! Forcing normal sleep.")

        let prompt = "🚨 Emergency battery floor reached (\(level)%). Re-enabling normal sleep immediately to protect hardware."
        let payload = HermesAlertPayload(
            event: "emergency_sleep_forced",
            device: "macbook",
            batteryLevel: level,
            isCharging: state.isCharging,
            clamshellActive: false,
            prompt: prompt
        )

        Task {
            _ = try? await webhookClient.sendAlert(endpoint: preferences.hermesWebhookURL, payload: payload)
        }

        // Force disable clamshell awake mode
        try? powerController.setClamshellAwake(false)
        DispatchQueue.main.async {
            self.isAwakeActive = false
        }
    }

    public func batteryStateDidChange(state: BatteryState) {
        DispatchQueue.main.async {
            self.currentBatteryState = state
        }
    }
}
