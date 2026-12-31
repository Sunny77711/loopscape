import AppKit
import ServiceManagement
import SwiftUI

@MainActor
protocol LoginItemService {
    var status: SMAppService.Status { get }
    func register() throws
    func unregister() async throws
}

@MainActor
struct SystemLoginItemService: LoginItemService {
    var status: SMAppService.Status { SMAppService.mainApp.status }
    func register() throws { try SMAppService.mainApp.register() }
    func unregister() async throws { try await SMAppService.mainApp.unregister() }
}

@MainActor
final class LoginItemModel: ObservableObject {
    @Published private(set) var status: SMAppService.Status = .notRegistered
    @Published private(set) var isUpdating = false
    @Published private(set) var error: String?
    let isAppBundle: Bool
    private let service: any LoginItemService

    init(service: (any LoginItemService)? = nil,
         isAppBundle: Bool = Bundle.main.bundleURL.pathExtension == "app") {
        self.service = service ?? SystemLoginItemService()
        self.isAppBundle = isAppBundle
        refresh()
    }

    var isEnabled: Bool { status == .enabled }
    var needsApproval: Bool { status == .requiresApproval }
    var detail: String {
        guard isAppBundle else { return "Open the built Loopscape.app to configure launch at login." }
        switch status {
        case .enabled: return "Loopscape will open when you log in. Wallpaper playback starts paused."
        case .requiresApproval: return "Approve Loopscape in System Settings to finish enabling launch at login."
        case .notRegistered: return "Loopscape won’t open automatically."
        case .notFound: return "macOS couldn’t find this app. Keep Loopscape in a stable location and try again."
        @unknown default: return "macOS returned an unknown login-item status. Check System Settings."
        }
    }

    func refresh() { status = service.status }

    func setEnabled(_ enabled: Bool) async {
        guard isAppBundle, !isUpdating else { return }
        isUpdating = true
        error = nil
        defer { refresh(); isUpdating = false }
        do {
            if enabled {
                if service.status != .enabled && service.status != .requiresApproval {
                    try service.register()
                }
            } else if service.status != .notRegistered {
                try await service.unregister()
            }
        } catch { self.error = error.localizedDescription }
    }

    func openSystemSettings() { SMAppService.openSystemSettingsLoginItems() }
}
