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
    func batteryStateDidChange(state: BatteryState)
}

public protocol BatteryMonitorProtocol: AnyObject {
    var currentState: BatteryState { get }
    var delegate: BatteryMonitorDelegate? { get set }

    func startMonitoring()
    func stopMonitoring()
}

public final class MockBatteryMonitor: BatteryMonitorProtocol {
    public private(set) var currentState: BatteryState
    public private(set) var isMonitoring: Bool = false
    public weak var delegate: BatteryMonitorDelegate?

    public init(initialState: BatteryState = BatteryState(level: 100, isCharging: true, isACPower: true)) {
        self.currentState = initialState
    }

    public func simulateStateChange(level: Int, isCharging: Bool, isACPower: Bool, timeRemaining: Int? = nil) {
        let newState = BatteryState(level: level, isCharging: isCharging, isACPower: isACPower, timeRemainingMinutes: timeRemaining)
        self.currentState = newState
        delegate?.batteryStateDidChange(state: newState)
    }

    public func startMonitoring() {
        isMonitoring = true
        delegate?.batteryStateDidChange(state: currentState)
    }

    public func stopMonitoring() {
        isMonitoring = false
    }
}

public final class IOKitBatteryMonitor: BatteryMonitorProtocol {
    private var runLoopSource: CFRunLoopSource?
    public weak var delegate: BatteryMonitorDelegate?
    public private(set) var currentState: BatteryState

    public init() {
        self.currentState = Self.readCurrentIOKitState()
    }

    public func startMonitoring() {
        self.currentState = Self.readCurrentIOKitState()
        delegate?.batteryStateDidChange(state: currentState)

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
            self.delegate?.batteryStateDidChange(state: newState)
        }
    }

    public static func readCurrentIOKitState() -> BatteryState {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sourcesArray = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() else {
            return BatteryState(level: 100, isCharging: true, isACPower: true)
        }

        return withExtendedLifetime(snapshot) {
            var highestPercent = 100
            var isCharging = false
            var isACPower = false
            var timeRemaining: Int? = nil

            let count = CFArrayGetCount(sourcesArray)
            for i in 0..<count {
                guard let rawPS = CFArrayGetValueAtIndex(sourcesArray, i) else { continue }
                let ps = Unmanaged<CFTypeRef>.fromOpaque(rawPS).takeUnretainedValue()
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
}
