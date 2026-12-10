import XCTest
@testable import NourideHomeRules

final class RemoteAddressSpecTests: XCTestCase {
  private func asMap(_ read: RemoteHost.Read) -> [String: String] {
    switch read {
    case .address(let base): return ["read": "address", "base": base]
    case .empty: return ["read": "empty"]
    case .plainHttp: return ["read": "plain_http"]
    case .notAnAddress: return ["read": "not_an_address"]
    }
  }

  func testEveryTypedAddressReadsAsTheSpecSays() throws {
    let cases = try Spec.cases(Spec.fixture("remote-address.json"), "read")
    XCTAssertGreaterThanOrEqual(cases.count, 80)
    var wrong: [String] = []
    for one in cases {
      let typed = try Spec.string(one, "typed")
      let want = try XCTUnwrap(Spec.expected(one) as? [String: String])
      let got = asMap(RemoteHost.read(typed))
      if want != got { wrong.append("typed \"\(typed)\": want \(want), got \(got)") }
    }
    XCTAssertEqual(wrong, [])
  }

  func testShownDashboardAndPlainAsTheSpecSays() throws {
    let spec = try Spec.fixture("remote-address.json")
    for one in try Spec.cases(spec, "shown") {
      let base = try Spec.string(one, "base")
      XCTAssertEqual(RemoteHost.shown(base), Spec.expected(one) as? String)
      // What is shown is what the field is filled with: typed again, it is the same address.
      XCTAssertEqual(RemoteHost.base(RemoteHost.shown(base)), base)
    }
    for one in try Spec.cases(spec, "dashboard") {
      XCTAssertEqual(RemoteHost.dashboard(try Spec.string(one, "base")), Spec.expected(one) as? String)
    }
    for one in try Spec.cases(spec, "plain") {
      let base = try Spec.string(one, "base")
      XCTAssertEqual(RemoteHost.plain(base), (Spec.expected(one) as? NSNumber)?.boolValue, base)
    }
  }

  /// The gate every request of the app's asks first: `https` anywhere, `http` only where the address rule takes it.
  func testPlainHttpIsOpenedOnlyOnAPrivateNetwork() {
    for url in [
      "https://nouride.example.com/dashboard/", "http://192.168.0.20:18254/health", "http://10.0.0.7/dashboard/",
      "http://172.16.0.1/", "http://172.31.255.254/", "http://100.64.0.1:18254/", "http://100.127.255.254/",
      "http://127.0.0.1:18254/", "http://localhost:18254/", "http://nouride.local/", "http://[::1]:18254/",
      "http://[fd12:3456::1]/", "HTTP://192.168.0.20/", "blob:https://nouride.example.com/1f0c", "about:blank",
    ] {
      XCTAssertTrue(RemoteHost.opens(url), url)
    }
    for url in [
      "http://nouride.example.com/dashboard/", "http://8.8.8.8/", "http://172.32.0.1/", "http://100.128.0.1/",
      "http://100.63.255.255/", "http://box.tail1234.ts.net/", "http://192.168.0.20.example.com/", "http://127.1/",
      "http://[2001:db8::1]/", "http://", "HTTP://nouride.example.com/", "http:nouride.example.com",
    ] {
      XCTAssertFalse(RemoteHost.opens(url), url)
    }
  }
}
