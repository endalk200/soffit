import Observation

/// What one look at the menu bar found.
public struct MenuBarScan: Equatable, Sendable {
  /// The bundle ids of the apps that show icons.
  public var iconOwners: Set<String>
  /// Whether macOS has put some icons in its own overflow, or nil if Soffit may
  /// not look. macOS does not report which icons are there.
  public var hasOverflow: Bool?

  public init(iconOwners: Set<String>, hasOverflow: Bool?) {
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

  /// Fills the list without the user asking for it. Until a search has worked,
  /// it searches the overflow too, but not after a failure: that would erase the
  /// message and hide icons again.
  public func findIcons() async {
    if settings.hasSearchedOverflow || controller.failure != nil {
      await refresh()
    } else {
      await search()
    }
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
    if await searchOverflow() { settings.hasSearchedOverflow = true }
    controller.setClearedApps(nil)
  }

  /// Returns whether the search got to its end.
  private func searchOverflow() async -> Bool {
    guard var latest = await scan() else { return false }
    remember(latest.iconOwners)
    var cleared: Set<String> = []
    while latest.hasOverflow == true {
      let next = cleared.union(latest.iconOwners)
      // Nothing new to move aside means that no more icons will come out.
      guard next != cleared else { break }
      cleared = next
      controller.setClearedApps(cleared)
      repeat { await sleep(Self.settleTime) } while controller.isActivating
      // The user or a failure can end the clearing during each wait.
      guard controller.isClearing, let scan = await scan(), controller.isClearing else {
        return false
      }
      latest = scan
      remember(latest.iconOwners)
    }
    return latest.hasOverflow != nil
  }

  private func remember(_ bundleIDs: Set<String>) {
    if !bundleIDs.isSubset(of: settings.knownApps) { settings.knownApps.formUnion(bundleIDs) }
  }
}
