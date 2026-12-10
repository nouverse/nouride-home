import Foundation
import XCTest

/// The behaviour the apps share, as the cases in the repository's `spec/fixtures/`, which the Android and the desktop
/// suites read too. A case's `ios` answer, when there is one, is where this app differs from the others today.
enum Spec {
  /// The repository's `spec/`, five folders up from this file.
  static let folder: URL = {
    var url = URL(fileURLWithPath: #filePath)
    for _ in 0..<6 { url.deleteLastPathComponent() }
    return url.appendingPathComponent("spec")
  }()

  static func fixture(_ name: String) throws -> [String: Any] {
    let data = try Data(contentsOf: folder.appendingPathComponent("fixtures/\(name)"))
    return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any], "\(name) is not an object")
  }

  static func cases(_ fixture: [String: Any], _ key: String) throws -> [[String: Any]] {
    let all = try XCTUnwrap(fixture[key] as? [[String: Any]], "no cases under \(key)")
    XCTAssertFalse(all.isEmpty, "no cases under \(key)")
    return all
  }

  static func expected(_ one: [String: Any]) -> Any? { one["ios"] ?? one["expect"] }

  /// A value of a case that may be left out or null.
  static func text(_ one: [String: Any], _ key: String) -> String? { one[key] as? String }

  static func string(_ one: [String: Any], _ key: String) throws -> String {
    try XCTUnwrap(one[key] as? String, "\(key) of \(one)")
  }

  static func flag(_ one: [String: Any], _ key: String) throws -> Bool {
    try XCTUnwrap((one[key] as? NSNumber)?.boolValue, "\(key) of \(one)")
  }

  static func number(_ one: [String: Any], _ key: String) throws -> Int {
    try XCTUnwrap((one[key] as? NSNumber)?.intValue, "\(key) of \(one)")
  }
}
