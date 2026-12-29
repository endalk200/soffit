import Foundation
import MenuBarShim
import SoffitCore

/// Restricts the real menu bar.
struct PrivateMenuBar: MenuBarRestricting {
  /// The ids of macOS's own items, such as Wi-Fi and the clock. Soffit leaves
  /// them all to System Settings. macOS ignores the ids it does not use.
  private static let systemItems = (0..<64).map { NSNumber(value: $0) }

  var obstacle: HidingFailure? {
    if !SFTRestriction.isSupported { return .unsupportedSystem }
    if !AppRow.isAllowedLocation(Bundle.main.bundlePath) { return .outsideApplications }
    return nil
  }

  func restriction(allowing bundleIDs: Set<String>) throws(HidingFailure) -> any Restriction {
    guard
      let restriction = SFTRestriction(
        allowedSystemItems: Self.systemItems, allowedBundleIdentifiers: bundleIDs.sorted())
    else { throw .unsupportedSystem }
    return PrivateRestriction(restriction)
  }
}

private final class PrivateRestriction: Restriction {
  private var restriction: SFTRestriction?

  init(_ restriction: SFTRestriction) { self.restriction = restriction }

  func activate(completion: @escaping @MainActor (HidingFailure?) -> Void) {
    restriction?.activate { error in
      let failure = error.map { HidingFailure.rejected($0.localizedDescription) }
      MainActor.assumeIsolated { completion(failure) }
    }
  }

  func invalidate() {
    restriction?.invalidate()
    restriction = nil
  }
}
