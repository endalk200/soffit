/// A keyboard shortcut, as a virtual key code and Carbon modifier flags.
public struct Shortcut: Codable, Equatable, Sendable {
  public struct Modifiers: OptionSet, Codable, Hashable, Sendable {
    public let rawValue: UInt32
    public init(rawValue: UInt32) { self.rawValue = rawValue }

    // The values of cmdKey, shiftKey, optionKey, and controlKey in Carbon.
    public static let command = Modifiers(rawValue: 1 << 8)
    public static let shift = Modifiers(rawValue: 1 << 9)
    public static let option = Modifiers(rawValue: 1 << 11)
    public static let control = Modifiers(rawValue: 1 << 12)

    /// The symbols in the order macOS menus use.
    public var symbols: String {
      let order: [(Modifiers, String)] = [
        (.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘"),
      ]
      return order.filter { contains($0.0) }.map(\.1).joined()
    }
  }

  public var keyCode: UInt32
  public var modifiers: Modifiers

  public init(keyCode: UInt32, modifiers: Modifiers) {
    self.keyCode = keyCode
    self.modifiers = modifiers
  }

  /// Control-Option-Command-M. The M key has the key code 46.
  public static let standard = Shortcut(keyCode: 46, modifiers: [.control, .option, .command])

  /// Whether the shortcut has a real key and is safe to take over in every app.
  /// Without one of these modifiers, it would swallow ordinary typing.
  public var isUsable: Bool {
    keyCode <= UInt16.max && !modifiers.isDisjoint(with: [.command, .option, .control])
  }
}
