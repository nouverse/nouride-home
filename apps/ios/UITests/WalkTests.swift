import XCTest

/// The app walked as a person uses it, in the simulator, against the stand-in Nouride (`e2e/stand-in.py`): the address
/// screen, Home, the dashboard and each kind of link in it. A still of each screen is kept in the folder `SHOTS` names.
///
/// Not walked: the swipe from the screen's edge. A test's drag is not taken for one by the simulator (from the very
/// edge, from a point inside it, fast or after a longer press: the page under it got the touch each time), so what
/// the swipe does is held by the rule that switches it on (`LinkPolicy.backInside`) and has to be seen on an iPhone.
///
/// `STAND_IN` is the stand-in's address on this machine, `OFF` the address of the one that answers as a tunnel whose
/// computer is off, and `PRIVATE` the stand-in at this machine's addresses on a private network and in a tailnet's
/// range, with commas between: the run sets them and `SHOTS` (`TEST_RUNNER_…`).
final class WalkTests: XCTestCase {
  private let app = XCUIApplication()
  private let given = ProcessInfo.processInfo.environment

  private var standIn: String { given["STAND_IN"] ?? "127.0.0.1:18254" }

  private var off: String { given["OFF"] ?? "127.0.0.1:18255" }

  override func setUp() {
    continueAfterFailure = false
  }

  /// The app as it opens with `address` kept from before; "/" is no address, so the app opens as it does the first
  /// time. (An argument `-key value` is read by `UserDefaults` before what the app kept.)
  private func open(address: String) {
    app.launchArguments = ["-address", address]
    app.launch()
  }

  private func shot(_ name: String) {
    guard let folder = given["SHOTS"] else { return }
    try? FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
    try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: folder).appendingPathComponent("\(name).png"))
  }

  /// Waits for `element`; when it never comes, what is on screen instead is kept beside the stills.
  private func see(_ element: XCUIElement, within seconds: TimeInterval = 20, file: StaticString = #filePath, line: UInt = #line) {
    if element.waitForExistence(timeout: seconds) { return }
    shot("failed-line-\(line)")
    if let folder = given["SHOTS"] {
      try? app.debugDescription.write(toFile: "\(folder)/failed-line-\(line).txt", atomically: true, encoding: .utf8)
    }
    XCTFail("not on screen: \(element)", file: file, line: line)
  }

  private func gone(_ element: XCUIElement, within seconds: TimeInterval = 20, file: StaticString = #filePath, line: UInt = #line) {
    let leaves = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: element)
    if XCTWaiter().wait(for: [leaves], timeout: seconds) == .completed { return }
    shot("failed-line-\(line)")
    XCTFail("still on screen: \(element)", file: file, line: line)
  }

  /// `text` in place of what the field holds: the cursor to the field's end first, then a delete for each character.
  private func type(_ text: String, into field: XCUIElement) {
    field.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.5)).tap()
    // A new simulator's keyboard first shows its own tip in place of the keys.
    let tip = app.buttons["Continue"]
    if tip.waitForExistence(timeout: 2) { tip.tap() }
    let written = (field.value as? String).flatMap { $0 == field.placeholderValue ? nil : $0 } ?? ""
    field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: written.count) + text)
  }

  private func openDashboard() {
    see(app.staticTexts["Nouride is running"])
    app.buttons["Open Nouride"].tap()
    see(app.webViews.staticTexts["Stand-in dashboard"])
  }

  func testTheAddressScreenHomeAndTheDashboard() {
    open(address: "/")
    see(app.staticTexts["Nouride on another computer"])
    see(app.staticTexts["Type the address you open it at."])
    shot("01-address")

    // Over the internet, http is refused, in its own sentence.
    let field = app.textFields["address"]
    type("http://nouride.example.com", into: field)
    app.buttons["Connect"].tap()
    see(app.staticTexts["Over the internet Nouride Home only opens https:// addresses: your password would travel unencrypted."])
    shot("02-public-http-refused")

    // A private address is taken bare, and said to be unencrypted as it is typed.
    type(standIn, into: field)
    see(app.staticTexts["Not encrypted: use this on your own network or your tailnet."])
    shot("03-private-address-typed")
    app.buttons["Connect"].tap()

    see(app.staticTexts["Nouride is running"])
    see(app.staticTexts[standIn])
    shot("04-home")

    app.buttons["Open Nouride"].tap()
    see(app.webViews.staticTexts["Stand-in dashboard"])
    // The dashboard reads the app's mark in the user agent.
    see(app.webViews.staticTexts["Inside Nouride Home"])
    shot("05-dashboard")

    // The dashboard's Back: a page back, and at the first page the one question.
    app.webViews.links["Agents"].tap()
    see(app.webViews.staticTexts["Agents page"])
    app.webViews.links["Back"].tap()
    see(app.webViews.staticTexts["Stand-in dashboard"])
    app.webViews.links["Back"].tap()
    see(app.alerts["Go back to Nouride Home?"])
    shot("06-leave-question")
    app.alerts.buttons["Stay"].tap()
    see(app.webViews.staticTexts["Stand-in dashboard"])

    // A file the dashboard hands over to keep goes to the share sheet.
    app.webViews.links["Download notes.txt"].tap()
    let sheet = app.descendants(matching: .any).matching(NSPredicate(format: "identifier == 'ActivityListView' OR identifier == 'UIActivityContentView' OR label == 'Save to Files'")).firstMatch
    see(sheet)
    // The sheet is in the tree before it is drawn: the still waits for one of its actions to take a tap.
    let action = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Save to Files' OR label == 'Copy'")).firstMatch
    see(action)
    let drawn = expectation(for: NSPredicate(format: "isHittable == true"), evaluatedWith: action)
    if XCTWaiter().wait(for: [drawn], timeout: 20) != .completed { XCTFail("the share sheet was never drawn") }
    shot("07-download-share-sheet")
    let close = app.buttons["Close"]
    if close.exists { close.tap() } else { app.swipeDown(velocity: .fast) }
    gone(sheet)

    // "Back to Nouride Home" asks at once, and Go back is Home.
    app.webViews.links["Back to Nouride Home"].tap()
    see(app.alerts["Go back to Nouride Home?"])
    app.alerts.buttons["Go back"].tap()
    see(app.buttons["Open Nouride"])
    see(app.staticTexts["Nouride is running"])

    // A PDF the dashboard opens in a new tab is drawn in the page, under a Back of the app's own: the page has none.
    openDashboard()
    gone(app.buttons["file-back"], within: 2)
    app.webViews.links["Open report.pdf"].tap()
    see(app.buttons["file-back"])
    gone(app.webViews.staticTexts["Stand-in dashboard"])
    shot("08-pdf")
    // Back is the dashboard again, and the bar goes with the file. WebKit does not describe a page it brings back
    // after a PDF to a test (the still shows it, the elements are not there), so the bar going is what is checked.
    app.buttons["file-back"].tap()
    gone(app.buttons["file-back"])
    shot("09-back-from-the-pdf")
  }

  func testALinkOutsideNourideOpensInSafari() {
    open(address: "http://\(standIn)")
    openDashboard()
    let link = app.webViews.links["Another site"]
    see(link)
    link.tap()
    // Safari's first opening in a new simulator is slow, and a CI simulator has once dropped the first tap while
    // Safari was still being set up: a second tap is given before the long wait.
    let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
    if !safari.wait(for: .runningForeground, timeout: 30), app.state == .runningForeground {
      link.tap()
    }
    if !safari.wait(for: .runningForeground, timeout: 90) {
      shot("failed-safari")
      XCTFail("Safari did not open")
    }
    // And the dashboard is where it was.
    app.activate()
    see(app.webViews.staticTexts["Stand-in dashboard"])
  }

  func testAComputerThatDoesNotAnswer() {
    // A tunnel whose computer is off: it answers, late, and not as Nouride.
    open(address: "http://\(off)")
    see(app.staticTexts["Nouride isn't answering"])
    XCTAssertFalse(app.buttons["Open Nouride"].exists)
    shot("10-not-answering")

    // Try again says it is reconnecting, with no button, until the new answer is in.
    app.buttons["Try again"].tap()
    see(app.staticTexts["Reconnecting to Nouride"], within: 4)
    XCTAssertFalse(app.buttons["Try again"].exists)
    XCTAssertFalse(app.buttons["Open Nouride"].exists)
    shot("11-reconnecting")
    see(app.staticTexts["Nouride isn't answering"])

    // Change address is the address screen, filled with the address as it is typed, and Cancel changes nothing.
    app.buttons["Change address"].tap()
    see(app.buttons["Cancel"])
    XCTAssertEqual(app.textFields["address"].value as? String, off)
    shot("12-change-address")
    app.buttons["Cancel"].tap()
    see(app.staticTexts["Nouride isn't answering"])
  }

  /// Plain HTTP is let through by iOS itself on a private network and in a tailnet's range, for the app's own question
  /// to `/health` and for the web view.
  func testPlainHttpOnAPrivateNetworkAndATailnet() throws {
    let addresses = (given["PRIVATE"] ?? "").split(separator: ",").map(String.init)
    XCTAssertFalse(addresses.isEmpty, "PRIVATE names no address")
    for (index, address) in addresses.enumerated() {
      open(address: "http://\(address)")
      see(app.staticTexts[address])
      openDashboard()
      shot("13-private-address-\(index + 1)")
      app.terminate()
    }
  }
}
