import XCTest
@testable import NourideHomeRules

final class RemoteStateSpecTests: XCTestCase {
  func testHomesCardForEveryAnswerAsTheSpecSays() throws {
    let spec = try Spec.fixture("remote-state.json")
    XCTAssertEqual(RemoteState.askedAgainShownMs, (spec["asked_again_shown_ms"] as? NSNumber)?.intValue)
    let states = try Spec.cases(spec, "states")
    XCTAssertGreaterThanOrEqual(states.count, 8)
    for one in states {
      let reply = try Spec.text(one, "reply").map { try XCTUnwrap(Reply(rawValue: $0), $0) }
      let look = RemoteState.look(reply: reply, askedAgain: try Spec.flag(one, "asked_again"))
      let want = try XCTUnwrap(Spec.expected(one) as? [String: Any])
      XCTAssertEqual(look.words.rawValue, want["words"] as? String, "\(one)")
      XCTAssertEqual(look.mascot.rawValue, want["mascot"] as? String, "\(one)")
      XCTAssertEqual(look.tone.rawValue, want["tone"] as? String, "\(one)")
      XCTAssertEqual(look.action.rawValue, want["action"] as? String, "\(one)")
      XCTAssertEqual(look.busy, (want["busy"] as? NSNumber)?.boolValue, "\(one)")
    }
  }

  /// A new state cannot ship without words, and a state with a button names it.
  func testEveryStateHasItsWords() {
    for words in RemoteWords.allCases {
      XCTAssertFalse(Words.title(words).isEmpty, words.rawValue)
      XCTAssertFalse(Words.body(words).isEmpty, words.rawValue)
    }
    XCTAssertEqual(Words.button(.open), "Open Nouride")
    XCTAssertEqual(Words.button(.retry), "Try again")
    XCTAssertNil(Words.button(.none))
  }

  func testWhatTheOtherComputerSaid() {
    XCTAssertEqual(RemoteReply.of(httpCode: 0, status: nil), .down)
    XCTAssertEqual(RemoteReply.of(httpCode: 200, status: "ok"), .answers)
    // Nouride's own body is Nouride answering, whatever the code: starting and shutting down are 503.
    XCTAssertEqual(RemoteReply.of(httpCode: 503, status: "starting"), .answers)
    // A tunnel whose computer is off.
    XCTAssertEqual(RemoteReply.of(httpCode: 502, status: nil), .down)
    XCTAssertEqual(RemoteReply.of(httpCode: 530, status: nil), .down)
    // A sign-in page in front of it.
    XCTAssertEqual(RemoteReply.of(httpCode: 200, status: nil), .unsure)
    XCTAssertEqual(RemoteReply.of(httpCode: 302, status: nil), .unsure)
    XCTAssertEqual(RemoteReply.of(httpCode: 403, status: nil), .unsure)
    XCTAssertEqual(RemoteReply.healthUrl("https://nouride.example.com"), "https://nouride.example.com/health")
  }

  func testHealthIsReadFromNouridesOwnBody() {
    XCTAssertEqual(RemoteReply.status(of: #"{"status":"ok","version":"0.8.63"}"#), "ok")
    XCTAssertEqual(RemoteReply.status(of: #"{ "version": "0.8.63", "status" : "starting" }"#), "starting")
    XCTAssertNil(RemoteReply.status(of: "<html><title>Sign in</title></html>"))
    XCTAssertNil(RemoteReply.status(of: #"{"status":""}"#))
    XCTAssertNil(RemoteReply.status(of: #"{"status":3}"#))
    XCTAssertNil(RemoteReply.status(of: #"["status","ok"]"#))
    XCTAssertNil(RemoteReply.status(of: ""))
  }
}
