import Observation
import ServiceManagement

/// Starts Soffit when the user logs in. macOS stores the setting.
@MainActor
@Observable
final class LoginItem {
  private(set) var isEnabled = false
  private var needsApproval = false
  /// Why the last change failed. It stays until the next change.
  private var failure: String?

  init() { refresh() }

  var note: String? {
    if let failure { return "macOS could not change this setting. (\(failure))" }
    return needsApproval
      ? "Turn on Soffit in System Settings › General › Login Items to finish." : nil
  }

  /// The user can also change this in System Settings.
  func refresh() {
    let status = SMAppService.mainApp.status
    isEnabled = status == .enabled || status == .requiresApproval
    needsApproval = status == .requiresApproval
  }

  func setEnabled(_ enabled: Bool) {
    failure = nil
    do {
      if enabled {
        try SMAppService.mainApp.register()
      } else {
        try SMAppService.mainApp.unregister()
      }
    } catch {
      failure = error.localizedDescription
    }
    refresh()
  }
}
