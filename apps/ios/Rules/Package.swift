// swift-tools-version:5.9
// The rules the iOS app shares with the Android and desktop apps (spec/), as plain logic with no screen: tested on any
// machine with Swift (`swift test`), against the same cases the other apps' suites read (spec/fixtures).
import PackageDescription

let package = Package(
  name: "NourideHomeRules",
  platforms: [.iOS(.v16), .macOS(.v13)],
  products: [.library(name: "NourideHomeRules", targets: ["NourideHomeRules"])],
  targets: [
    .target(name: "NourideHomeRules"),
    .testTarget(name: "NourideHomeRulesTests", dependencies: ["NourideHomeRules"]),
  ]
)
