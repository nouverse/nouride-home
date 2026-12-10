import XCTest
@testable import NourideHomeRules

final class LinkPolicySpecTests: XCTestCase {
  func testTheLinksTheDashboardSendsAreTheSpecs() throws {
    let spec = try Spec.fixture("link-policy.json")
    XCTAssertEqual(LinkPolicy.home, spec["home"] as? String)
    XCTAssertEqual(LinkPolicy.pageBack, spec["page_back"] as? String)
    XCTAssertEqual(LinkPolicy.userAgentMark, spec["user_agent_mark"] as? String)
  }

  func testWhichPagesAreNouridesOwn() throws {
    for one in try Spec.cases(Spec.fixture("link-policy.json"), "in_app") {
      let got = LinkPolicy.inApp(try Spec.string(one, "url"), origin: try Spec.string(one, "origin"))
      XCTAssertEqual(got, (Spec.expected(one) as? NSNumber)?.boolValue, "\(one)")
    }
  }

  func testWhereEachLinkGoes() throws {
    for one in try Spec.cases(Spec.fixture("link-policy.json"), "link") {
      let got = LinkPolicy.link(try Spec.string(one, "url"), mainFrame: try Spec.flag(one, "main_frame"), origin: try Spec.string(one, "origin"))
      XCTAssertEqual(got.rawValue, Spec.expected(one) as? String, "\(one)")
    }
  }

  func testWhenBackStaysInsideTheDashboard() throws {
    for one in try Spec.cases(Spec.fixture("link-policy.json"), "back_inside") {
      let history = try XCTUnwrap(one["history"] as? [String])
      let got = LinkPolicy.backInside(history: history, current: try Spec.number(one, "current"), origin: try Spec.string(one, "origin"))
      XCTAssertEqual(got, (Spec.expected(one) as? NSNumber)?.boolValue, "\(one)")
    }
  }

  func testWhatBackAndBackToNourideHomeDo() throws {
    let spec = try Spec.fixture("link-policy.json")
    for one in try Spec.cases(spec, "back") {
      let history = try XCTUnwrap(one["history"] as? [String])
      let got = LinkPolicy.back(
        history: history, current: try Spec.number(one, "current"), dashboardShown: try Spec.flag(one, "dashboard_shown"),
        origin: try Spec.string(one, "origin"))
      XCTAssertEqual(got.rawValue, Spec.expected(one) as? String, "\(one)")
    }
    for one in try Spec.cases(spec, "leave") {
      XCTAssertEqual(LinkPolicy.leave(dashboardShown: try Spec.flag(one, "dashboard_shown")).rawValue, Spec.expected(one) as? String, "\(one)")
    }
  }

  func testWhichFailedLoadIsNourideNotAnswering() throws {
    for one in try Spec.cases(Spec.fixture("link-policy.json"), "unreachable") {
      let got = LinkPolicy.unreachable(mainFrame: try Spec.flag(one, "main_frame"), url: try Spec.string(one, "url"), origin: try Spec.string(one, "origin"))
      XCTAssertEqual(got, (Spec.expected(one) as? NSNumber)?.boolValue, "\(one)")
    }
  }
}
