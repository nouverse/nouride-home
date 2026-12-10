import XCTest
@testable import NourideHomeRules

final class DownloadsSpecTests: XCTestCase {
  func testWhichDownloadsAreKeptAsTheSpecSays() throws {
    var wrong: [String] = []
    for one in try Spec.cases(Spec.fixture("downloads.json"), "source") {
      let got = Downloads.source(try Spec.string(one, "url"), origin: try Spec.string(one, "origin")).rawValue
      if got != Spec.expected(one) as? String { wrong.append("\(one): got \(got)") }
    }
    XCTAssertEqual(wrong, [])
  }

  func testEveryNameAsTheSpecSays() throws {
    var wrong: [String] = []
    for one in try Spec.cases(Spec.fixture("downloads.json"), "name") {
      let got = Downloads.name(given: Spec.text(one, "given"), disposition: Spec.text(one, "disposition"), url: try Spec.string(one, "url"))
      if got != Spec.expected(one) as? String { wrong.append("\(one): got \(got)") }
    }
    XCTAssertEqual(wrong, [])
  }

  /// Only a web address names a file by its last part: a `blob:`'s is a random id, and nothing else is fetched.
  func testOnlyAWebAddressNamesAFile() {
    XCTAssertEqual(Downloads.name(given: nil, disposition: nil, url: "https://nouride.example.com/files/report.pdf"), "report.pdf")
    XCTAssertEqual(Downloads.name(given: nil, disposition: nil, url: "blob:https://nouride.example.com/1f0c"), Downloads.fallback)
    XCTAssertEqual(Downloads.name(given: nil, disposition: nil, url: "ftp://nouride.example.com/files/report.pdf"), Downloads.fallback)
  }
}
