import Foundation
import IOKit.pwr_mgt

public enum PowerControllerError: LocalizedError, Equatable {
    case helperNotInstalled(path: String)
    case helperExecutionFailed(code: Int32, message: String)

    public var errorDescription: String? {
        switch self {
        case .helperNotInstalled(let path):
            return "Privileged helper is not installed at \(path)."
        case .helperExecutionFailed(let code, let message):
            return "Helper failed with exit code \(code): \(message)"
        }
    }
}

public protocol PowerControllerProtocol: AnyObject {
    var isClamshellAwake: Bool { get }
    func setClamshellAwake(_ awake: Bool) throws
}

public final class MockPowerController: PowerControllerProtocol {
    public private(set) var isClamshellAwake: Bool
    public var setClamshellCalls: [Bool] = []
    public var onSetClamshellAwake: ((Bool) -> Void)?
    public var shouldThrowError: PowerControllerError?

    public init(initialAwake: Bool = false) {
        self.isClamshellAwake = initialAwake
    }

    public func setClamshellAwake(_ awake: Bool) throws {
        if let error = shouldThrowError {
            throw error
        }
        self.isClamshellAwake = awake
        self.setClamshellCalls.append(awake)
        onSetClamshellAwake?(awake)
    }
}

public final class SystemPowerController: PowerControllerProtocol {
    public static let defaultHelperPaths = [
        "/usr/local/bin/lidlock-helper",
        "/Library/PrivilegedHelperTools/com.lidlock.helper"
    ]

    private let helperOverridePath: String?
    private(set) public var isClamshellAwake: Bool = false
    private var activeAssertions: [String: IOPMAssertionID] = [:]

    public init(helperPath: String? = nil) {
        self.helperOverridePath = helperPath
        self.isClamshellAwake = self.readCurrentAwakeState()
        if self.isClamshellAwake {
            acquireSleepAssertions()
        }
    }

    deinit {
        releaseSleepAssertions()
    }

    public func resolvedHelperPath() -> String? {
        if let override = helperOverridePath, FileManager.default.fileExists(atPath: override) {
            return override
        }
        if let bundleHelper = Bundle.main.path(forResource: "lidlock-helper", ofType: nil) {
            return bundleHelper
        }
        for path in Self.defaultHelperPaths {
            if FileManager.default.isExecutableFile(atPath: path) {
                return path
            }
        }
        return nil
    }

    public func isHelperInstalled() -> Bool {
        return resolvedHelperPath() != nil
    }

    public func setClamshellAwake(_ awake: Bool) throws {
        guard let helper = resolvedHelperPath() else {
            throw PowerControllerError.helperNotInstalled(path: helperOverridePath ?? Self.defaultHelperPaths[0])
        }

        let arg = awake ? "enable" : "disable"
        let process = Process()
        process.executableURL = URL(fileURLWithPath: helper)
        process.arguments = [arg]

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            throw PowerControllerError.helperExecutionFailed(code: -1, message: error.localizedDescription)
        }

        let outputData = pipe.fileHandleForReading.readDataToEndOfFile()
        let output = String(data: outputData, encoding: .utf8) ?? ""

        guard process.terminationStatus == 0 else {
            throw PowerControllerError.helperExecutionFailed(code: process.terminationStatus, message: output)
        }

        if awake {
            acquireSleepAssertions()
        } else {
            releaseSleepAssertions()
        }

        self.isClamshellAwake = awake
    }

    private func acquireSleepAssertions() {
        let reason = "LidLock Never Sleep Mode" as CFString
        let types = [
            kIOPMAssertionTypePreventUserIdleSystemSleep,
            kIOPMAssertionTypePreventUserIdleDisplaySleep
        ]
        for assertionType in types where activeAssertions[assertionType] == nil {
            var assertionID: IOPMAssertionID = 0
            let status = IOPMAssertionCreateWithName(
                assertionType as CFString,
                IOPMAssertionLevel(kIOPMAssertionLevelOn),
                reason,
                &assertionID
            )
            if status == kIOReturnSuccess {
                activeAssertions[assertionType] = assertionID
            }
        }
    }

    private func releaseSleepAssertions() {
        for assertionID in activeAssertions.values {
            IOPMAssertionRelease(assertionID)
        }
        activeAssertions.removeAll()
    }

    private func readCurrentAwakeState() -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        process.arguments = ["-g"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe

        guard (try? process.run()) != nil else { return false }
        process.waitUntilExit()

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        guard let output = String(data: data, encoding: .utf8) else { return false }

        for line in output.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("SleepDisabled") || trimmed.hasPrefix("disablesleep") {
                return trimmed.contains("1")
            }
        }
        return false
    }
}
