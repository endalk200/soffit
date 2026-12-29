import Carbon.HIToolbox
import Observation
import SoffitCore

/// Registers one keyboard shortcut that works in every app. Carbon's hot keys
/// need no permission, unlike an event monitor for the keyboard.
@MainActor
@Observable
final class GlobalShortcut {
  /// Whether macOS turned the shortcut down.
  private(set) var isRejected = false

  @ObservationIgnored private let action: @MainActor () -> Void
  @ObservationIgnored private var hotKey: EventHotKeyRef?
  @ObservationIgnored private var handler: EventHandlerRef?

  init(action: @escaping @MainActor () -> Void) {
    self.action = action
    var event = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    InstallEventHandler(
      GetEventDispatcherTarget(),
      { _, _, context in
        guard let context else { return OSStatus(eventNotHandledErr) }
        let shortcut = Unmanaged<GlobalShortcut>.fromOpaque(context).takeUnretainedValue()
        MainActor.assumeIsolated { shortcut.action() }
        return noErr
      }, 1, &event, Unmanaged.passUnretained(self).toOpaque(), &handler)
  }

  /// Replaces the registered shortcut. Pass nil to have none.
  func register(_ shortcut: Shortcut?) {
    if let hotKey { UnregisterEventHotKey(hotKey) }
    hotKey = nil
    isRejected = false
    guard let shortcut else { return }
    let id = EventHotKeyID(signature: 0x534F_4646, id: 1)  // "SOFF"
    let status = RegisterEventHotKey(
      shortcut.keyCode, shortcut.modifiers.rawValue, id, GetEventDispatcherTarget(), 0, &hotKey)
    isRejected = status != noErr
  }
}

extension Shortcut {
  /// The shortcut as macOS menus write it, for the current keyboard layout.
  var label: String { modifiers.symbols + Self.keyName(keyCode) }

  private static let namedKeys: [Int: String] = [
    kVK_Space: "Space", kVK_Return: "↩", kVK_Tab: "⇥", kVK_Delete: "⌫", kVK_ForwardDelete: "⌦",
    kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
    kVK_Home: "↖", kVK_End: "↘", kVK_PageUp: "⇞", kVK_PageDown: "⇟",
    kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6",
    kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12",
  ]

  private static func keyName(_ keyCode: UInt32) -> String {
    if let name = namedKeys[Int(keyCode)] { return name }
    guard
      let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
      let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
    else { return "?" }
    let data = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue() as Data
    var deadKeys: UInt32 = 0
    var length = 0
    var characters = [UniChar](repeating: 0, count: 4)
    let status = data.withUnsafeBytes { buffer in
      UCKeyTranslate(
        buffer.bindMemory(to: UCKeyboardLayout.self).baseAddress, UInt16(keyCode),
        UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
        OptionBits(kUCKeyTranslateNoDeadKeysMask), &deadKeys, characters.count, &length, &characters
      )
    }
    guard status == noErr, length > 0 else { return "?" }
    return String(utf16CodeUnits: characters, count: length).uppercased()
  }
}
