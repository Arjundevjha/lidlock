import Foundation
import IOKit.pwr_mgt

public enum PowerControllerError: LocalizedError, Equatable {
    case helperNotInstalled(path: String)
    case helperExecutionFailed(code: Int32, message: String)
    case permissionSetupFailed(message: String)
    case userCancelled

    public var errorDescription: String? {
        switch self {
        case .helperNotInstalled(let path):
            return "Privileged helper is not installed at \(path)."
        case .helperExecutionFailed(let code, let message):
            return "Helper failed with exit code \(code): \(message)"
        case .permissionSetupFailed(let message):
            return "Could not configure sleep permissions: \(message)"
        case .userCancelled:
            return "Administrator permission prompt was cancelled."
        }
    }
}

public protocol PowerControllerProtocol: AnyObject {
    var isClamshellAwake: Bool { get }
    var hasSleepPermission: Bool { get }
    func setClamshellAwake(_ awake: Bool) throws
    func setupSleepPermission() throws
}

public final class MockPowerController: PowerControllerProtocol {
    public private(set) var isClamshellAwake: Bool
    public var hasSleepPermission: Bool
    public var setClamshellCalls: [Bool] = []
    public var onSetClamshellAwake: ((Bool) -> Void)?
    public var shouldThrowError: PowerControllerError?
    public var setupPermissionError: PowerControllerError?
    public var setupPermissionCallCount: Int = 0

    public init(initialAwake: Bool = false, hasSleepPermission: Bool = true) {
        self.isClamshellAwake = initialAwake
        self.hasSleepPermission = hasSleepPermission
    }

    public func setClamshellAwake(_ awake: Bool) throws {
        if let error = shouldThrowError {
            throw error
        }
        self.isClamshellAwake = awake
        self.setClamshellCalls.append(awake)
        onSetClamshellAwake?(awake)
    }

    public func setupSleepPermission() throws {
        setupPermissionCallCount += 1
        if let error = setupPermissionError {
            throw error
        }
        hasSleepPermission = true
    }
}

public final class SystemPowerController: PowerControllerProtocol {
    public static let helperScriptContent = """
    #!/bin/bash
    set -e

    CMD="${1:-status}"

    case "$CMD" in
      enable)
        if [ "$(id -u)" -eq 0 ]; then
          /usr/bin/pmset -a disablesleep 1
        else
          sudo /usr/bin/pmset -a disablesleep 1
        fi
        echo "OK: disablesleep set to 1"
        ;;
      disable)
        if [ "$(id -u)" -eq 0 ]; then
          /usr/bin/pmset -a disablesleep 0
        else
          sudo /usr/bin/pmset -a disablesleep 0
        fi
        echo "OK: disablesleep set to 0"
        ;;
      status)
        /usr/bin/pmset -g | grep -E "disablesleep|SleepDisabled" || echo "disablesleep 0"
        ;;
      *)
        echo "Usage: lidlock-helper <enable|disable|status>" >&2
        exit 1
        ;;
    esac
    """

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
        let contentsHelper = Bundle.main.bundleURL
            .appendingPathComponent("Contents/Helpers/lidlock-helper").path
        if FileManager.default.isExecutableFile(atPath: contentsHelper) {
            return contentsHelper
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

    public var hasSleepPermission: Bool {
        guard isHelperInstalled() else { return false }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/sudo")
        process.arguments = ["-n", "/usr/bin/pmset", "-g"]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return false }
        process.waitUntilExit()
        return process.terminationStatus == 0
    }

    public func setupSleepPermission() throws {
        let setupScript = """
        #!/bin/bash
        set -e

        mkdir -p /usr/local/bin
        cat << 'HELPER_EOF' > /usr/local/bin/lidlock-helper
        \(Self.helperScriptContent)
        HELPER_EOF
        chown root:wheel /usr/local/bin/lidlock-helper
        chmod 755 /usr/local/bin/lidlock-helper

        TMP_SUDOERS="$(mktemp)"
        cat << 'SUDO_EOF' > "$TMP_SUDOERS"
        # LidLock permissions for clamshell sleep toggle
        ALL ALL=(ALL) NOPASSWD: /usr/bin/pmset -a disablesleep 0, /usr/bin/pmset -a disablesleep 1, /usr/bin/pmset -g
        SUDO_EOF
        chown root:wheel "$TMP_SUDOERS"
        chmod 0440 "$TMP_SUDOERS"
        /usr/sbin/visudo -cf "$TMP_SUDOERS" >/dev/null
        mv "$TMP_SUDOERS" /etc/sudoers.d/lidlock
        """

        let tmpURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("lidlock-setup-\(UUID().uuidString).sh")
        try setupScript.write(to: tmpURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: tmpURL.path)
        defer { try? FileManager.default.removeItem(at: tmpURL) }

        let escapedPath = tmpURL.path.replacingOccurrences(of: "'", with: "'\\''")
        let appleScriptSource = "do shell script \"/bin/bash '\(escapedPath)'\" with administrator privileges"

        guard let script = NSAppleScript(source: appleScriptSource) else {
            throw PowerControllerError.permissionSetupFailed(message: "Failed to initialize administrator prompt.")
        }

        var errorInfo: NSDictionary?
        script.executeAndReturnError(&errorInfo)
        if let errorInfo = errorInfo {
            if let errorNumber = errorInfo[NSAppleScript.errorNumber] as? Int, errorNumber == -128 {
                throw PowerControllerError.userCancelled
            }
            let message = (errorInfo[NSAppleScript.errorMessage] as? String) ?? "Unknown authorization error"
            throw PowerControllerError.permissionSetupFailed(message: message)
        }

        guard hasSleepPermission else {
            throw PowerControllerError.permissionSetupFailed(
                message: "Helper or sudoers rule verification failed after setup."
            )
        }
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
