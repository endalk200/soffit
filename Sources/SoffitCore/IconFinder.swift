import Observation

/// What one look at the menu bar found.
public struct MenuBarScan: Equatable, Sendable {
  /// The bundle ids of the apps that show icons.
  public var iconOwners: Set<String>
  /// Whether macOS has put some icons in its own overflow. It does not report
  /// which ones.
  public var hasOverflow: Bool

  public init(iconOwners: Set<String>, hasOverflow: Bool) {
    self.iconOwners = iconOwners
    self.hasOverflow = hasOverflow
  }
}

/// Keeps `SettingsStore.knownApps` up to date.
@MainActor
@Observable
public final class IconFinder {
  public private(set) var isSearching = false

  static let settleTime = Duration.milliseconds(500)
  static let maximumRounds = 4

  @ObservationIgnored private let settings: SettingsStore
  @ObservationIgnored private let controller: VisibilityController
  @ObservationIgnored private let scan: @MainActor () async -> MenuBarScan?
  @ObservationIgnored private let sleep: @MainActor (Duration) async -> Void

  /// `scan` returns nil if Soffit may not read the menu bar.
  public init(
    settings: SettingsStore, controller: VisibilityController,
    scan: @escaping @MainActor () async -> MenuBarScan?,
    sleep: @escaping @MainActor (Duration) async -> Void = { try? await Task.sleep(for: $0) }
  ) {
    self.settings = settings
    self.controller = controller
    self.scan = scan
    self.sleep = sleep
  }

  /// Looks at the menu bar without changing it.
  public func refresh() async {
    guard !isSearching, let scan = await scan(), !isSearching else { return }
    remember(scan.iconOwners)
  }

  /// Also finds the icons in Apple's overflow. It hides the icons it knows for
  /// a moment, so that macOS has room to bring out the others.
  public func search() async {
    guard !isSearching else { return }
    isSearching = true
    defer { isSearching = false }

    guard var latest = await scan() else { return }
    remember(latest.iconOwners)
    var cleared: Set<String> = []
    for _ in 0..<Self.maximumRounds where latest.hasOverflow {
      let next = cleared.union(latest.iconOwners)
      // Nothing new to move aside means that no more icons will come out.
      guard next != cleared else { break }
      cleared = next
      controller.setClearedApps(cleared)
      await sleep(Self.settleTime)
      guard controller.failure == nil, let scan = await scan() else { break }
      latest = scan
      remember(latest.iconOwners)
    }
    controller.setClearedApps(nil)
    // After a failure, the next search starts over.
    if controller.failure == nil { settings.hasSearchedOverflow = true }
  }

  private func remember(_ bundleIDs: Set<String>) {
    if !bundleIDs.isSubset(of: settings.knownApps) { settings.knownApps.formUnion(bundleIDs) }
  }
}
