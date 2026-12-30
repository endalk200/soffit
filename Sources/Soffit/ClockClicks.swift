import AppKit
import SoffitCore

/// Keeps Notification Center working while icons are hidden.
///
/// macOS ignores clicks on the clock during a restriction. Soffit notices such
/// a click, lifts the restriction for a moment, and presses the clock itself.
@MainActor
final class ClockClicks {
  /// macOS drops a press that follows the user's own click too closely.
  private static let pressDelay = Duration.milliseconds(150)
  /// Once Notification Center is open, a new restriction does not close it.
  private static let openingTime = Duration.milliseconds(600)

  private let controller: VisibilityController
  private var monitor: Any?
  /// Whether the user pressed the clock to open Notification Center.
  private var isOpening = false

  init(controller: VisibilityController) { self.controller = controller }

  func start() {
    monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .leftMouseUp]) {
      [weak self] event in
      // Without a window, this is the location on the screen.
      let location = event.locationInWindow
      let isDown = event.type == .leftMouseDown
      MainActor.assumeIsolated {
        if isDown { self?.pressed(at: location) } else { self?.released(at: location) }
      }
    }
  }

  private func pressed(at location: NSPoint) {
    isOpening = false
    guard controller.isRestricting, let point = MenuBarPointer.accessibilityPoint(location) else {
      return
    }
    // A click closes Notification Center even during a restriction.
    isOpening =
      !MenuBarReader.isNotificationCenterOpen && MenuBarReader.clock(at: point) != nil
  }

  private func released(at location: NSPoint) {
    guard isOpening, controller.isRestricting,
      let point = MenuBarPointer.accessibilityPoint(location),
      let clock = MenuBarReader.clock(at: point)
    else { return }
    isOpening = false
    controller.setPaused(true)
    Task {
      try? await Task.sleep(for: Self.pressDelay)
      clock.press()
      try? await Task.sleep(for: Self.openingTime)
      controller.setPaused(false)
    }
  }
}
