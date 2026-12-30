import Testing

@testable import SoffitCore

@MainActor
@Suite("Hiding and revealing")
struct VisibilityControllerTests {
  @Test("Hides only the chosen apps")
  func hidesChosenApps() {
    let f = Fixture(hidden: ["a", "b"])
    f.controller.hide()
    #expect(f.visible("a", "b", "c", Fixture.soffit) == ["c", Fixture.soffit])
  }

  @Test("Never hides Soffit, even if saved settings say so")
  func keepsOwnIcon() {
    let f = Fixture(hidden: ["a", Fixture.soffit])
    f.controller.hide()
    #expect(f.visible("a", Fixture.soffit) == [Fixture.soffit])
  }

  @Test("Toggling reveals everything, then hides it again")
  func toggles() {
    let f = Fixture()
    f.controller.toggle()
    #expect(f.visible("a") == [])
    f.controller.toggle()
    #expect(f.visible("a", "b", "c") == ["a", "b", "c"])
    #expect(!f.controller.isRestricting)
    f.controller.toggle()
    #expect(f.visible("a") == [])
  }

  @Test("Leaves the menu bar alone when no hidden app is running")
  func noNeedlessRestriction() {
    let f = Fixture(hidden: ["not running"])
    f.controller.hide()
    #expect(f.menuBar.requests.isEmpty)
  }

  @Test("A switch takes effect at once")
  func switches() {
    let f = Fixture(hidden: [])
    f.controller.setHidden(true, app: "b")
    #expect(f.visible("a", "b", "c") == ["a", "c"])
    f.controller.setHidden(true, app: "c")
    #expect(f.visible("a", "b", "c") == ["a"])
    f.controller.setHidden(false, app: "b")
    #expect(f.visible("a", "b", "c") == ["a", "b"])
    f.controller.setHidden(false, app: "c")
    #expect(!f.controller.isRestricting)
  }

  @Test("Applies a new list before it releases the old one")
  func swapsWithoutFlash() {
    let f = Fixture()
    f.controller.hide()
    var newListWasApplied = false
    f.menuBar.requests[0].onInvalidate = { newListWasApplied = f.menuBar.requests[1].isApplied }
    f.controller.setHidden(true, app: "b")
    #expect(newListWasApplied)
    #expect(f.menuBar.requests[0].isInvalidated)
    #expect(f.menuBar.applied.count == 1)
  }

  @Test("Pausing shows the icons and resuming hides them, without a reveal")
  func pauses() {
    let f = Fixture()
    f.controller.hide()
    f.controller.setPaused(true)
    #expect(f.visible("a") == ["a"])
    #expect(f.controller.isHiding)
    f.controller.setPaused(false)
    #expect(f.visible("a") == [])
  }

  @Test("Stopping makes every icon visible for good")
  func stops() {
    let f = Fixture()
    f.controller.hide()
    f.controller.reveal()
    f.controller.stop()
    f.scheduler.advance(by: 60)
    #expect(f.visible("a") == ["a"])
  }
}

@MainActor
@Suite("Apps starting and quitting")
struct RunningAppsTests {
  @Test("An app that starts while icons are hidden gets its icon")
  func newAppIsAllowed() {
    let f = Fixture()
    f.controller.hide()
    #expect(!f.menuBar.isVisible("new"))
    f.controller.runningAppsChanged(to: ["a", "b", "c", "new", Fixture.soffit])
    #expect(f.visible("a", "new") == ["new"])
  }

  @Test("A hidden app that starts later is hidden")
  func hiddenAppStartsLater() {
    let f = Fixture(running: ["b"])
    f.controller.hide()
    #expect(!f.controller.isRestricting)
    f.controller.runningAppsChanged(to: ["a", "b"])
    #expect(f.visible("a", "b") == ["b"])
  }

  @Test("Does not ask macOS again when an allowed app quits and returns")
  func quitAndReturn() {
    let f = Fixture()
    f.controller.hide()
    f.controller.runningAppsChanged(to: ["a", "b"])
    f.controller.runningAppsChanged(to: ["a", "b", "c"])
    #expect(f.menuBar.requests.count == 1)
    #expect(f.visible("b", "c") == ["b", "c"])
  }

  @Test("Releases the menu bar when the last hidden app quits")
  func lastHiddenAppQuits() {
    let f = Fixture()
    f.controller.hide()
    f.controller.runningAppsChanged(to: ["b", "c"])
    #expect(!f.controller.isRestricting)
  }

  @Test("Apps that start while icons are shown do not hide anything")
  func startsWhileShown() {
    let f = Fixture()
    f.controller.hide()
    f.controller.reveal()
    f.controller.runningAppsChanged(to: ["a", "b", "c", "new"])
    #expect(f.visible("a", "new") == ["a", "new"])
  }
}

@MainActor
@Suite("Hiding again after a delay")
struct RehideTests {
  @Test("Hides again once the delay has passed, and not before")
  func hidesAfterDelay() {
    let f = Fixture()
    f.settings.rehideDelay = 10
    f.controller.hide()
    f.controller.reveal()
    f.scheduler.advance(by: 9)
    #expect(f.visible("a") == ["a"])
    f.scheduler.advance(by: 1)
    #expect(f.visible("a") == [])
  }

  @Test("Stays revealed when the delay is off")
  func never() {
    let f = Fixture()
    f.settings.rehideDelay = nil
    f.controller.reveal()
    f.scheduler.advance(by: 3600)
    #expect(f.visible("a") == ["a"])
  }

  @Test("Waits while the user is using the menu bar")
  func waitsForUser() {
    let f = Fixture()
    f.settings.rehideDelay = 5
    f.controller.reveal()
    f.isMenuBarInUse = true
    f.scheduler.advance(by: 20)
    #expect(f.visible("a") == ["a"])
    f.isMenuBarInUse = false
    f.scheduler.advance(by: 1)
    #expect(f.visible("a") == [])
  }

  @Test("A second reveal starts the delay over")
  func restarts() {
    let f = Fixture()
    f.settings.rehideDelay = 10
    f.controller.reveal()
    f.scheduler.advance(by: 8)
    f.controller.hide()
    f.controller.reveal()
    f.scheduler.advance(by: 8)
    #expect(f.visible("a") == ["a"])
    f.scheduler.advance(by: 2)
    #expect(f.visible("a") == [])
  }

  @Test("A new delay applies to icons that are already shown")
  func changesDelay() {
    let f = Fixture()
    f.settings.rehideDelay = nil
    f.controller.reveal()
    f.controller.setRehideDelay(5)
    f.scheduler.advance(by: 5)
    #expect(f.visible("a") == [])
  }

  @Test("Does nothing when no app is chosen")
  func nothingChosen() {
    let f = Fixture(hidden: [])
    f.controller.reveal()
    f.scheduler.advance(by: 60)
    #expect(!f.controller.isHiding)
  }
}

@MainActor
@Suite("Failures leave every icon visible")
struct FailureTests {
  private func expectAllVisible(
    _ f: Fixture, _ failure: HidingFailure, sourceLocation: SourceLocation = #_sourceLocation
  ) {
    #expect(f.visible("a", "b", "c") == ["a", "b", "c"], sourceLocation: sourceLocation)
    #expect(f.controller.failure == failure, sourceLocation: sourceLocation)
    #expect(!f.controller.isHiding, sourceLocation: sourceLocation)
  }

  @Test(
    "macOS no longer has the private API",
    arguments: [
      HidingFailure.unsupportedSystem, .outsideApplications,
    ])
  func obstacle(_ failure: HidingFailure) {
    let f = Fixture()
    f.menuBar.obstacle = failure
    f.controller.hide()
    expectAllVisible(f, failure)
    #expect(f.menuBar.requests.isEmpty)
  }

  @Test("The restriction cannot be created")
  func creationFails() {
    let f = Fixture()
    f.menuBar.creationFailure = .unsupportedSystem
    f.controller.hide()
    expectAllVisible(f, .unsupportedSystem)
  }

  @Test("macOS refuses the first restriction")
  func rejected() {
    let f = Fixture()
    f.menuBar.answer = .reject(.rejected("no"))
    f.controller.hide()
    expectAllVisible(f, .rejected("no"))
  }

  @Test("macOS refuses a later restriction, so the earlier one goes too")
  func laterRejected() {
    let f = Fixture()
    f.controller.hide()
    f.menuBar.answer = .reject(.rejected("no"))
    f.controller.setHidden(true, app: "b")
    expectAllVisible(f, .rejected("no"))
  }

  @Test("macOS never answers, and its late answer hides nothing")
  func timesOut() {
    let f = Fixture()
    f.menuBar.answer = .wait
    f.controller.hide()
    f.scheduler.advance(by: 3)
    expectAllVisible(f, .timedOut)
    f.menuBar.requests[0].finish(nil)
    expectAllVisible(f, .timedOut)
  }

  @Test("macOS never answers a later restriction, so the earlier one goes too")
  func laterTimesOut() {
    let f = Fixture()
    f.controller.hide()
    f.menuBar.answer = .wait
    f.controller.setHidden(true, app: "b")
    f.scheduler.advance(by: 3)
    expectAllVisible(f, .timedOut)
  }

  @Test("Revealing wins over a request that macOS is still working on")
  func revealWhilePending() {
    let f = Fixture()
    f.menuBar.answer = .wait
    f.controller.hide()
    f.controller.reveal()
    f.menuBar.requests[0].finish(nil)
    #expect(f.visible("a") == ["a"])
    #expect(f.controller.failure == nil)
  }

  @Test("Tells the app once, does not retry alone, and works when asked again")
  func recovers() {
    let f = Fixture()
    var reports = 0
    f.controller.onFailure = { reports += 1 }
    f.menuBar.obstacle = .unsupportedSystem
    f.controller.hide()
    f.scheduler.advance(by: 3600)
    f.controller.runningAppsChanged(to: ["a", "b", "c", "d"])
    #expect(reports == 1)
    f.menuBar.obstacle = nil
    f.controller.toggle()
    #expect(f.visible("a") == [])
    #expect(f.controller.failure == nil)
  }
}
