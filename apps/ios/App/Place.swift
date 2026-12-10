import Foundation
import NourideHomeRules

/// Where the person's Nouride is: the address they gave, kept between openings.
final class Place: ObservableObject {
  private static let key = "address"

  /// The base the address rule made of what was typed (`RemoteHost.read`); nil until one is given.
  @Published private(set) var address: String?

  /// Read once, as the app opens, and through the rule again: what it no longer takes is never opened.
  init() {
    address = RemoteHost.base(UserDefaults.standard.string(forKey: Place.key) ?? "")
  }

  func take(_ base: String) {
    address = base
    UserDefaults.standard.set(base, forKey: Place.key)
  }
}
