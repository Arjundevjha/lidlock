import Foundation
import ServiceManagement

public protocol LaunchAtLoginManaging: AnyObject {
    var isEnabled: Bool { get }
    func setEnabled(_ enabled: Bool) throws
}

public final class SystemLaunchAtLoginManager: LaunchAtLoginManaging {
    public static let shared = SystemLaunchAtLoginManager()

    public init() {}

    public var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    public func setEnabled(_ enabled: Bool) throws {
        if enabled {
            if SMAppService.mainApp.status != .enabled {
                try SMAppService.mainApp.register()
            }
        } else {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            }
        }
    }
}

public final class MockLaunchAtLoginManager: LaunchAtLoginManaging {
    public var isEnabled: Bool
    public var shouldThrowError: Error?

    public init(isEnabled: Bool = false) {
        self.isEnabled = isEnabled
    }

    public func setEnabled(_ enabled: Bool) throws {
        if let error = shouldThrowError {
            throw error
        }
        self.isEnabled = enabled
    }
}
