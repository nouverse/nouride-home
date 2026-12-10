import Foundation
import XCTest
@testable import NourideHomeRules

/// The apps say the same thing in the same words: each sentence this app shares with the Android app is read from the
/// Android app's own words and compared, so one cannot be reworded alone.
final class WordsTests: XCTestCase {
  private func android() throws -> [String: String] {
    var url = Spec.folder
    url.deleteLastPathComponent()
    url.appendPathComponent("apps/android/app/src/main/res/values/strings.xml")
    let xml = try String(contentsOf: url, encoding: .utf8)
    let line = try NSRegularExpression(pattern: #"<string name="([a-z_0-9]+)">(.*?)</string>"#)
    var out: [String: String] = [:]
    for match in line.matches(in: xml, range: NSRange(xml.startIndex..., in: xml)) {
      let name = String(xml[try XCTUnwrap(Range(match.range(at: 1), in: xml))])
      let value = String(xml[try XCTUnwrap(Range(match.range(at: 2), in: xml))])
      out[name] = value.replacingOccurrences(of: #"\'"#, with: "'").replacingOccurrences(of: #"\""#, with: "\"")
    }
    return out
  }

  func testTheSharedSentencesAreTheAndroidApps() throws {
    let theirs = try android()
    let shared: [(String, String)] = [
      ("where_ask_title", Words.whereAskTitle), ("where_ask_body", Words.whereAskBody),
      ("where_address_hint", Words.whereAddressHint), ("where_connect", Words.whereConnect),
      ("where_checking", Words.whereChecking), ("cancel", Words.cancel), ("where_empty", Words.whereEmpty),
      ("where_plain_http", Words.wherePlainHttp), ("where_not_encrypted", Words.whereNotEncrypted),
      ("where_not_an_address", Words.whereNotAnAddress), ("where_unreachable", Words.whereUnreachable),
      ("tab_home", Words.home), ("action_open", Words.actionOpen), ("action_retry", Words.actionRetry),
      ("place_change_address", Words.changeAddress), ("remote_title", Words.remoteTitle),
      ("remote_checking_body", Words.remoteCheckingBody), ("running_title", Words.remoteRunningTitle),
      ("remote_running_body", Words.remoteRunningBody), ("remote_unsure_body", Words.remoteUnsureBody),
      ("remote_down_title", Words.remoteDownTitle), ("remote_down_body", Words.remoteDownBody),
      ("remote_reconnecting_title", Words.remoteReconnectingTitle),
      ("remote_reconnecting_body", Words.remoteReconnectingBody), ("dashboard_opening", Words.dashboardOpening),
      ("dashboard_unreachable_title", Words.dashboardUnreachableTitle),
      // An iPhone runs no Nouride of its own, so what does not answer is always the other computer.
      ("remote_down_body", Words.dashboardUnreachableBody), ("signin_back", Words.backToHome),
      ("leave_dashboard_title", Words.leaveDashboardTitle), ("leave_dashboard_body", Words.leaveDashboardBody),
      ("leave_dashboard", Words.leaveDashboard), ("stay", Words.stay),
      ("download_started", Words.downloadStarted("%1$s")), ("download_failed", Words.downloadFailed("%1$s")),
      ("versions_row_app", Words.version("%1$s")),
    ]
    for (name, ours) in shared {
      XCTAssertEqual(ours, theirs[name], name)
    }
  }

  private func infoPlist() throws -> [String: Any] {
    var url = Spec.folder
    url.deleteLastPathComponent()
    url.appendPathComponent("apps/ios/Info.plist")
    let plist = try PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil)
    return try XCTUnwrap(plist as? [String: Any])
  }

  /// The sentence under iOS's own question about the local network is one of the app's words.
  func testTheLocalNetworkQuestionSaysTheAppsOwnSentence() throws {
    XCTAssertEqual(try infoPlist()["NSLocalNetworkUsageDescription"] as? String, Words.localNetworkReason)
  }

  /// iOS is told of plain HTTP as little as the address rule needs: a tailnet's range by name, and nothing that
  /// would let `http://` through to the internet.
  func testPlainHttpIsOpenedToATailnetsRangeAndNothingWider() throws {
    let transport = try XCTUnwrap(try infoPlist()["NSAppTransportSecurity"] as? [String: Any])
    XCTAssertEqual(Array(transport.keys), ["NSExceptionDomains"])
    let domains = try XCTUnwrap(transport["NSExceptionDomains"] as? [String: [String: Any]])
    XCTAssertEqual(Array(domains.keys), ["100.64.0.0/10"])
    XCTAssertEqual(domains["100.64.0.0/10"]?.keys.sorted(), ["NSExceptionAllowsInsecureHTTPLoads"])
  }

  /// The type is the Android app's files: each one the app names is there.
  func testEveryFontTheAppNamesIsAFile() throws {
    let fonts = try XCTUnwrap(try infoPlist()["UIAppFonts"] as? [String])
    XCTAssertEqual(fonts.count, 4)
    var folder = Spec.folder
    folder.deleteLastPathComponent()
    folder.appendPathComponent("apps/android/app/src/main/assets/fonts")
    for font in fonts {
      XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent(font).path), font)
    }
  }

  func testWhatIsWrongWithAnAddressIsSaidInItsOwnSentence() {
    XCTAssertNil(AddressForm.refusal(.address("https://nouride.example.com")))
    XCTAssertEqual(AddressForm.refusal(.empty), Words.whereEmpty)
    XCTAssertEqual(AddressForm.refusal(.plainHttp), Words.wherePlainHttp)
    XCTAssertEqual(AddressForm.refusal(.notAnAddress), Words.whereNotAnAddress)
  }

  func testAnAddressOpenedUnencryptedSaysSoAndNothingElseDoes() {
    XCTAssertEqual(AddressForm.note(RemoteHost.read("192.168.0.20:18254")), Words.whereNotEncrypted)
    XCTAssertEqual(AddressForm.note(RemoteHost.read("http://100.64.0.1:18254")), Words.whereNotEncrypted)
    XCTAssertNil(AddressForm.note(RemoteHost.read("nouride.example.com")))
    XCTAssertNil(AddressForm.note(RemoteHost.read("https://192.168.0.20:8443")))
    XCTAssertNil(AddressForm.note(RemoteHost.read("http://nouride.example.com")))
    XCTAssertNil(AddressForm.note(RemoteHost.read("")))
  }

  func testAnAddressIsTakenOnceAnythingAnswersThere() {
    XCTAssertFalse(AddressForm.answered(httpCode: 0))
    for code in [200, 302, 403, 502, 530] { XCTAssertTrue(AddressForm.answered(httpCode: code), "\(code)") }
  }
}
