import Foundation
import Testing

@testable import SoffitCore

@MainActor
@Suite("Saved settings")
struct SettingsTests {
  @Test("Starts with sensible defaults")
  func defaults() {
    let settings = SettingsStore(storage: MemoryStorage())
    #expect(settings.hiddenApps.isEmpty)
    #expect(settings.rehideDelay == 10)
    #expect(settings.shortcut == .standard)
    #expect(!settings.hasSearchedOverflow)
  }

  @Test("Come back after a restart")
  func persists() {
    let storage = MemoryStorage()
    let settings = SettingsStore(storage: storage)
    settings.hiddenApps = ["a", "b"]
    settings.knownApps = ["a", "b", "c"]
    settings.rehideDelay = 30
    settings.shortcut = Shortcut(keyCode: 1, modifiers: [.command, .shift])
    settings.hasSearchedOverflow = true

    let restored = SettingsStore(storage: storage)
    #expect(restored.hiddenApps == ["a", "b"])
    #expect(restored.knownApps == ["a", "b", "c"])
    #expect(restored.rehideDelay == 30)
    #expect(restored.shortcut == Shortcut(keyCode: 1, modifiers: [.command, .shift]))
    #expect(restored.hasSearchedOverflow)
  }

  @Test("Remember that a feature is turned off")
  func persistsOff() {
    let storage = MemoryStorage()
    let settings = SettingsStore(storage: storage)
    settings.rehideDelay = nil
    settings.shortcut = nil

    let restored = SettingsStore(storage: storage)
    #expect(restored.rehideDelay == nil)
    #expect(restored.shortcut == nil)
  }

  @Test("Unreadable values fall back to the defaults")
  func damaged() {
    let storage = MemoryStorage()
    storage.set("nonsense", forKey: "hiddenApps")
    storage.set(Data("nonsense".utf8), forKey: "shortcut")
    let settings = SettingsStore(storage: storage)
    #expect(settings.hiddenApps.isEmpty)
    #expect(settings.shortcut == .standard)
  }

  @Test(
    "A saved shortcut that cannot work falls back to the standard one",
    arguments: [
      Shortcut(keyCode: 65_536, modifiers: [.command]), Shortcut(keyCode: 0, modifiers: []),
    ])
  func unusableShortcut(_ shortcut: Shortcut) throws {
    let storage = MemoryStorage()
    storage.set(try JSONEncoder().encode(shortcut), forKey: "shortcut")
    #expect(SettingsStore(storage: storage).shortcut == .standard)
  }

  @Test("A shortcut needs Command, Option, or Control")
  func usableShortcuts() {
    #expect(Shortcut.standard.isUsable)
    #expect(!Shortcut(keyCode: 0, modifiers: []).isUsable)
    #expect(!Shortcut(keyCode: 0, modifiers: [.shift]).isUsable)
    #expect(Shortcut.standard.modifiers.symbols == "⌃⌥⌘")
  }
}
