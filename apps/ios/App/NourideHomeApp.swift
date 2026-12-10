import NourideHomeRules
import SwiftUI

/// Nouride Home on an iPhone: it opens the Nouride that runs on another computer, and runs none itself, as an iPhone
/// cannot keep a server running. So the first screen is the address, and Home is that computer's one card.
@main
struct NourideHomeApp: App {
  @StateObject private var place = Place()

  var body: some Scene {
    WindowGroup {
      Root(place: place)
    }
  }
}

/// The address screen until there is an address, and again when the person changes it; Home after.
struct Root: View {
  @ObservedObject var place: Place
  @State private var changing = false

  var body: some View {
    if let base = place.address, !changing {
      // A new address is a new Home: what the last computer answered says nothing about this one.
      HomeScreen(base: base, changeAddress: { changing = true }).id(base)
    } else {
      AddressScreen(place: place, cancel: place.address == nil ? nil : { changing = false }, done: { changing = false })
    }
  }
}
