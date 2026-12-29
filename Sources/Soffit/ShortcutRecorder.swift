import AppKit
import SoffitCore
import SwiftUI

/// A button that shows the shortcut and records a new one.
struct ShortcutRecorder: View {
  let shortcut: Shortcut?
  /// Called when recording starts and ends, so that the old shortcut does not
  /// fire while the user types the new one.
  let onRecording: (Bool) -> Void
  let onChange: (Shortcut?) -> Void

  @State private var monitor: Any?

  private var isRecording: Bool { monitor != nil }

  var body: some View {
    HStack(spacing: 6) {
      Button(isRecording ? "Type a shortcut" : shortcut?.label ?? "Record Shortcut") {
        if isRecording { stop() } else { start() }
      }
      .accessibilityLabel("Keyboard shortcut")
      .accessibilityValue(isRecording ? "Recording" : shortcut?.label ?? "None")
      .help("Click, then type a shortcut. Press Escape to cancel.")

      if shortcut != nil, !isRecording {
        Button("Remove shortcut", systemImage: "xmark.circle.fill") { onChange(nil) }
          .labelStyle(.iconOnly)
          .buttonStyle(.plain)
          .foregroundStyle(.secondary)
      }
    }
    .onDisappear { stop() }
    .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in
      stop()
    }
  }

  private func start() {
    onRecording(true)
    monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
      let typed = Shortcut(event)
      if typed.isUsable {
        stop()
        onChange(typed)
      } else if event.keyCode == 53 {  // Escape
        stop()
      } else {
        NSSound.beep()
      }
      return nil
    }
  }

  private func stop() {
    guard let monitor else { return }
    NSEvent.removeMonitor(monitor)
    self.monitor = nil
    onRecording(false)
  }
}

extension Shortcut {
  fileprivate init(_ event: NSEvent) {
    let flags = event.modifierFlags
    var modifiers: Modifiers = []
    if flags.contains(.command) { modifiers.insert(.command) }
    if flags.contains(.option) { modifiers.insert(.option) }
    if flags.contains(.control) { modifiers.insert(.control) }
    if flags.contains(.shift) { modifiers.insert(.shift) }
    self.init(keyCode: UInt32(event.keyCode), modifiers: modifiers)
  }
}
