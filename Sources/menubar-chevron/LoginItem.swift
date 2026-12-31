import AppKit
import Observation
import ServiceManagement

/// Whether the app starts when the user logs in.
@MainActor
@Observable
final class LoginItem {
    private(set) var isOn = SMAppService.mainApp.status == .enabled

    func set(_ isOn: Bool) {
        let service = SMAppService.mainApp
        do {
            if isOn { try service.register() } else { try service.unregister() }
        } catch {
            NSAlert(error: error).runModal()
        }
        if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        self.isOn = service.status == .enabled
    }
}
