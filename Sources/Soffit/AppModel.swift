import AppKit
import Observation
import SoffitCore

/// Connects the logic to macOS and gives the settings window what it shows.
@MainActor
@Observable
final class AppModel {
  let settings: SettingsStore
  let controller: VisibilityController
  let finder: IconFinder
  let loginItem = LoginItem()
  let shortcut: GlobalShortcut

  private(set) var access = MenuBarAccess.current
  private var runningApps: [RunningApp] = []

  @ObservationIgnored private let clockClicks: ClockClicks
  @ObservationIgnored private var appsObservation: NSKeyValueObservation?
  @ObservationIgnored private var refreshTask: Task<Void, Never>?

  init() {
    let settings = SettingsStore(storage: UserDefaults.standard)
    let controller = VisibilityController(
      menuBar: PrivateMenuBar(), settings: settings, scheduler: MainScheduler(),
      ownBundleID: Bundle.main.bundleIdentifier ?? "",
      isMenuBarInUse: { MenuBarPointer.isMenuBarInUse })
    self.settings = settings
    self.controller = controller
    finder = IconFinder(settings: settings, controller: controller, scan: MenuBarReader.scan)
    shortcut = GlobalShortcut { controller.toggle() }
    clockClicks = ClockClicks(controller: controller)
  }

  func start() {
    // macOS posts no launch notification for apps that live in the menu bar
    // only, so watch the list itself.
    appsObservation = NSWorkspace.shared.observe(\.runningApplications, options: [.initial]) {
      [weak self] _, _ in
      Task { @MainActor in self?.runningAppsChanged() }
    }
    clockClicks.start()
    shortcut.register(settings.shortcut)
    if !settings.hiddenApps.isEmpty { controller.hide() }
  }

  var rows: [AppRow] {
    AppRow.rows(
      known: settings.knownApps, hidden: settings.hiddenApps, running: runningApps,
      excluding: Bundle.main.bundleIdentifier ?? "",
      nameOfInstalledApp: { id in
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
          .map { Self.name(ofAppAt: RunningApp.outermostApp(of: $0.path)) }
      })
  }

  private static func name(ofAppAt path: String) -> String {
    let name = FileManager.default.displayName(atPath: path)
    return name.hasSuffix(".app") ? String(name.dropLast(4)) : name
  }

  func setShortcut(_ new: Shortcut?) {
    settings.shortcut = new
    shortcut.register(new)
  }

  func setRecordingShortcut(_ isRecording: Bool) {
    shortcut.register(isRecording ? nil : settings.shortcut)
  }

  /// Updates what the user can change outside Soffit, while Settings is open.
  func refreshPermissions() {
    let previous = access
    access = MenuBarAccess.current
    loginItem.refresh()
    // More access can bring more icons, also from Apple's overflow.
    if access != previous, access != .none { Task { await finder.search() } }
  }

  /// Fills the list. The first time, it also searches Apple's overflow.
  func findIcons() {
    Task {
      if settings.hasSearchedOverflow { await finder.refresh() } else { await finder.search() }
    }
  }

  private func runningAppsChanged() {
    let apps = NSWorkspace.shared.runningApplications.filter { !$0.isTerminated }
    runningApps = apps.compactMap { app in
      guard let id = app.bundleIdentifier else { return nil }
      let path = app.bundleURL?.path ?? ""
      let outer = RunningApp.outermostApp(of: path)
      let name = outer == path ? app.localizedName : Self.name(ofAppAt: outer)
      return RunningApp(bundleID: id, name: name ?? id, path: path)
    }
    controller.runningAppsChanged(to: Set(runningApps.map(\.bundleID)))

    // A new app takes a moment to add its icon.
    refreshTask?.cancel()
    refreshTask = Task {
      try? await Task.sleep(for: .seconds(2))
      if !Task.isCancelled { await finder.refresh() }
    }
  }
}
