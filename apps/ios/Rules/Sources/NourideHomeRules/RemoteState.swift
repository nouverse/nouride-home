import Foundation

/// What the other computer's Nouride said when the app asked its `/health`, in the three answers Home acts on: it
/// answers, it does not, or something stands in front of it that the dashboard's own page will show (a sign-in such as
/// Cloudflare Access).
public enum Reply: String {
  case answers, down, unsure
}

public enum RemoteReply {
  /// `httpCode` is 0 when there was no answer at all (no such name, no connection, no TLS, a timeout): down. So is a
  /// 5xx without Nouride's own body: a tunnel whose computer is off answers 502 or 530 from Cloudflare. Nouride's own
  /// body (`status`, what its `/health` says of itself) is Nouride answering, whatever the code: the dashboard says the
  /// rest.
  public static func of(httpCode: Int, status: String?) -> Reply {
    if httpCode == 0 { return .down }
    if status != nil { return .answers }
    return httpCode >= 500 ? .down : .unsure
  }

  /// The other computer's `/health`, beside its dashboard.
  public static func healthUrl(_ base: String) -> String { "\(base)/health" }

  /// What Nouride's `/health` says of itself (`ok`, `starting`, …), read from the answer's body; nil when the body is
  /// not Nouride's: a sign-in page, a tunnel's own error.
  public static func status(of body: String) -> String? {
    guard let json = try? JSONSerialization.jsonObject(with: Data(body.utf8)) as? [String: Any] else { return nil }
    guard let status = json["status"] as? String, !status.isEmpty else { return nil }
    return status
  }
}

/// The cat's pose, each meaning what it means in the dashboard: waving to greet, riding its scooter while something is
/// on its way, a thumbs up when it went well, sad beside an unplugged cable when nothing answers.
public enum Mascot: String {
  case hello, ride, thumbs, unplugged
}

/// The colour of the card around the cat.
public enum Tone: String {
  case calm, busy, good, warn
}

/// The one big button, or none while the app is asking and there is nothing to press.
public enum Action: String {
  case open, retry, none
}

/// Which sentence the card says: each has a title and a body in `Words`.
public enum RemoteWords: String, CaseIterable {
  case checking = "remote_checking"
  case running = "remote_running"
  case unsure = "remote_unsure"
  case down = "remote_down"
  case reconnecting = "remote_reconnecting"
}

public struct Look: Equatable {
  public let mascot: Mascot
  public let tone: Tone
  public let words: RemoteWords
  public let action: Action
  public let busy: Bool
}

/// What Home's card says about Nouride on another computer (`spec/remote-state.md`).
public enum RemoteState {
  /// Asked again, how long the card says it is reconnecting at the least, in milliseconds, so a quick answer (no
  /// network fails at once) does not look as if Try again did nothing.
  public static let askedAgainShownMs = 1_000

  /// By what the other computer's `/health` said (`reply`, nil before the app has asked), and whether the person asked
  /// again. Open is offered whenever it may work, and only a computer that does not answer at all asks for Try again.
  /// Asked again, the card says it is reconnecting, with no button, until the new answer is in: the last answer, or the
  /// waving cat with Open, read as Nouride running while it was not.
  public static func look(reply: Reply?, askedAgain: Bool) -> Look {
    if askedAgain { return Look(mascot: .ride, tone: .busy, words: .reconnecting, action: .none, busy: true) }
    switch reply {
    case nil: return Look(mascot: .hello, tone: .calm, words: .checking, action: .open, busy: false)
    case .answers?: return Look(mascot: .thumbs, tone: .good, words: .running, action: .open, busy: false)
    case .down?: return Look(mascot: .unplugged, tone: .warn, words: .down, action: .retry, busy: false)
    case .unsure?: return Look(mascot: .hello, tone: .calm, words: .unsure, action: .open, busy: false)
    }
  }
}
