import Foundation

/// Runs work later. The tests replace it to control time.
@MainActor
public protocol Scheduling {
  func after(_ delay: Duration, _ action: @escaping @MainActor () -> Void) -> any Cancellable
}

@MainActor
public protocol Cancellable: AnyObject {
  func cancel()
}

public struct MainScheduler: Scheduling {
  public init() {}

  public func after(
    _ delay: Duration, _ action: @escaping @MainActor () -> Void
  ) -> any Cancellable {
    ScheduledTask(
      Task {
        try? await Task.sleep(for: delay)
        if !Task.isCancelled { action() }
      })
  }

  private final class ScheduledTask: Cancellable {
    private let task: Task<Void, Never>

    init(_ task: Task<Void, Never>) { self.task = task }

    func cancel() { task.cancel() }
  }
}
