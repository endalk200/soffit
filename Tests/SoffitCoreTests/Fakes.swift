import Foundation

@testable import SoffitCore

/// Stands in for the real menu bar and works out which icons a user would see.
@MainActor
final class FakeMenuBar: MenuBarRestricting {
  enum Answer {
    case accept
    case reject(HidingFailure)
    case wait
  }

  var obstacle: HidingFailure?
  var creationFailure: HidingFailure?
  var answer = Answer.accept
  private(set) var requests: [FakeRestriction] = []

  /// The lists macOS is applying now.
  var applied: [Set<String>] { requests.filter { $0.isApplied }.map(\.allowed) }

  func restriction(allowing bundleIDs: Set<String>) throws(HidingFailure) -> any Restriction {
    if let creationFailure { throw creationFailure }
    let request = FakeRestriction(allowed: bundleIDs, answer: answer)
    requests.append(request)
    return request
  }

  func isVisible(_ app: String) -> Bool { applied.allSatisfy { $0.contains(app) } }
}

@MainActor
final class FakeRestriction: Restriction {
  let allowed: Set<String>
  private(set) var isApplied = false
  private(set) var isInvalidated = false
  /// Runs while the restriction is being lifted.
  var onInvalidate: (() -> Void)?
  private let answer: FakeMenuBar.Answer
  private var completion: (@MainActor (HidingFailure?) -> Void)?

  init(allowed: Set<String>, answer: FakeMenuBar.Answer) {
    self.allowed = allowed
    self.answer = answer
  }

  func activate(completion: @escaping @MainActor (HidingFailure?) -> Void) {
    self.completion = completion
    switch answer {
    case .accept: finish(nil)
    case .reject(let failure): finish(failure)
    case .wait: break
    }
  }

  func finish(_ failure: HidingFailure?) {
    isApplied = failure == nil
    completion?(failure)
  }

  func invalidate() {
    if !isInvalidated { onInvalidate?() }
    isInvalidated = true
    isApplied = false
  }
}

@MainActor
final class ManualScheduler: Scheduling {
  private final class Job: Cancellable {
    let due: Duration
    let action: @MainActor () -> Void
    var isCancelled = false

    init(due: Duration, action: @escaping @MainActor () -> Void) {
      self.due = due
      self.action = action
    }

    func cancel() { isCancelled = true }
  }

  private var now = Duration.zero
  private var jobs: [Job] = []

  func after(_ delay: Duration, _ action: @escaping @MainActor () -> Void) -> any Cancellable {
    let job = Job(due: now + delay, action: action)
    jobs.append(job)
    return job
  }

  func advance(by seconds: Int) {
    let end = now + .seconds(seconds)
    while let job = jobs.filter({ !$0.isCancelled && $0.due <= end }).min(by: { $0.due < $1.due }) {
      now = job.due
      job.isCancelled = true
      job.action()
    }
    now = end
  }
}

/// A controller with its surroundings replaced.
@MainActor
final class Fixture {
  static let soffit = "dev.soffit.Soffit"

  let menuBar = FakeMenuBar()
  let scheduler = ManualScheduler()
  let settings: SettingsStore
  let controller: VisibilityController
  var isMenuBarInUse: Bool {
    get { usage.inUse }
    set { usage.inUse = newValue }
  }

  private final class Usage { var inUse = false }
  private let usage = Usage()

  init(running: Set<String> = ["a", "b", "c"], hidden: Set<String> = ["a"]) {
    let usage = usage
    settings = SettingsStore(storage: MemoryStorage())
    settings.hiddenApps = hidden
    controller = VisibilityController(
      menuBar: menuBar, settings: settings, scheduler: scheduler, ownBundleID: Self.soffit,
      isMenuBarInUse: { usage.inUse })
    controller.runningAppsChanged(to: running.union([Self.soffit]))
  }

  func visible(_ apps: String...) -> [String] { apps.filter(menuBar.isVisible) }
}

final class MemoryStorage: KeyValueStorage {
  private var values: [String: Any] = [:]

  func object(forKey key: String) -> Any? { values[key] }
  func set(_ value: Any?, forKey key: String) { values[key] = value }
}
