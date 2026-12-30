import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
  private let model = AppModel()
  private var statusItem: StatusItem?
  private var settingsWindow: NSWindow?

  func applicationDidFinishLaunching(_ notification: Notification) {
    statusItem = StatusItem(controller: model.controller, settings: model.settings) {
      [weak self] in self?.openSettings()
    }
    model.controller.onFailure = { [weak self] in self?.openSettings() }
    model.start()
    // Without the permission, the clock does not work while icons are hidden.
    // Settings says how to grant it.
    if model.settings.hiddenApps.isEmpty || model.access == .none { openSettings() }
  }

  /// Opening Soffit again shows Settings. That also works when Soffit's icon is
  /// in Apple's overflow.
  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
    openSettings()
    return false
  }

  func applicationWillTerminate(_ notification: Notification) {
    model.controller.stop()
  }

  /// Drops the window, so that its view stops polling while it is closed.
  func windowWillClose(_ notification: Notification) {
    Task { settingsWindow = nil }
  }

  private func openSettings() {
    if settingsWindow == nil {
      let window = NSWindow(
        contentViewController: NSHostingController(rootView: SettingsView(model: model)))
      window.title = "Soffit"
      window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
      window.setContentSize(NSSize(width: 460, height: 640))
      window.isReleasedWhenClosed = false
      window.center()
      window.delegate = self
      settingsWindow = window
    }
    NSApp.activate()
    settingsWindow?.makeKeyAndOrderFront(nil)
  }
}
