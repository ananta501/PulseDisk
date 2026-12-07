import Foundation
import ServiceManagement

/// Native macOS 13+ Launch at Login manager backed by `SMAppService.mainApp`.
@MainActor
enum LaunchAtLoginManager {
    static var isSupported: Bool {
        Bundle.main.bundleURL.pathExtension == "app"
    }

    static var isEnabled: Bool {
        guard isSupported else { return false }
        return SMAppService.mainApp.status == .enabled
    }

    @discardableResult
    static func setEnabled(_ enable: Bool) -> Bool {
        guard isSupported else { return false }
        do {
            if enable {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            return SMAppService.mainApp.status == .enabled
        } catch {
            return SMAppService.mainApp.status == .enabled
        }
    }
}
