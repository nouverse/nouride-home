/// What the dashboard's web view may open itself: Nouride's own pages at the Nouride this app shows, nothing else. Every
/// other link leaves for Safari or the app that owns it: a sign-in page there has the person's own session, and a
/// stranger's page never runs with the dashboard's cookie (`spec/link-policy.md`, the Android app's `LinkPolicy`).
public enum LinkPolicy {
  /// "Back to Nouride Home", which the dashboard draws in its menu and on its pages without a header, only inside this
  /// app.
  public static let home = "nouridehome://home"

  /// Back, the chevron the dashboard draws in a phone's header. Sent only to an app whose mark says 2 or more.
  public static let pageBack = "nouridehome://back"

  /// Added to the web view's user agent, so the dashboard knows it is inside the app and shows those ways back. The
  /// number says which links the app catches: 2 is `home` and `pageBack`. Raised only with the code that catches a new
  /// link.
  public static let userAgentMark = "NourideHome/2"

  /// Where a link the dashboard follows goes. `back` is the header's Back (`back(history:…)`); `leave` is `leave`.
  public enum Link: String {
    case back, leave, here, outside
  }

  public static func link(_ url: String, mainFrame: Bool, origin: String) -> Link {
    if url == pageBack { return .back }
    if url == home { return .leave }
    return !mainFrame || inApp(url, origin: origin) ? .here : .outside
  }

  /// Whether a failed load is Nouride itself not answering, shown as the cat and Try again: the page the web view was
  /// opening, at that Nouride. A picture or a script that failed is the page's.
  public static func unreachable(mainFrame: Bool, url: String, origin: String) -> Bool {
    mainFrame && url != "about:blank" && inApp(url, origin: origin)
  }

  /// Whether Back goes a page back inside the dashboard, as a browser does, rather than leaving it. Only onto an
  /// ordinary page of Nouride's: never onto one a person passes once on the way in (the sign-in, the first password,
  /// the setup), never out of Nouride, never past the first page, and never from one of those pages either: until that
  /// step is done the dashboard sends every other page back to it. `history` is the web view's, oldest first, and
  /// `current` the page on screen.
  public static func backInside(history: [String], current: Int, origin: String) -> Bool {
    guard current >= 1, current - 1 < history.count else { return false }
    let previous = history[current - 1]
    let onScreen = current < history.count ? history[current] : "about:blank"
    return !passedOnce(onScreen) && previous != "about:blank" && inApp(previous, origin: origin) && !passedOnce(previous)
  }

  /// What Back, or "Back to Nouride Home", does on the dashboard's screen.
  public enum Back: String {
    case page, ask, leave
  }

  /// A page back when there is one. Otherwise Back would close the dashboard, so it asks first. Over the cat that says
  /// Nouride is not answering, or while the dashboard is still opening, there is nothing to lose: it leaves.
  public static func back(history: [String], current: Int, dashboardShown: Bool, origin: String) -> Back {
    if !dashboardShown { return .leave }
    return backInside(history: history, current: current, origin: origin) ? .page : .ask
  }

  /// "Back to Nouride Home": it asks first whatever the page, since leaving loses the page a person is on. Over the
  /// cat, or while the dashboard opens, it leaves without asking. Never a page back.
  public static func leave(dashboardShown: Bool) -> Back { dashboardShown ? .ask : .leave }

  /// A dashboard page a person goes through once.
  static func passedOnce(_ url: String) -> Bool {
    guard let address = Address(url) else { return true }
    var page = address.path
    if page.hasPrefix("/dashboard") { page = String(page.dropFirst("/dashboard".count)) }
    while page.hasSuffix("/") { page.removeLast() }
    return once.contains { page == $0 || page.hasPrefix("\($0)/") }
  }

  private static let once = ["/login", "/welcome", "/setup", "/oauth"]

  /// Whether `url` is a page of the Nouride at `origin`: that machine's own scheme, name and port. A page served the
  /// other way on the same name and port is not that dashboard. `localhost` is the loopback under another name, and
  /// nothing else is.
  public static func inApp(_ url: String, origin: String) -> Bool {
    if url == "about:blank" { return true }
    guard let page = Address(url), let here = Address(origin), page.scheme == here.scheme else { return false }
    guard let host = page.host?.lowercased(), let ours = here.host?.lowercased() else { return false }
    if host != ours && !(ours == "127.0.0.1" && host == "localhost") { return false }
    return port(page) == port(here)
  }

  /// The port an address is asked at: the one written, or its scheme's own.
  private static func port(_ address: Address) -> Int? {
    if let port = address.port { return port }
    switch address.scheme {
    case "https": return 443
    case "http": return 80
    default: return nil
    }
  }
}
