import NourideHomeRules
import SwiftUI

/// Home: one card and one button for the Nouride on the other computer, by what its `/health` last answered
/// (`RemoteState`, `spec/remote-state.md`). It is asked as the screen opens, when the app comes back to the front, and
/// on Try again. Open shows the dashboard over this screen.
struct HomeScreen: View {
  let base: String
  let changeAddress: () -> Void

  @State private var reply: Reply?
  @State private var askedAgain = false
  @State private var dashboard = false
  @Environment(\.scenePhase) private var phase

  var body: some View {
    let look = RemoteState.look(reply: reply, askedAgain: askedAgain)
    VStack(spacing: 16) {
      HStack(spacing: 12) {
        CatDisc(size: 44)
        Text(Words.home).font(Typeface.heading(26)).foregroundColor(Palette.ink)
        Spacer()
      }
      VStack(spacing: 12) {
        Cat(pose: look.mascot, height: 170)
        Text(Words.title(look.words))
          .font(Typeface.heading(22))
          .foregroundColor(Palette.ink)
          .multilineTextAlignment(.center)
        Text(Words.body(look.words))
          .font(Typeface.text(15))
          .foregroundColor(Palette.muted)
          .multilineTextAlignment(.center)
        Text(RemoteHost.shown(base))
          .font(Typeface.mono(14))
          .foregroundColor(Palette.place)
          .lineLimit(1)
          .truncationMode(.middle)
          .padding(.horizontal, 14)
          .padding(.vertical, 8)
          .background(Capsule().fill(Palette.placeSoft))
        if look.busy {
          ProgressView().tint(Palette.progress).frame(height: 56)
        }
        if let word = Words.button(look.action) {
          Button(word) { press(look.action) }.buttonStyle(MainButton())
        }
      }
      .card(LinearGradient(colors: [Palette.mood(look.tone), Palette.surface, Palette.brandSoft], startPoint: .leading, endPoint: .trailing))
      Button(Words.changeAddress, action: changeAddress).buttonStyle(QuietButton())
      Text(Words.version(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""))
        .font(Typeface.text(13))
        .foregroundColor(Palette.muted)
    }
    .page()
    .task { await ask() }
    .onChange(of: phase) { now in
      if now == .active && !dashboard { Task { @MainActor in await ask() } }
    }
    .fullScreenCover(isPresented: $dashboard, onDismiss: { Task { @MainActor in await ask() } }) {
      DashboardScreen(base: base, leave: { dashboard = false })
    }
  }

  private func press(_ action: Action) {
    switch action {
    case .open: dashboard = true
    case .retry: Task { @MainActor in await askAgain() }
    case .none: break
    }
  }

  @MainActor
  private func ask() async {
    let health = await Health.ask(base)
    // Try again is out and has its own answer on the way: the card says it is reconnecting until that one is in.
    if askedAgain { return }
    reply = RemoteReply.of(httpCode: health.code, status: health.status)
  }

  /// Try again: the card says it is reconnecting for a second at the least, so an answer that comes at once (no
  /// network fails at once) never looks as if nothing happened.
  @MainActor
  private func askAgain() async {
    askedAgain = true
    let started = Date()
    let health = await Health.ask(base)
    let left = Double(RemoteState.askedAgainShownMs) / 1000 - Date().timeIntervalSince(started)
    if left > 0 { try? await Task.sleep(nanoseconds: UInt64(left * 1_000_000_000)) }
    reply = RemoteReply.of(httpCode: health.code, status: health.status)
    askedAgain = false
  }
}
