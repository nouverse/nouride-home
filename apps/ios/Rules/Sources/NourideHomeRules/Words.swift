/// Every sentence the app says, in its one place for words: English only, whatever language the iPhone is set to, and
/// the same sentences as the Android and desktop apps where they say the same thing (`WordsTests` holds them to the
/// Android app's).
public enum Words {
  public static let appName = "Nouride Home"

  // The address screen.
  public static let whereAskTitle = "Nouride on another computer"
  public static let whereAskBody = "Type the address you open it at."
  public static let whereAddressHint = "nouride.example.com"
  public static let whereConnect = "Connect"
  public static let whereChecking = "Checking…"
  public static let cancel = "Cancel"
  public static let whereEmpty = "Type the address first."
  public static let wherePlainHttp = "Over the internet Nouride Home only opens https:// addresses: your password would travel unencrypted."
  public static let whereNotEncrypted = "Not encrypted: use this on your own network or your tailnet."
  public static let whereNotAnAddress = "That doesn't look like an address. It looks like nouride.example.com."
  public static let whereUnreachable = "Nouride Home can't reach that address. Check it, and that the other computer is on, then try again."

  // Home.
  public static let home = "Home"
  public static let actionOpen = "Open Nouride"
  public static let actionRetry = "Try again"
  public static let changeAddress = "Change address"
  public static let remoteTitle = "Nouride is on another computer"
  public static let remoteCheckingBody = "Checking that it answers."
  public static let remoteRunningTitle = "Nouride is running"
  public static let remoteRunningBody = "It runs on another computer. This phone opens it."
  public static let remoteUnsureBody = "Open it to sign in."
  public static let remoteDownTitle = "Nouride isn't answering"
  public static let remoteDownBody = "Check that the other computer is on and online, then try again."
  public static let remoteReconnectingTitle = "Reconnecting to Nouride"
  public static let remoteReconnectingBody = "Checking that the other computer answers."

  // The dashboard.
  public static let dashboardOpening = "Opening Nouride…"
  public static let dashboardUnreachableTitle = "Nouride isn't answering"
  public static let dashboardUnreachableBody = "Check that the other computer is on and online, then try again."
  public static let backToHome = "Back to Nouride Home"
  /// Over a file the web view draws, which has no Back of the dashboard's.
  public static let back = "Back"
  public static let leaveDashboardTitle = "Go back to Nouride Home?"
  public static let leaveDashboardBody = "Nouride keeps running and your agents keep answering. Tap Open Nouride on Home to come back."
  public static let leaveDashboard = "Go back"
  public static let stay = "Stay"

  /// `name` is the file's.
  public static func downloadStarted(_ name: String) -> String { "Downloading \(name)." }

  public static func downloadFailed(_ name: String) -> String { "\(name) didn't download. Try again." }

  /// `version` is the app's own.
  public static func version(_ version: String) -> String { "Nouride Home \(version)" }

  /// What iOS shows the first time the app reaches a computer on the same Wi-Fi, under its own question.
  public static let localNetworkReason = "Nouride Home opens the Nouride that runs on a computer on your Wi-Fi."

  /// The title of Home's card for each of its states.
  public static func title(_ words: RemoteWords) -> String {
    switch words {
    case .checking, .unsure: return remoteTitle
    case .running: return remoteRunningTitle
    case .down: return remoteDownTitle
    case .reconnecting: return remoteReconnectingTitle
    }
  }

  /// The sentence under it.
  public static func body(_ words: RemoteWords) -> String {
    switch words {
    case .checking: return remoteCheckingBody
    case .running: return remoteRunningBody
    case .unsure: return remoteUnsureBody
    case .down: return remoteDownBody
    case .reconnecting: return remoteReconnectingBody
    }
  }

  /// The button's word, nil when the card has none.
  public static func button(_ action: Action) -> String? {
    switch action {
    case .open: return actionOpen
    case .retry: return actionRetry
    case .none: return nil
    }
  }
}

/// What the address screen does with what was typed and with the one check after it.
public enum AddressForm {
  /// The sentence under the field for what cannot be an address, each with what to do; nil when it can be one.
  public static func refusal(_ read: RemoteHost.Read) -> String? {
    switch read {
    case .address: return nil
    case .empty: return Words.whereEmpty
    case .plainHttp: return Words.wherePlainHttp
    case .notAnAddress: return Words.whereNotAnAddress
    }
  }

  /// The line under the field while what is typed is an address opened unencrypted: said as it is typed, in the page's
  /// own muted words, since it is something to know and not something wrong. Nil for anything else.
  public static func note(_ read: RemoteHost.Read) -> String? {
    if case .address(let base) = read, RemoteHost.plain(base) { return Words.whereNotEncrypted }
    return nil
  }

  /// Whether the address answered the one check before it is taken. Any HTTP answer is, even a page in front of Nouride
  /// or a tunnel whose computer is off: Home says how that computer is. No answer at all (a name that does not exist, a
  /// computer that cannot be reached) is not, as a typo is the likeliest cause.
  public static func answered(httpCode: Int) -> Bool { httpCode != 0 }
}
