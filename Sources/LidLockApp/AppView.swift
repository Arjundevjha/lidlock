import SwiftUI
import LidLockLib

public struct AppView: View {
    @ObservedObject var coordinator: LidLockCoordinator
    @ObservedObject var preferences: PreferencesManager = PreferencesManager.shared

    @State private var showingSettings: Bool = false
    @State private var webhookURLInput: String = ""
    @State private var testAlertInProgress: Bool = false
    @State private var testAlertResultText: String?
    @State private var showingHelperAlert: Bool = false

    public init(coordinator: LidLockCoordinator) {
        self.coordinator = coordinator
        self._webhookURLInput = State(initialValue: PreferencesManager.shared.hermesWebhookURL)
    }

    public var body: some View {
        VStack(spacing: 12) {
            headerView
            Divider()
            toggleSection
            batterySection
            hermesGatewaySection

            if showingSettings {
                Divider()
                settingsSection
            }

            Divider()
            footerSection
        }
        .padding(14)
        .frame(width: 320)
        .onAppear {
            webhookURLInput = preferences.hermesWebhookURL
        }
    }

    // MARK: - Header
    private var headerView: some View {
        HStack {
            Image(systemName: coordinator.isAwakeActive ? "lock.laptopcomputer" : "laptopcomputer")
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(coordinator.isAwakeActive ? .green : .secondary)

            VStack(alignment: .leading, spacing: 1) {
                Text("LidLock")
                    .font(.headline)
                    .fontWeight(.bold)
                Text(coordinator.isAwakeActive ? "Closed-Lid Awake Mode ACTIVE" : "Normal Sleep Mode")
                    .font(.caption)
                    .foregroundColor(coordinator.isAwakeActive ? .green : .secondary)
            }

            Spacer()

            Button(action: { showingSettings.toggle() }) {
                Image(systemName: "gearshape")
                    .foregroundColor(showingSettings ? .accentColor : .primary)
            }
            .buttonStyle(.plain)
            .help("Settings & Thresholds")
        }
    }

    // MARK: - Main Toggle
    private var toggleSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle(isOn: Binding(
                get: { coordinator.isAwakeActive },
                set: { newValue in
                    do {
                        try coordinator.setKeepAwake(newValue)
                    } catch {
                        showingHelperAlert = true
                    }
                }
            )) {
                VStack(alignment: .leading) {
                    Text("Keep Awake with Lid Closed")
                        .font(.system(size: 13, weight: .semibold))
                    Text("Prevents sleep when clamshell is shut")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
            .toggleStyle(.switch)
            .alert(isPresented: $showingHelperAlert) {
                Alert(
                    title: Text("Helper Tool Required"),
                    message: Text("LidLock needs root privileges on this Mac to toggle system sleep. Please install the helper using the terminal guide in HOW_TO_USE.md."),
                    dismissButton: .default(Text("OK"))
                )
            }
        }
        .padding(10)
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(8)
    }

    // MARK: - Battery Section
    private var batterySection: some View {
        let state = coordinator.currentBatteryState
        let isLow = Double(state.level) <= preferences.alertThreshold

        return HStack(spacing: 10) {
            Image(systemName: batteryIconName(for: state))
                .font(.system(size: 20))
                .foregroundColor(isLow ? .red : (state.isCharging ? .green : .primary))

            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("Battery: \(state.level)%")
                        .font(.system(size: 13, weight: .medium))
                    Spacer()
                    Text(state.isACPower ? "Power Adapter (AC)" : "Battery Power")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Color.secondary.opacity(0.2))
                            .frame(height: 6)

                        RoundedRectangle(cornerRadius: 3)
                            .fill(isLow ? Color.red : (state.isCharging ? Color.green : Color.accentColor))
                            .frame(width: geo.size.width * CGFloat(max(0, min(100, state.level))) / 100.0, height: 6)
                    }
                }
                .frame(height: 6)
            }
        }
        .padding(8)
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(8)
    }

    // MARK: - Hermes Gateway Section
    private var hermesGatewaySection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: "message.badge.filled.fill")
                    .foregroundColor(.blue)
                Text("Hermes WhatsApp Gateway")
                    .font(.caption)
                    .fontWeight(.semibold)
                Spacer()
                if testAlertInProgress {
                    ProgressView()
                        .scaleEffect(0.6)
                }
            }

            if let result = testAlertResultText {
                Text(result)
                    .font(.caption2)
                    .foregroundColor(result.contains("SUCCESS") ? .green : .red)
                    .lineLimit(2)
            }

            HStack {
                Text("Triggers WhatsApp alert at \(Int(preferences.alertThreshold))%")
                    .font(.caption2)
                    .foregroundColor(.secondary)

                Spacer()

                Button("Test Alert") {
                    testAlertInProgress = true
                    testAlertResultText = nil
                    Task {
                        let (ok, msg) = await coordinator.sendTestAlert()
                        testAlertInProgress = false
                        testAlertResultText = ok ? "SUCCESS: Alert received!" : "ERROR: \(msg)"
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(8)
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(8)
    }

    // MARK: - Settings Section
    private var settingsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Preferences")
                .font(.caption)
                .fontWeight(.bold)

            VStack(alignment: .leading, spacing: 4) {
                Text("Low Battery Alert Threshold: \(Int(preferences.alertThreshold))%")
                    .font(.caption2)
                Slider(value: Binding(
                    get: { preferences.alertThreshold },
                    set: { preferences.alertThreshold = $0 }
                ), in: 5...30, step: 1)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Emergency Safety Sleep Floor: \(Int(preferences.emergencyFloor))%")
                    .font(.caption2)
                Slider(value: Binding(
                    get: { preferences.emergencyFloor },
                    set: { preferences.emergencyFloor = $0 }
                ), in: 2...10, step: 1)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("Hermes Webhook URL:")
                    .font(.caption2)
                TextField("http://127.0.0.1:8080/webhook", text: $webhookURLInput)
                    .textFieldStyle(.roundedBorder)
                    .font(.caption)
                    .onSubmit {
                        preferences.hermesWebhookURL = webhookURLInput
                    }
            }

            Toggle("Keep Awake on App Launch", isOn: Binding(
                get: { preferences.keepAwakeOnLaunch },
                set: { preferences.keepAwakeOnLaunch = $0 }
            ))
            .font(.caption2)
        }
        .padding(8)
        .background(Color(NSColor.controlBackgroundColor).opacity(0.6))
        .cornerRadius(8)
    }

    // MARK: - Footer
    private var footerSection: some View {
        HStack {
            Text("Port: \(preferences.localControlPort)")
                .font(.caption2)
                .foregroundColor(.secondary)

            Spacer()

            Button("Quit LidLock") {
                coordinator.stop()
                NSApplication.shared.terminate(nil)
            }
            .buttonStyle(.plain)
            .font(.caption)
            .foregroundColor(.secondary)
        }
    }

    private func batteryIconName(for state: BatteryState) -> String {
        if state.isCharging {
            return "battery.100.bolt"
        }
        switch state.level {
        case 75...100: return "battery.100"
        case 50..<75: return "battery.75"
        case 25..<50: return "battery.50"
        case 10..<25: return "battery.25"
        default: return "battery.0"
        }
    }
}
