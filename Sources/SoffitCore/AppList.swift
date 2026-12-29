import Foundation

public struct RunningApp: Equatable, Sendable {
  public var bundleID: String
  public var name: String
  public var path: String

  public init(bundleID: String, name: String, path: String) {
    self.bundleID = bundleID
    self.name = name
    self.path = path
  }

  /// The app that the user knows. Some apps show their icon from a helper app
  /// inside their own bundle.
  public static func outermostApp(of path: String) -> String {
    path.firstRange(of: ".app/").map { String(path[..<$0.lowerBound]) + ".app" } ?? path
  }
}

/// One row in the list of menu bar apps.
public struct AppRow: Identifiable, Equatable, Sendable {
  public enum Note: Equatable, Sendable {
    case notRunning
    /// macOS hides this app whenever it hides any app, whatever Soffit allows.
    case hiddenWithOthers
  }

  public var id: String
  public var name: String
  public var isHidden: Bool
  public var note: Note?

  /// Builds the list from the apps with known icons.
  ///
  /// An app that is not running has no icon, so it is listed only if it is
  /// hidden. Otherwise the user could not show it again.
  public static func rows(
    known: Set<String>, hidden: Set<String>, running: [RunningApp], excluding own: String,
    nameOfInstalledApp: (String) -> String?
  ) -> [AppRow] {
    let running = Dictionary(running.map { ($0.bundleID, $0) }) { first, _ in first }
    return known.union(hidden).subtracting([own]).compactMap { id -> AppRow? in
      let isHidden = hidden.contains(id)
      if let app = running[id] {
        return AppRow(
          id: id, name: app.name, isHidden: isHidden,
          note: isHidden || isAllowedLocation(app.path) ? nil : .hiddenWithOthers)
      }
      guard isHidden else { return nil }
      return AppRow(
        id: id, name: nameOfInstalledApp(id) ?? id, isHidden: true, note: .notRunning)
    }
    .sorted {
      let order = $0.name.localizedStandardCompare($1.name)
      return order == .orderedSame ? $0.id < $1.id : order == .orderedAscending
    }
  }

  /// While a restriction is active, macOS 27 shows an allowed app only if it
  /// runs from one of these places.
  public static func isAllowedLocation(_ path: String) -> Bool {
    path.hasPrefix("/Applications/") || path.hasPrefix("/System/")
  }
}
