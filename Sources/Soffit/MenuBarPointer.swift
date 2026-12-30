import AppKit

/// Where the pointer is in relation to the menu bar.
@MainActor
enum MenuBarPointer {
  private static func isInMenuBar(_ location: NSPoint) -> Bool {
    guard let screen = NSScreen.screens.first(where: { NSMouseInRect(location, $0.frame, false) })
    else { return false }
    // The visible frame gives the real height, except while the menu bar hides
    // itself. The other two are the least it can be.
    let height = max(
      screen.frame.maxY - screen.visibleFrame.maxY, screen.safeAreaInsets.top,
      NSStatusBar.system.thickness)
    return location.y >= screen.frame.maxY - height
  }

  /// Whether the pointer is in the menu bar or a menu is open anywhere.
  static var isMenuBarInUse: Bool {
    if isInMenuBar(NSEvent.mouseLocation) { return true }
    let menuLevel = Int(CGWindowLevelForKey(.popUpMenuWindow))
    let windows =
      CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[CFString: Any]]
    return windows?.contains { $0[kCGWindowLayer] as? Int == menuLevel } ?? false
  }

  /// Converts a location in the menu bar to the coordinates that Accessibility
  /// uses. Returns nil for any other location.
  static func accessibilityPoint(_ location: NSPoint) -> CGPoint? {
    guard isInMenuBar(location), let main = NSScreen.screens.first else { return nil }
    return CGPoint(x: location.x, y: main.frame.maxY - location.y)
  }
}
