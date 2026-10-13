import Foundation
import IOKit.ps

public struct BatteryState: Equatable, Sendable {
    public let level: Int
    public let isCharging: Bool
    public let isACPower: Bool
    public let timeRemainingMinutes: Int?

    public init(level: Int, isCharging: Bool, isACPower: Bool, timeRemainingMinutes: Int? = nil) {
        self.level = level
        self.isCharging = isCharging
        self.isACPower = isACPower
        self.timeRemainingMinutes = timeRemainingMinutes
    }
}

public protocol BatteryMonitorDelegate: AnyObject {
    func batteryDidReachThreshold(level: Int, state: BatteryState)
    func batteryDidReachEmergencyFloor(level: Int, state: BatteryState)
    func batteryStateDidChange(state: BatteryState)
}

public protocol BatteryMonitorProtocol: AnyObject {
    var currentState: BatteryState { get }
    var threshold: Double { get set }
    var emergencyFloor: Double { get set }
    var delegate: BatteryMonitorDelegate? { get set }
    var isAlertDispatched: Bool { get }
    var isEmergencyDispatched: Bool { get }

    func startMonitoring()
    func stopMonitoring()
}

public final class BatteryStateMachine {
    public var threshold: Double
    public var emergencyFloor: Double
    public private(set) var alertDispatched: Bool = false
    public private(set) var emergencyDispatched: Bool = false

    public weak var delegate: BatteryMonitorDelegate?

    public init(threshold: Double = 15.0, emergencyFloor: Double = 4.0) {
        self.threshold = threshold
        self.emergencyFloor = emergencyFloor
    }

    public func resetAlerts() {
        alertDispatched = false
        emergencyDispatched = false
    }

    public func processStateUpdate(_ state: BatteryState) {
        delegate?.batteryStateDidChange(state: state)

        // Rearming logic: once plugged into AC and level climbs back above threshold + 2%
        if state.isACPower || state.isCharging {
            if Double(state.level) > (threshold + 2.0) {
                alertDispatched = false
                emergencyDispatched = false
            }
            return
        }

        // On Battery / Discharging:
        if Double(state.level) <= emergencyFloor {
            if !emergencyDispatched {
                emergencyDispatched = true
                delegate?.batteryDidReachEmergencyFloor(level: state.level, state: state)
            }
        }

        if Double(state.level) <= threshold {
            if !alertDispatched {
                alertDispatched = true
                delegate?.batteryDidReachThreshold(level: state.level, state: state)
            }
        }
    }
}

public final class MockBatteryMonitor: BatteryMonitorProtocol {
    private let stateMachine: BatteryStateMachine
    public private(set) var currentState: BatteryState
    public private(set) var isMonitoring: Bool = false

    public weak var delegate: BatteryMonitorDelegate? {
        didSet {
            stateMachine.delegate = delegate
        }
    }

    public var threshold: Double {
        get { stateMachine.threshold }
        set { stateMachine.threshold = newValue }
    }

    public var emergencyFloor: Double {
        get { stateMachine.emergencyFloor }
        set { stateMachine.emergencyFloor = newValue }
    }

    public var isAlertDispatched: Bool {
        return stateMachine.alertDispatched
    }

    public var isEmergencyDispatched: Bool {
        return stateMachine.emergencyDispatched
    }

    public init(initialState: BatteryState = BatteryState(level: 100, isCharging: true, isACPower: true),
                threshold: Double = 15.0,
                emergencyFloor: Double = 4.0) {
        self.currentState = initialState
        self.stateMachine = BatteryStateMachine(threshold: threshold, emergencyFloor: emergencyFloor)
    }

    public func simulateStateChange(level: Int, isCharging: Bool, isACPower: Bool, timeRemaining: Int? = nil) {
        let newState = BatteryState(level: level, isCharging: isCharging, isACPower: isACPower, timeRemainingMinutes: timeRemaining)
        self.currentState = newState
        stateMachine.processStateUpdate(newState)
    }

    public func startMonitoring() {
        isMonitoring = true
        stateMachine.processStateUpdate(currentState)
    }

    public func stopMonitoring() {
        isMonitoring = false
    }
}

public final class IOKitBatteryMonitor: BatteryMonitorProtocol {
    private let stateMachine: BatteryStateMachine
    private var runLoopSource: CFRunLoopSource?
    public weak var delegate: BatteryMonitorDelegate? {
        didSet {
            stateMachine.delegate = delegate
        }
    }

    public var threshold: Double {
        get { stateMachine.threshold }
        set { stateMachine.threshold = newValue }
    }

    public var emergencyFloor: Double {
        get { stateMachine.emergencyFloor }
        set { stateMachine.emergencyFloor = newValue }
    }

    public var isAlertDispatched: Bool {
        return stateMachine.alertDispatched
    }

    public var isEmergencyDispatched: Bool {
        return stateMachine.emergencyDispatched
    }

    public private(set) var currentState: BatteryState

    public init(threshold: Double = 15.0, emergencyFloor: Double = 4.0) {
        self.stateMachine = BatteryStateMachine(threshold: threshold, emergencyFloor: emergencyFloor)
        self.currentState = Self.readCurrentIOKitState()
    }

    public func startMonitoring() {
        self.currentState = Self.readCurrentIOKitState()
        stateMachine.delegate = delegate
        stateMachine.processStateUpdate(currentState)

        guard runLoopSource == nil else { return }

        let context = Unmanaged.passUnretained(self).toOpaque()
        let source = IOPSNotificationCreateRunLoopSource({ info in
            guard let info = info else { return }
            let monitor = Unmanaged<IOKitBatteryMonitor>.fromOpaque(info).takeUnretainedValue()
            monitor.handlePowerSourceChange()
        }, context).takeRetainedValue()

        self.runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
    }

    public func stopMonitoring() {
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .defaultMode)
            self.runLoopSource = nil
        }
    }

    private func handlePowerSourceChange() {
        let newState = Self.readCurrentIOKitState()
        self.currentState = newState
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.stateMachine.processStateUpdate(newState)
        }
    }

    public static func readCurrentIOKitState() -> BatteryState {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef] else {
            return BatteryState(level: 100, isCharging: true, isACPower: true)
        }

        var highestPercent = 100
        var isCharging = false
        var isACPower = false
        var timeRemaining: Int? = nil

        for ps in sources {
            guard let desc = IOPSGetPowerSourceDescription(snapshot, ps)?.takeUnretainedValue() as? [String: Any] else {
                continue
            }

            if let curCap = desc[kIOPSCurrentCapacityKey] as? Int,
               let maxCap = desc[kIOPSMaxCapacityKey] as? Int, maxCap > 0 {
                highestPercent = Int((Double(curCap) / Double(maxCap)) * 100.0)
            }

            if let charging = desc[kIOPSIsChargingKey] as? Bool {
                isCharging = charging
            }

            if let powerSourceState = desc[kIOPSPowerSourceStateKey] as? String {
                isACPower = (powerSourceState == kIOPSACPowerValue)
            }

            if let time = desc[kIOPSTimeToEmptyKey] as? Int, time > 0 {
                timeRemaining = time
            }
        }

        return BatteryState(
            level: highestPercent,
            isCharging: isCharging,
            isACPower: isACPower,
            timeRemainingMinutes: timeRemaining
        )
    }
}
