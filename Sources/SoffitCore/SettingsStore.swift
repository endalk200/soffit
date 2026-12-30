import Foundation
import Observation

/// The part of `UserDefaults` that the settings use. The tests replace it, so
/// that they leave no files behind.
public protocol KeyValueStorage: AnyObject {
  func object(forKey key: String) -> Any?
  func set(_ value: Any?, forKey key: String)
}

extension UserDefaults: KeyValueStorage {}

/// What the user chose, saved on every change.
@MainActor
@Observable
public final class SettingsStore {
  /// The apps whose icons are hidden.
  public var hiddenApps: Set<String> {
    didSet { storage.set(hiddenApps.sorted(), forKey: Key.hiddenApps) }
  }

  /// The apps seen with an icon so far. macOS does not report an icon while it
  /// sits in Apple's own overflow, so Soffit has to remember it.
  public var knownApps: Set<String> {
    didSet { storage.set(knownApps.sorted(), forKey: Key.knownApps) }
  }

  /// How many seconds icons stay visible after a reveal, or nil to keep them.
  public var rehideDelay: Int? {
    didSet { storage.set(rehideDelay ?? 0, forKey: Key.rehideDelay) }
  }

  public var shortcut: Shortcut? {
    didSet {
      storage.set(
        shortcut.flatMap { try? JSONEncoder().encode($0) } ?? Data(), forKey: Key.shortcut)
    }
  }

  /// Whether Soffit has already searched Apple's overflow for icons.
  public var hasSearchedOverflow: Bool {
    didSet { storage.set(hasSearchedOverflow, forKey: Key.hasSearchedOverflow) }
  }

  public static let defaultRehideDelay = 10

  private enum Key {
    static let hiddenApps = "hiddenApps"
    static let knownApps = "knownApps"
    static let rehideDelay = "rehideDelay"
    static let shortcut = "shortcut"
    static let hasSearchedOverflow = "hasSearchedOverflow"
  }

  @ObservationIgnored private let storage: any KeyValueStorage

  public init(storage: any KeyValueStorage) {
    self.storage = storage
    hiddenApps = Set(storage.object(forKey: Key.hiddenApps) as? [String] ?? [])
    knownApps = Set(storage.object(forKey: Key.knownApps) as? [String] ?? [])
    hasSearchedOverflow = storage.object(forKey: Key.hasSearchedOverflow) as? Bool ?? false

    let seconds = storage.object(forKey: Key.rehideDelay) as? Int ?? Self.defaultRehideDelay
    rehideDelay = seconds > 0 ? seconds : nil

    // Empty data means that the user removed the shortcut. Missing or damaged
    // data falls back to the standard one.
    let data = storage.object(forKey: Key.shortcut) as? Data
    if let data, data.isEmpty {
      shortcut = nil
    } else {
      let saved = data.flatMap { try? JSONDecoder().decode(Shortcut.self, from: $0) }
      shortcut = saved.flatMap { $0.isUsable ? $0 : nil } ?? .standard
    }
  }
}
