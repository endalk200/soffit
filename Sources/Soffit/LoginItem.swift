import Observation
import ServiceManagement

/// Starts Soffit when the user logs in. macOS stores the setting.
@MainActor
@Observable
final class LoginItem {
  private(set) var isEnabled = false
  private(set) var note: String?

  init() { refresh() }

  /// The user can also change this in System Settings.
  func refresh() {
    let status = SMAppService.mainApp.status
    isEnabled = status == .enabled || status == .requiresApproval
    note =
      status == .requiresApproval
      ? "Turn on Soffit in System Settings › General › Login Items to finish." : nil
  }

  func setEnabled(_ enabled: Bool) {
    do {
      if enabled {
        try SMAppService.mainApp.register()
      } else {
        try SMAppService.mainApp.unregister()
      }
      refresh()
    } catch {
      refresh()
      note = "macOS could not change this setting. (\(error.localizedDescription))"
    }
  }
}
