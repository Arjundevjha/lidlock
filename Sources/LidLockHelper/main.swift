import Foundation
import Darwin

// Ensure effective UID is set to 0 if running with setuid root
if geteuid() == 0 {
    setuid(0)
}

let args = CommandLine.arguments
guard args.count >= 2 else {
    FileHandle.standardError.write("Usage: lidlock-helper <enable|disable|status>\n".data(using: .utf8)!)
    exit(1)
}

let command = args[1].lowercased()

switch command {
case "enable":
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
    process.arguments = ["-a", "disablesleep", "1"]
    do {
        try process.run()
        process.waitUntilExit()
        if process.terminationStatus == 0 {
            print("OK: disablesleep set to 1")
            exit(0)
        } else {
            FileHandle.standardError.write("Error: pmset exited with code \(process.terminationStatus)\n".data(using: .utf8)!)
            exit(process.terminationStatus)
        }
    } catch {
        FileHandle.standardError.write("Failed to run pmset: \(error.localizedDescription)\n".data(using: .utf8)!)
        exit(1)
    }

case "disable":
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
    process.arguments = ["-a", "disablesleep", "0"]
    do {
        try process.run()
        process.waitUntilExit()
        if process.terminationStatus == 0 {
            print("OK: disablesleep set to 0")
            exit(0)
        } else {
            FileHandle.standardError.write("Error: pmset exited with code \(process.terminationStatus)\n".data(using: .utf8)!)
            exit(process.terminationStatus)
        }
    } catch {
        FileHandle.standardError.write("Failed to run pmset: \(error.localizedDescription)\n".data(using: .utf8)!)
        exit(1)
    }

case "status":
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
    process.arguments = ["-g"]
    let pipe = Pipe()
    process.standardOutput = pipe
    do {
        try process.run()
        process.waitUntilExit()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        if let out = String(data: data, encoding: .utf8) {
            for line in out.components(separatedBy: .newlines) {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.hasPrefix("SleepDisabled") || trimmed.hasPrefix("disablesleep") {
                    print(trimmed)
                    exit(0)
                }
            }
        }
        print("disablesleep 0")
        exit(0)
    } catch {
        FileHandle.standardError.write("Failed to check status: \(error.localizedDescription)\n".data(using: .utf8)!)
        exit(1)
    }

default:
    FileHandle.standardError.write("Invalid command: \(command). Valid options: enable, disable, status\n".data(using: .utf8)!)
    exit(1)
}
