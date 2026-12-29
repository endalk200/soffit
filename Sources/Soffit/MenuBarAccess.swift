import AppKit
import ApplicationServices

/// How much of the menu bar the user lets Soffit read.
///
/// macOS 27.3 moved this permission out of Accessibility and lets the user
/// limit it to some apps.
enum MenuBarAccess {
  case none
  /// Soffit can read only the apps that the user chose.
  case limited
  case full

  static var current: MenuBarAccess {
    guard AXIsProcessTrusted() else { return .none }
    // From macOS 27.3, the check above is true even if only one app is allowed.
    guard let target = constant("kAXTrustedCheckOptionTargetBundleIdentifier"),
      let allApps = constant("kAXTrustedCheckTargetAllApplications")
    else { return .full }
    return AXIsProcessTrustedWithOptions([target: allApps] as CFDictionary) ? .full : .limited
  }

  /// The name of the list in System Settings.
  static var settingName: String {
    if #available(macOS 27.3, *) { return "System & App Protection Override" }
    return "Device Control and Data Access"
  }

  /// Opens the list in System Settings, where the user has to add Soffit. From
  /// macOS 27.3, asking macOS for the permission shows no prompt.
  @MainActor
  static func openSettings() {
    let list = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
    if let url = URL(string: list) { NSWorkspace.shared.open(url) }
  }

  /// Reads a constant that the macOS 27.2 SDK does not declare yet.
  private static func constant(_ name: String) -> String? {
    let everyLoadedLibrary = UnsafeMutableRawPointer(bitPattern: -2)  // RTLD_DEFAULT
    return dlsym(everyLoadedLibrary, name).map {
      $0.assumingMemoryBound(to: Unmanaged<CFString>.self).pointee.takeUnretainedValue() as String
    }
  }
}
