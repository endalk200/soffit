// swift-tools-version: 6.4
import PackageDescription

let settings: [SwiftSetting] = [.treatAllWarnings(as: .error)]

let package = Package(
  name: "Soffit",
  platforms: [.macOS(.v27)],
  targets: [
    // The only code that touches Apple's private MenuBarClientCore framework.
    .target(name: "MenuBarShim", cSettings: [.treatAllWarnings(as: .error)]),
    // The rules: which apps may appear, and when to reveal and hide. No private API.
    .target(name: "SoffitCore", swiftSettings: settings),
    .executableTarget(
      name: "Soffit", dependencies: ["MenuBarShim", "SoffitCore"], swiftSettings: settings),
    .testTarget(name: "SoffitCoreTests", dependencies: ["SoffitCore"], swiftSettings: settings),
  ]
)
