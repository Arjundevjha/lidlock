import Foundation

print("========================================")
print("     LidLock Test Suite Runner          ")
print("========================================")

runBatteryThresholdTests()
runLocalControlServerTests()

let semaphore = DispatchSemaphore(value: 0)
Task {
    await runHermesWebhookTests()
    await runLidLockCoordinatorTests()
    semaphore.signal()
}
semaphore.wait()

let runner = TestRunner.shared
print("\n========================================")
print("Test Results:")
print("  Passed: \(runner.passedCount) assertions")
print("  Failed: \(runner.failures.count)")
print("========================================")

if runner.failures.isEmpty {
    print("✅ ALL TESTS PASSED SUCCESSFULLY!")
    exit(0)
} else {
    print("❌ SOME TESTS FAILED:")
    for f in runner.failures {
        print("  - \(f)")
    }
    exit(1)
}
