import AppKit
import SoffitCore

/// Soffit's own icon. A click reveals or hides. A right-click or a
/// Control-click opens a menu.
@MainActor
final class StatusItem: NSObject {
  private static let autosaveName = "SoffitToggle"

  private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
  private let controller: VisibilityController
  private let settings: SettingsStore
  private let openSettings: @MainActor () -> Void

  init(
    controller: VisibilityController, settings: SettingsStore,
    openSettings: @escaping @MainActor () -> Void
  ) {
    self.controller = controller
    self.settings = settings
    self.openSettings = openSettings
    super.init()

    placeOnFirstLaunch()
    item.autosaveName = Self.autosaveName
    guard let button = item.button else { return }
    let mark = Bundle.main.url(forResource: "soffit-mark", withExtension: "svg")
      .flatMap(NSImage.init(contentsOf:))
    mark?.size = NSSize(width: 18, height: 18)
    mark?.isTemplate = true
    button.image =
      mark ?? NSImage(systemSymbolName: "menubar.rectangle", accessibilityDescription: nil)
    button.target = self
    button.action = #selector(clicked)
    button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    observe()
  }

  /// macOS adds new icons at the left, where a full menu bar moves them to its
  /// own overflow. Soffit's icon has to stay in reach, so it starts at the
  /// right. After that, macOS remembers where the user drags it.
  private func placeOnFirstLaunch() {
    let key = "NSStatusItem Preferred Position \(Self.autosaveName)"
    if UserDefaults.standard.object(forKey: key) == nil {
      UserDefaults.standard.set(1, forKey: key)
    }
  }

  private var actionTitle: String {
    controller.isHiding ? "Show Hidden Icons" : "Hide Icons"
  }

  /// Keeps the tooltip and the VoiceOver label in step with the state.
  private func observe() {
    withObservationTracking {
      let title = settings.hiddenApps.isEmpty ? "Choose Icons to Hide" : actionTitle
      item.button?.toolTip = title
      item.button?.setAccessibilityLabel("Soffit, \(title)")
    } onChange: { [weak self] in
      Task { @MainActor in self?.observe() }
    }
  }

  @objc private func clicked() {
    let event = NSApp.currentEvent
    if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
      showMenu()
    } else if settings.hiddenApps.isEmpty {
      openSettings()
    } else {
      controller.toggle()
    }
  }

  private func showMenu() {
    let menu = NSMenu()
    let toggle = menu.addItem(
      withTitle: actionTitle, action: #selector(toggleIcons), keyEquivalent: "")
    menu.autoenablesItems = false
    toggle.isEnabled = !settings.hiddenApps.isEmpty
    menu.addItem(.separator())
    menu.addItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: ",")
    menu.addItem(.separator())
    menu.addItem(withTitle: "Quit Soffit", action: #selector(quit), keyEquivalent: "q")
    for entry in menu.items { entry.target = self }
    // The item opens its menu only while it has one. Otherwise it sends clicks.
    item.menu = menu
    item.button?.performClick(nil)
    item.menu = nil
  }

  @objc private func toggleIcons() { controller.toggle() }
  @objc private func showSettings() { openSettings() }
  @objc private func quit() { NSApp.terminate(nil) }
}
