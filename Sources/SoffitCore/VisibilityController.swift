import Observation

/// Decides which apps may show icons and when, and holds the restriction that
/// makes it so. Every failure ends with all icons visible.
@MainActor
@Observable
public final class VisibilityController {
  /// Whether the user's chosen apps should be hidden now.
  public private(set) var isHiding = false

  /// Why the last attempt to hide icons failed, or nil.
  public private(set) var failure: HidingFailure?

  /// Whether macOS is limiting the menu bar for Soffit at the moment.
  public var isRestricting: Bool { active != nil }

  /// Whether macOS has not answered the latest request yet.
  var isActivating: Bool { pending != nil }

  /// Whether the apps given to `setClearedApps` are out of the way now. A
  /// reveal, a failure, or a pause ends that.
  var isClearing: Bool { clearedApps != nil && !isPaused && isRestricting && !isActivating }

  /// Called after each new failure.
  @ObservationIgnored public var onFailure: (@MainActor () -> Void)?

  private struct Held {
    let restriction: any Restriction
    let allowed: Set<String>
  }

  static let activationTimeout = Duration.seconds(3)
  static let busyRetryDelay = Duration.seconds(1)

  private var active: Held?
  @ObservationIgnored private var pending: Held?
  @ObservationIgnored private var runningApps: Set<String> = []
  @ObservationIgnored private var isPaused = false
  @ObservationIgnored private var clearedApps: Set<String>?
  @ObservationIgnored private var rehideTimer: (any Cancellable)?
  @ObservationIgnored private var activationTimer: (any Cancellable)?

  @ObservationIgnored private let menuBar: any MenuBarRestricting
  @ObservationIgnored private let settings: SettingsStore
  @ObservationIgnored private let scheduler: any Scheduling
  @ObservationIgnored private let ownBundleID: String
  @ObservationIgnored private let isMenuBarInUse: @MainActor () -> Bool

  public init(
    menuBar: any MenuBarRestricting, settings: SettingsStore, scheduler: any Scheduling,
    ownBundleID: String, isMenuBarInUse: @escaping @MainActor () -> Bool
  ) {
    self.menuBar = menuBar
    self.settings = settings
    self.scheduler = scheduler
    self.ownBundleID = ownBundleID
    self.isMenuBarInUse = isMenuBarInUse
  }

  // MARK: - What the user does

  public func toggle() {
    if isHiding { reveal() } else { hide() }
  }

  public func hide() {
    failure = nil
    isHiding = true
    rehideTimer?.cancel()
    apply()
  }

  public func reveal() {
    isHiding = false
    clearedApps = nil
    apply()
    startRehideTimer()
  }

  /// Hides or shows one app. Hiding an app takes effect at once, so that the
  /// switch in Settings does what it says.
  public func setHidden(_ hidden: Bool, app bundleID: String) {
    if hidden {
      settings.hiddenApps.insert(bundleID)
      hide()
    } else {
      settings.hiddenApps.remove(bundleID)
      apply()
    }
  }

  public func setRehideDelay(_ seconds: Int?) {
    settings.rehideDelay = seconds
    if !isHiding { startRehideTimer() }
  }

  // MARK: - What happens around it

  public func runningAppsChanged(to bundleIDs: Set<String>) {
    runningApps = bundleIDs
    apply()
  }

  /// Lifts the restriction for a moment without changing what the user chose.
  public func setPaused(_ paused: Bool) {
    isPaused = paused
    apply()
  }

  /// Hides these apps as well, to make room for the icons in Apple's overflow.
  /// Pass nil to go back to what the user chose.
  public func setClearedApps(_ bundleIDs: Set<String>?) {
    // Starting over is a new attempt. A later step must not erase a failure.
    if clearedApps == nil, bundleIDs != nil { failure = nil }
    clearedApps = bundleIDs
    apply()
  }

  /// Makes every icon visible and stops all timers, before the app quits.
  public func stop() {
    isHiding = false
    clearedApps = nil
    rehideTimer?.cancel()
    release()
  }

  // MARK: - The restriction

  /// The apps that must not show icons now.
  private var excludedApps: Set<String> {
    if isPaused { return [] }
    let chosen = isHiding ? settings.hiddenApps : []
    return chosen.union(clearedApps ?? []).subtracting([ownBundleID])
  }

  private func apply() {
    let excluded = excludedApps
    // A restriction has side effects, so hold one only while it hides something.
    guard !excluded.isDisjoint(with: runningApps) else { return release() }

    let allowed = runningApps.subtracting(excluded).union([ownBundleID])
    if let current = pending ?? active, allowed.isSubset(of: current.allowed),
      current.allowed.isDisjoint(with: excluded)
    {
      return
    }
    activate(allowing: allowed)
  }

  private func activate(allowing allowed: Set<String>) {
    if let obstacle = menuBar.obstacle { return fail(obstacle) }

    let restriction: any Restriction
    do {
      restriction = try menuBar.restriction(allowing: allowed)
    } catch {
      return fail(error)
    }

    cancelPending()
    pending = Held(restriction: restriction, allowed: allowed)
    activationTimer = scheduler.after(Self.activationTimeout) { [weak self] in
      self?.fail(.timedOut)
    }
    restriction.activate { [weak self] error in
      guard let self, pending?.restriction === restriction else {
        // Something newer replaced this request while macOS was working on it.
        return restriction.invalidate()
      }
      if let error { return fail(error) }
      activationTimer?.cancel()
      // Release the old restriction last, so that its icons do not flash.
      let previous = active
      active = pending
      pending = nil
      previous?.restriction.invalidate()
    }
  }

  private func cancelPending() {
    activationTimer?.cancel()
    pending?.restriction.invalidate()
    pending = nil
  }

  private func release() {
    cancelPending()
    active?.restriction.invalidate()
    active = nil
  }

  private func fail(_ reason: HidingFailure) {
    stop()
    failure = reason
    onFailure?()
  }

  // MARK: - Hiding again

  private func startRehideTimer() {
    rehideTimer?.cancel()
    guard let seconds = settings.rehideDelay, !settings.hiddenApps.isEmpty, failure == nil else {
      return
    }
    scheduleRehide(after: .seconds(seconds))
  }

  private func scheduleRehide(after delay: Duration) {
    rehideTimer = scheduler.after(delay) { [weak self] in
      guard let self else { return }
      // Do not pull an icon away while the user is reaching for it.
      if isMenuBarInUse() { scheduleRehide(after: Self.busyRetryDelay) } else { hide() }
    }
  }
}
