import SwiftUI
import LidLockLib
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    var coordinator: LidLockCoordinator?

    func applicationDidFinishLaunching(_ notification: Notification) {
        coordinator?.start()

        // Handle termination signals cleanly
        signal(SIGTERM) { _ in
            NotificationCenter.default.post(name: NSApplication.willTerminateNotification, object: nil)
            exit(0)
        }
        signal(SIGINT) { _ in
            NotificationCenter.default.post(name: NSApplication.willTerminateNotification, object: nil)
            exit(0)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        coordinator?.stop()
    }
}

@main
struct LidLockApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var coordinator: LidLockCoordinator

    init() {
        let power = SystemPowerController()
        let battery = IOKitBatteryMonitor()
        let coord = LidLockCoordinator(powerController: power, batteryMonitor: battery)
        _coordinator = StateObject(wrappedValue: coord)
        appDelegate.coordinator = coord
    }

    var body: some Scene {
        MenuBarExtra {
            AppView(coordinator: coordinator)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: coordinator.isAwakeActive ? "lock.laptopcomputer" : "laptopcomputer")
                if coordinator.isAwakeActive {
                    Text("\(coordinator.currentBatteryState.level)%")
                        .font(.caption2)
                }
            }
        }
        .menuBarExtraStyle(.window)
    }
}
