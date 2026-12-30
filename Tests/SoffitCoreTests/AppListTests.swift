import Testing

@testable import SoffitCore

@MainActor
@Suite("The list of apps")
struct AppListTests {
  private func rows(known: Set<String>, hidden: Set<String> = [], running: [RunningApp]) -> [AppRow]
  {
    AppRow.rows(
      known: known, hidden: hidden, running: running, excluding: "soffit",
      nameOfInstalledApp: { $0 == "gone" ? nil : "Installed \($0)" })
  }

  private func app(_ id: String, path: String = "/Applications/X.app") -> RunningApp {
    RunningApp(bundleID: id, name: id.uppercased(), path: path)
  }

  @Test("Shows running apps with icons, sorted by name")
  func running() {
    let rows = rows(known: ["b", "a", "soffit"], running: [app("b"), app("a"), app("no icon")])
    #expect(rows.map(\.name) == ["A", "B"])
  }

  @Test("Keeps a hidden app that is not running, so that it can be shown again")
  func hiddenNotRunning() {
    let rows = rows(known: ["a", "b"], hidden: ["b", "gone"], running: [])
    #expect(rows.map(\.name) == ["gone", "Installed b"])
    #expect(rows.allSatisfy { $0.isHidden && $0.note == .notRunning })
  }

  @Test("Names a helper after the app that contains it")
  func helpers() {
    let helper = "/Applications/Docker.app/Contents/MacOS/Docker Desktop.app"
    #expect(RunningApp.outermostApp(of: helper) == "/Applications/Docker.app")
    #expect(RunningApp.outermostApp(of: "/Applications/Hex.app") == "/Applications/Hex.app")
    #expect(RunningApp.outermostApp(of: "/usr/bin/tool") == "/usr/bin/tool")
  }

  @Test("Warns about an app that macOS hides with the others")
  func outsideApplications() {
    let elsewhere = app("a", path: "/Users/me/Applications/A.app")
    #expect(rows(known: ["a"], running: [elsewhere])[0].note == .hiddenWithOthers)
    #expect(rows(known: ["a"], hidden: ["a"], running: [elsewhere])[0].note == nil)
    #expect(rows(known: ["a"], running: [app("a")])[0].note == nil)
  }
}

@MainActor
@Suite("Finding icons")
struct IconFinderTests {
  /// A menu bar with room for two icons. macOS puts the rest in its overflow.
  private func menuBar(
    _ f: Fixture, icons: [String]
  ) -> @MainActor () async -> MenuBarScan? {
    {
      let candidates = icons.filter(f.menuBar.isVisible)
      return MenuBarScan(iconOwners: Set(candidates.prefix(2)), hasOverflow: candidates.count > 2)
    }
  }

  private func finder(_ f: Fixture, icons: [String]) -> IconFinder {
    IconFinder(
      settings: f.settings, controller: f.controller, scan: menuBar(f, icons: icons),
      sleep: { _ in })
  }

  @Test("A refresh reads the menu bar without changing it")
  func refresh() async {
    let f = Fixture(hidden: [])
    await finder(f, icons: ["a", "b", "c"]).refresh()
    #expect(f.settings.knownApps == ["a", "b"])
    #expect(f.menuBar.requests.isEmpty)
  }

  @Test("A search finds the icons in the overflow, then restores the menu bar")
  func search() async {
    let icons = ["a", "b", "c", "d", "e"]
    let f = Fixture(running: Set(icons), hidden: [])
    await finder(f, icons: icons).search()
    #expect(f.settings.knownApps == Set(icons))
    #expect(f.settings.hasSearchedOverflow)
    #expect(!f.controller.isRestricting)
  }

  @Test("A search keeps the user's hidden apps hidden")
  func searchWhileHiding() async {
    let icons = ["a", "b", "c", "d"]
    let f = Fixture(running: Set(icons), hidden: ["a"])
    f.controller.hide()
    await finder(f, icons: icons).search()
    #expect(f.settings.knownApps == ["b", "c", "d"])
    #expect(f.visible("a", "b", "c", "d") == ["b", "c", "d"])
  }

  @Test("A search that fails leaves every icon visible")
  func searchFails() async {
    let icons = ["a", "b", "c"]
    let f = Fixture(running: Set(icons), hidden: [])
    f.menuBar.obstacle = .unsupportedSystem
    await finder(f, icons: icons).search()
    #expect(f.settings.knownApps == ["a", "b"])
    #expect(f.visible("a", "b", "c") == icons)
    #expect(!f.settings.hasSearchedOverflow)

    f.menuBar.obstacle = nil
    await finder(f, icons: icons).search()
    #expect(f.settings.knownApps == ["a", "b", "c"])
    #expect(f.settings.hasSearchedOverflow)
  }

  @Test("Revealing during a search stops it, so that no icon stays hidden")
  func revealDuringSearch() async {
    let icons = ["a", "b", "c", "d", "e"]
    let f = Fixture(running: Set(icons), hidden: ["a"])
    f.controller.hide()
    var rounds = 0
    let finder = IconFinder(
      settings: f.settings, controller: f.controller, scan: menuBar(f, icons: icons),
      sleep: { _ in
        rounds += 1
        f.controller.reveal()
        #expect(f.visible("a", "b", "c", "d", "e") == icons)
      })
    await finder.search()
    #expect(rounds == 1)
    #expect(f.visible("a", "b", "c", "d", "e") == icons)
    #expect(!f.settings.hasSearchedOverflow)
  }

  @Test("A failure during a scan ends the search and stays on screen")
  func failureDuringScan() async {
    let icons = ["a", "b", "c", "d", "e"]
    let f = Fixture(running: Set(icons), hidden: [])
    let look = menuBar(f, icons: icons)
    var scans = 0
    let finder = IconFinder(
      settings: f.settings, controller: f.controller,
      scan: {
        let scan = await look()
        scans += 1
        if scans == 2 {
          // An app starts during the scan, and macOS refuses the new list.
          f.menuBar.answer = .reject(.rejected("no"))
          f.controller.runningAppsChanged(to: Set(icons + ["new"]))
          f.menuBar.answer = .accept
        }
        return scan
      }, sleep: { _ in })
    await finder.search()
    #expect(f.controller.failure == .rejected("no"))
    #expect(f.visible("a", "b", "c", "d", "e") == icons)
    #expect(!f.settings.hasSearchedOverflow)
  }

  @Test("Opening Settings after a failure keeps the message and hides nothing")
  func automaticSearchAfterFailure() async {
    let icons = ["a", "b", "c"]
    let f = Fixture(running: Set(icons), hidden: ["a"])
    f.menuBar.answer = .reject(.rejected("no"))
    f.controller.hide()
    f.menuBar.answer = .accept
    await finder(f, icons: icons).findIcons()
    #expect(f.controller.failure == .rejected("no"))
    #expect(f.menuBar.requests.count == 1)
    #expect(f.settings.knownApps == ["a", "b"])

    await finder(f, icons: icons).search()
    #expect(f.controller.failure == nil)
    #expect(f.settings.knownApps == Set(icons))
  }

  @Test("The overflow is searched automatically until that has worked once")
  func automaticSearch() async {
    let icons = ["a", "b", "c"]
    let f = Fixture(running: Set(icons), hidden: [])
    await finder(f, icons: icons).findIcons()
    #expect(f.settings.knownApps == Set(icons))
    let requests = f.menuBar.requests.count
    await finder(f, icons: icons).findIcons()
    #expect(f.menuBar.requests.count == requests)
  }

  @Test("A search that may not look for an overflow is not complete")
  func unknownOverflow() async {
    let f = Fixture(hidden: [])
    await IconFinder(
      settings: f.settings, controller: f.controller,
      scan: { MenuBarScan(iconOwners: ["a"], hasOverflow: nil) }, sleep: { _ in }
    ).search()
    #expect(f.settings.knownApps == ["a"])
    #expect(!f.settings.hasSearchedOverflow)
  }

  @Test("A search that loses permission halfway is not complete")
  func losesPermission() async {
    let icons = ["a", "b", "c"]
    let f = Fixture(running: Set(icons), hidden: [])
    let look = menuBar(f, icons: icons)
    var scans = 0
    let finder = IconFinder(
      settings: f.settings, controller: f.controller,
      scan: {
        scans += 1
        return scans == 1 ? await look() : nil
      }, sleep: { _ in })
    await finder.search()
    #expect(!f.settings.hasSearchedOverflow)
    #expect(!f.controller.isRestricting)
  }

  @Test("A search reports that macOS never answered")
  func searchTimesOut() async {
    let icons = ["a", "b", "c"]
    let f = Fixture(running: Set(icons), hidden: [])
    f.menuBar.answer = .wait
    let finder = IconFinder(
      settings: f.settings, controller: f.controller, scan: menuBar(f, icons: icons),
      sleep: { _ in f.scheduler.advance(by: 1) })
    await finder.search()
    #expect(f.controller.failure == .timedOut)
    #expect(!f.settings.hasSearchedOverflow)
    #expect(f.visible("a", "b", "c") == icons)
  }

  @Test("Changes nothing without permission to read the menu bar")
  func noPermission() async {
    let f = Fixture(hidden: [])
    await IconFinder(settings: f.settings, controller: f.controller, scan: { nil }).search()
    #expect(f.settings.knownApps.isEmpty)
    #expect(!f.settings.hasSearchedOverflow)
  }
}
