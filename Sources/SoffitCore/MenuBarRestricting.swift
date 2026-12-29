/// A way to limit the menu bar to a list of apps.
///
/// The app implements this with Apple's private framework. The tests implement
/// it with a fake, so they never touch the real menu bar.
@MainActor
public protocol MenuBarRestricting {
  /// Why hiding cannot work right now, or nil if it can.
  var obstacle: HidingFailure? { get }

  /// Prepares a restriction that lets only these apps show icons.
  func restriction(allowing bundleIDs: Set<String>) throws(HidingFailure) -> any Restriction
}

@MainActor
public protocol Restriction: AnyObject {
  /// Applies the restriction, then reports nil or the error macOS returned.
  func activate(completion: @escaping @MainActor (HidingFailure?) -> Void)

  /// Lifts the restriction. Calling this more than once is safe.
  func invalidate()
}

public enum HidingFailure: Error, Equatable {
  case unsupportedSystem
  case outsideApplications
  case rejected(String)
  case timedOut

  public var message: String {
    switch self {
    case .unsupportedSystem:
      "This version of macOS no longer has the feature Soffit uses to hide icons. "
        + "All your icons stay visible."
    case .outsideApplications:
      "Move Soffit to the Applications folder, then open it again. "
        + "From any other folder, macOS would hide Soffit’s own icon too."
    case .rejected(let reason):
      "macOS refused to hide the icons, so all of them are visible. (\(reason))"
    case .timedOut:
      "macOS did not answer the request to hide the icons, so all of them are visible."
    }
  }
}
