import AppKit
import ApplicationServices
import SoffitCore

/// Reads the menu bar through Accessibility.
enum MenuBarReader {
  private static let menuBarAgent = "com.apple.MenuBarAgent"
  private static let overflowButton = "menu-bar-overflow-indicator"
  private static let clock = "com.apple.menuextra.clock"
  private static let notificationCenter = "com.apple.notificationcenterui"
  private static let widgetButton = "widget-editor-button"

  /// Limits how long an app that hangs can hold up Soffit. By default, each
  /// request to it takes more than a second.
  static func limitWaiting() {
    // On the system-wide element, this sets the limit for every request.
    AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 0.25)
  }

  /// Finds the apps that show icons, or returns nil without permission.
  @MainActor
  static func scan() async -> MenuBarScan? {
    guard MenuBarAccess.current != .none else { return nil }
    let apps = NSWorkspace.shared.runningApplications
      .filter { $0.activationPolicy != .prohibited }
      .compactMap { app in app.bundleIdentifier.map { (id: $0, pid: app.processIdentifier) } }
    // Every app answers for itself, and a busy one can take its time.
    return await Task.detached(priority: .userInitiated) {
      var scan = MenuBarScan(iconOwners: [], hasOverflow: nil)
      for app in apps {
        let icons = icons(of: app.pid)
        if icons.isEmpty { continue }
        if app.id == menuBarAgent {
          scan.hasOverflow = icons.contains { $0.string(kAXIdentifierAttribute) == overflowButton }
        } else {
          scan.iconOwners.insert(app.id)
        }
      }
      return scan
    }.value
  }

  /// Returns the clock if it is at this point. The point has its origin at the
  /// top left of the main display.
  static func clock(at point: CGPoint) -> AXUIElement? {
    guard MenuBarAccess.current != .none else { return nil }
    var element: AXUIElement?
    AXUIElementCopyElementAtPosition(
      AXUIElementCreateSystemWide(), Float(point.x), Float(point.y), &element)
    // At the top and bottom edge of the menu bar, the point hits the box around
    // the clock. macOS counts that as a click on the clock too.
    if let inside = element?.children.first(where: { $0.string(kAXIdentifierAttribute) == clock }) {
      return inside
    }
    // The point can also hit something inside the clock, such as its text.
    for _ in 0..<4 {
      guard let current = element else { return nil }
      if current.string(kAXIdentifierAttribute) == clock { return current }
      element = current.element(kAXParentAttribute)
    }
    return nil
  }

  /// Whether Notification Center is open. Its window is no help, because
  /// banners use the same one. The button that edits widgets is there only
  /// while Notification Center is open.
  @MainActor
  static var isNotificationCenterOpen: Bool {
    guard
      let app = NSRunningApplication.runningApplications(withBundleIdentifier: notificationCenter)
        .first
    else { return false }
    let element = AXUIElementCreateApplication(app.processIdentifier)
    var level = element.value(kAXWindowsAttribute) as? [AXUIElement] ?? []
    // The button is four or five levels down, depending on what is shown.
    for _ in 0..<5 {
      if level.contains(where: { $0.string(kAXIdentifierAttribute) == widgetButton }) {
        return true
      }
      level = level.flatMap(\.children)
    }
    return false
  }

  private static func icons(of pid: pid_t) -> [AXUIElement] {
    let app = AXUIElementCreateApplication(pid)
    guard let bar = app.element(kAXExtrasMenuBarAttribute) else { return [] }
    return bar.children
  }
}

extension AXUIElement {
  fileprivate func value(_ attribute: String) -> CFTypeRef? {
    var value: CFTypeRef?
    let result = AXUIElementCopyAttributeValue(self, attribute as CFString, &value)
    return result == .success ? value : nil
  }

  fileprivate func string(_ attribute: String) -> String? { value(attribute) as? String }

  fileprivate func element(_ attribute: String) -> AXUIElement? {
    guard let value = value(attribute), CFGetTypeID(value) == AXUIElementGetTypeID() else {
      return nil
    }
    return (value as! AXUIElement)
  }

  fileprivate var children: [AXUIElement] {
    value(kAXChildrenAttribute) as? [AXUIElement] ?? []
  }

  func press() { AXUIElementPerformAction(self, kAXPressAction as CFString) }
}
