import XCTest
@testable import NourideHomeRules

/// The strict reader under every rule that takes an address: what a browser would quietly mend is no address, as it is
/// none to the Android app's `java.net.URI`.
final class AddressTests: XCTestCase {
  func testAnAddressIsReadPartByPart() throws {
    let address = try XCTUnwrap(Address("HTTPS://user:secret@Nouride.Example.com:8443/dashboard/agents?tab=1#top"))
    XCTAssertEqual(address.scheme, "https")
    XCTAssertEqual(address.host, "Nouride.Example.com")
    XCTAssertEqual(address.port, 8443)
    XCTAssertEqual(address.path, "/dashboard/agents")
    XCTAssertEqual(address.query, "tab=1")
    XCTAssertEqual(address.fragment, "top")
    XCTAssertEqual(address.origin, "https://nouride.example.com:8443")
  }

  func testAnOriginHasItsSchemesOwnPortWrittenOrNot() {
    XCTAssertEqual(Address("https://nouride.example.com/")?.origin, "https://nouride.example.com:443")
    XCTAssertEqual(Address("https://nouride.example.com:443")?.origin, "https://nouride.example.com:443")
    XCTAssertEqual(Address("http://192.168.0.20")?.origin, "http://192.168.0.20:80")
    XCTAssertEqual(Address("http://[::1]:18254/dashboard/")?.origin, "http://[::1]:18254")
    XCTAssertNil(Address("ftp://nouride.example.com/")?.origin)
    XCTAssertNil(Address("about:blank")?.origin)
  }

  func testWhatIsNotAPathOnAMachineKeepsItsOwnAddress() {
    XCTAssertEqual(Address("blob:https://nouride.example.com/1f0c")?.rest, "https://nouride.example.com/1f0c")
    XCTAssertNil(Address("blob:https://nouride.example.com/1f0c")?.host)
    XCTAssertEqual(Address("about:blank")?.rest, "blank")
  }

  func testNothingIsMended() {
    for text in [
      "", "nouride.example.com", "://nouride.example.com", "1http://nouride.example.com", "https:",
      "https://nouride.example.com/a b", "https://nouride.example.com/a\tb", "https://nouride.example.com\\dashboard",
      "https://nouride.example.com/a|b", "https://nouride.example.com/a^b", "https://nouride.example.com/{a}",
      "https://nouride.example.com/<a>", "https://nouride.example.com/a\"b", "https://nouride.example.com/a`b",
      "https://nouride.example.com/100%", "https://nouride.example.com/%zz", "https://nouride.example.com/#a#b",
      "https:///dashboard", "https://nouride.example.com/a[1]",
    ] {
      XCTAssertNil(Address(text), text)
    }
  }

  func testAMachineIsNamedTheStrictWay() {
    for text in [
      "https://nouride_home.example.com/", "https://-nouride.example.com/", "https://nouride..example.com/",
      "https://nouride.example.com:port/", "https://nouride.example.com:1234567890/", "https://[::1/",
      "https://[::1]8443/", "https://nouride.example.123/",
    ] {
      XCTAssertNil(Address(text)?.host, text)
    }
    XCTAssertEqual(Address("https://nouride.example.com./")?.host, "nouride.example.com.")
    XCTAssertEqual(Address("http://192.168.0.20:18254")?.host, "192.168.0.20")
  }
}
