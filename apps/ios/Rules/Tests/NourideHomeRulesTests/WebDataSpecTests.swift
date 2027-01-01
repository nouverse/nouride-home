import Foundation
import XCTest

/// What the dashboard keeps in this app's web view stays there: spec/web-data.md, its words in spec/fixtures/web-data.json,
/// which the Android and the desktop's tests read too. A web view cannot run here, so the app's own sources are read.
final class WebDataSpecTests: XCTestCase {
  func testNoSourceClearsWhatTheDashboardKeepsNorKeepsNothingOfIt() throws {
    let spec = try XCTUnwrap(try Spec.fixture("web-data.json")["ios"] as? [String: Any])
    let never = try XCTUnwrap(spec["never"] as? [String])
    XCTAssertFalse(never.isEmpty)
    let app = Spec.folder.deletingLastPathComponent().appendingPathComponent("apps/ios")
    var read: [String] = []
    var found: [String] = []
    for folder in ["App", "Rules/Sources"] {
      let inside = try XCTUnwrap(FileManager.default.enumerator(at: app.appendingPathComponent(folder), includingPropertiesForKeys: nil))
      for case let file as URL in inside where file.pathExtension == "swift" {
        let text = try String(contentsOf: file, encoding: .utf8)
        read.append(file.lastPathComponent)
        found += never.filter { text.contains($0) }.map { "\(file.lastPathComponent): \($0)" }
      }
    }
    // Were the folders moved, this would hold of nothing.
    XCTAssertTrue(read.contains("Dashboard.swift"), "\(read)")
    XCTAssertEqual(found, [])
  }
}
