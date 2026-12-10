import NourideHomeRules
import SwiftUI

/// "Nouride on another computer": the one field a person types the address into, and Connect, which asks that address
/// once before taking it, as a typo is the likeliest reason nothing answers. What is wrong is said under the field, in
/// its own sentence (`AddressForm`, `spec/remote-address.md`).
struct AddressScreen: View {
  @ObservedObject var place: Place
  /// Back to Home with nothing changed; nil the first time, when there is no Home to go back to.
  let cancel: (() -> Void)?
  let done: () -> Void

  @State private var typed: String
  @State private var refusal: String?
  @State private var checking = false
  @FocusState private var typing: Bool

  init(place: Place, cancel: (() -> Void)?, done: @escaping () -> Void) {
    self.place = place
    self.cancel = cancel
    self.done = done
    _typed = State(initialValue: place.address.map(RemoteHost.shown) ?? "")
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack(spacing: 12) {
        CatDisc(size: 44)
        Text(Words.whereAskTitle).font(Typeface.heading(24)).foregroundColor(Palette.ink)
      }
      VStack(alignment: .leading, spacing: 14) {
        Text(Words.whereAskBody).font(Typeface.text(16)).foregroundColor(Palette.ink)
        TextField(Words.whereAddressHint, text: $typed)
          .font(Typeface.mono(17))
          .foregroundColor(Palette.ink)
          .keyboardType(.URL)
          .textInputAutocapitalization(.never)
          .autocorrectionDisabled()
          .submitLabel(.go)
          .focused($typing)
          .onSubmit(connect)
          .padding(14)
          .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Palette.background))
          .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Palette.line, lineWidth: 1))
          .accessibilityIdentifier("address")
        if let refusal = refusal {
          Text(refusal).font(Typeface.text(14)).foregroundColor(Palette.warn)
        } else if let note = AddressForm.note(RemoteHost.read(typed)) {
          Text(note).font(Typeface.text(14)).foregroundColor(Palette.muted)
        }
        Button(checking ? Words.whereChecking : Words.whereConnect, action: connect)
          .buttonStyle(MainButton())
          .disabled(checking)
        if let cancel = cancel {
          Button(Words.cancel, action: cancel).buttonStyle(QuietButton())
        }
      }
      .card(Palette.surface)
    }
    .page()
    .onChange(of: typed) { _ in refusal = nil }
    .onAppear { typing = true }
  }

  private func connect() {
    if checking { return }
    let read = RemoteHost.read(typed)
    guard case .address(let base) = read else {
      refusal = AddressForm.refusal(read)
      return
    }
    checking = true
    Task { @MainActor in
      let health = await Health.ask(base)
      checking = false
      if AddressForm.answered(httpCode: health.code) {
        place.take(base)
        done()
      } else {
        refusal = Words.whereUnreachable
      }
    }
  }
}
