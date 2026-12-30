import SwiftUI

struct SettingsView: View {
    @ObservedObject var loginItem: LoginItemModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Form {
            Section {
                Toggle("Launch Loopscape at login", isOn: Binding(
                    get: { loginItem.isEnabled },
                    set: { enabled in Task { await loginItem.setEnabled(enabled) } }
                ))
                .disabled(!loginItem.isAppBundle || loginItem.isUpdating || loginItem.needsApproval)
                Text(loginItem.detail)
                    .font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if loginItem.isUpdating {
                    ProgressView().controlSize(.small)
                }
                if loginItem.needsApproval {
                    Button("Cancel login request") {
                        Task { await loginItem.setEnabled(false) }
                    }.disabled(loginItem.isUpdating)
                }
                Button("Open Login Items in System Settings") { loginItem.openSystemSettings() }
                if let error = loginItem.error {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } header: {
                Label("Startup", systemImage: "power")
            } footer: {
                Text("Keep Loopscape in a stable location, such as Applications, before enabling this setting. You can also manage it in macOS System Settings.")
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .padding(.vertical, 12)
        .task { loginItem.refresh() }
        .onChange(of: scenePhase) { phase in
            if phase == .active { loginItem.refresh() }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            loginItem.refresh()
        }
    }
}
