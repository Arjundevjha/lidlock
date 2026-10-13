import Foundation

public final class TestRunner {
    public static let shared = TestRunner()

    public private(set) var passedCount = 0
    public private(set) var failures: [String] = []

    public func recordPass() {
        passedCount += 1
    }

    public func recordFailure(_ message: String) {
        failures.append(message)
    }

    public func reset() {
        passedCount = 0
        failures.removeAll()
    }
}

public func assertTrue(_ condition: Bool, _ message: String = "", file: StaticString = #file, line: UInt = #line) {
    if !condition {
        print("❌ FAIL [\(URL(fileURLWithPath: "\(file)").lastPathComponent):\(line)]: Expected true, got false. \(message)")
        TestRunner.shared.recordFailure("[\(URL(fileURLWithPath: "\(file)").lastPathComponent):\(line)]: \(message)")
    } else {
        TestRunner.shared.recordPass()
    }
}

public func assertFalse(_ condition: Bool, _ message: String = "", file: StaticString = #file, line: UInt = #line) {
    assertTrue(!condition, message, file: file, line: line)
}

public func assertEqual<T: Equatable>(_ a: T, _ b: T, _ message: String = "", file: StaticString = #file, line: UInt = #line) {
    if a != b {
        print("❌ FAIL [\(URL(fileURLWithPath: "\(file)").lastPathComponent):\(line)]: Expected \(b), got \(a). \(message)")
        TestRunner.shared.recordFailure("[\(URL(fileURLWithPath: "\(file)").lastPathComponent):\(line)]: Expected \(b), got \(a). \(message)")
    } else {
        TestRunner.shared.recordPass()
    }
}

public func assertNotNil<T>(_ a: T?, _ message: String = "", file: StaticString = #file, line: UInt = #line) {
    if a == nil {
        print("❌ FAIL [\(URL(fileURLWithPath: "\(file)").lastPathComponent):\(line)]: Expected non-nil value. \(message)")
        TestRunner.shared.recordFailure("[\(URL(fileURLWithPath: "\(file)").lastPathComponent):\(line)]: Nil value. \(message)")
    } else {
        TestRunner.shared.recordPass()
    }
}

public func fail(_ message: String, file: StaticString = #file, line: UInt = #line) {
    print("❌ FAIL [\(URL(fileURLWithPath: "\(file)").lastPathComponent):\(line)]: \(message)")
    TestRunner.shared.recordFailure("[\(URL(fileURLWithPath: "\(file)").lastPathComponent):\(line)]: \(message)")
}
