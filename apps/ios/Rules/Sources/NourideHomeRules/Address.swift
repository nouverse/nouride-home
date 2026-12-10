/// An address read strictly, part by part, as `java.net.URI` reads one for the Android app: nothing is mended. What a
/// browser would quietly fix (a space, a backslash, a half-written `%`) is no address here, so the three apps agree on
/// what a person typed. Written by hand, not on Foundation's `URL`, which reads differently from one system and one
/// version to the next.
struct Address {
  /// Lower-cased.
  let scheme: String
  /// As written, an IPv6 address in its brackets; nil when the address names no machine the strict way (no authority,
  /// a name with a character no host has, a port that is not a number).
  let host: String?
  /// The port as written; nil when none is.
  let port: Int?
  /// As written, never decoded. Empty for an address that is not a path on a machine (`about:blank`, `blob:…`).
  let path: String
  let query: String?
  let fragment: String?
  /// What follows the scheme of an address that is not a path on a machine: `blob:`'s own address.
  let rest: String?

  /// Never in an address: what a strict parser refuses and a browser mends.
  private static let never: Set<Unicode.Scalar> = ["\\", "<", ">", "\"", "{", "}", "|", "^", "`"]

  init?(_ text: String) {
    let scalars = Array(text.unicodeScalars)
    for (i, c) in scalars.enumerated() {
      if c.value <= 0x20 || c.value == 0x7f || Address.never.contains(c) || c.properties.isWhitespace { return nil }
      if c == "%" {
        guard i + 2 < scalars.count, Address.hex(scalars[i + 1]), Address.hex(scalars[i + 2]) else { return nil }
      }
    }
    guard let colon = scalars.firstIndex(of: ":"), colon > 0 else { return nil }
    let name = scalars[..<colon]
    guard Address.letter(name[0]), name.allSatisfy({ Address.letter($0) || Address.digit($0) || $0 == "+" || $0 == "-" || $0 == "." }) else {
      return nil
    }
    scheme = String(String.UnicodeScalarView(name)).lowercased()
    var after = Array(scalars[(colon + 1)...])
    if after.isEmpty { return nil }

    if let hash = after.firstIndex(of: "#") {
      let tail = after[(hash + 1)...]
      if tail.contains("#") { return nil }
      fragment = String(String.UnicodeScalarView(tail))
      after = Array(after[..<hash])
    } else {
      fragment = nil
    }

    guard after.first == "/" else {
      // Not a path on a machine: everything after the scheme is the address's own business.
      if after.isEmpty { return nil }
      rest = String(String.UnicodeScalarView(after))
      host = nil
      port = nil
      path = ""
      query = nil
      return
    }
    rest = nil

    if let mark = after.firstIndex(of: "?") {
      query = String(String.UnicodeScalarView(after[(mark + 1)...]))
      after = Array(after[..<mark])
    } else {
      query = nil
    }

    guard after.count >= 2, after[1] == "/" else {
      host = nil
      port = nil
      path = String(String.UnicodeScalarView(after))
      if path.contains("[") || path.contains("]") { return nil }
      return
    }
    let body = after[2...]
    let slash = body.firstIndex(of: "/") ?? body.endIndex
    let authority = Array(body[..<slash])
    path = String(String.UnicodeScalarView(body[slash...]))
    if authority.isEmpty || path.contains("[") || path.contains("]") { return nil }
    let machine = Address.machine(authority)
    host = machine.0
    port = machine.1
  }

  /// The machine and the port of what stands between `//` and the path, a name and password in front left out. Both
  /// nil when it is not a machine's name the strict way.
  private static func machine(_ authority: [Unicode.Scalar]) -> (String?, Int?) {
    var named = authority[...]
    if let at = named.lastIndex(of: "@") { named = named[(at + 1)...] }
    var hostPart = named
    var portPart: ArraySlice<Unicode.Scalar>?
    if named.first == "[" {
      guard let close = named.firstIndex(of: "]") else { return (nil, nil) }
      hostPart = named[...close]
      let tail = named[(close + 1)...]
      if !tail.isEmpty {
        guard tail.first == ":" else { return (nil, nil) }
        portPart = tail.dropFirst()
      }
    } else if let colon = named.lastIndex(of: ":") {
      hostPart = named[..<colon]
      portPart = named[(colon + 1)...]
    }
    var port: Int?
    if let digits = portPart, !digits.isEmpty {
      guard digits.count <= 9, digits.allSatisfy(digit), let number = Int(String(String.UnicodeScalarView(digits))) else { return (nil, nil) }
      port = number
    }
    let host = String(String.UnicodeScalarView(hostPart))
    if hostPart.first == "[" { return (host, port) }
    return isName(hostPart) ? (host, port) : (nil, nil)
  }

  /// A machine's name: labels of letters, digits and hyphens with dots between, none empty, none starting or ending
  /// with a hyphen; one dot may end it. Four numbers with dots are an IPv4 address, whose own rule is `RemoteHost`'s.
  private static func isName(_ host: ArraySlice<Unicode.Scalar>) -> Bool {
    if host.isEmpty { return false }
    var labels = host.split(separator: ".", omittingEmptySubsequences: false)
    if labels.count > 1, labels.last?.isEmpty == true { labels.removeLast() }
    for label in labels {
      guard let first = label.first, let last = label.last, first != "-", last != "-" else { return false }
      guard label.allSatisfy({ letter($0) || digit($0) || $0 == "-" }) else { return false }
    }
    if host.allSatisfy({ digit($0) || $0 == "." }) { return true }
    // The last label of a name starts with a letter: `nouride.example.123` is no name, and `127.1` no address.
    guard let top = labels.last?.first else { return false }
    return letter(top)
  }

  static func letter(_ c: Unicode.Scalar) -> Bool { (c >= "a" && c <= "z") || (c >= "A" && c <= "Z") }

  static func digit(_ c: Unicode.Scalar) -> Bool { c >= "0" && c <= "9" }

  static func hex(_ c: Unicode.Scalar) -> Bool { digit(c) || (c >= "a" && c <= "f") || (c >= "A" && c <= "F") }

  /// Scheme, machine in lower case and port, the scheme's own written or not: how a browser tells two origins apart.
  var origin: String? {
    guard let host = host?.lowercased() else { return nil }
    let own: Int
    switch scheme {
    case "https": own = 443
    case "http": own = 80
    default:
      guard let port = port else { return nil }
      return "\(scheme)://\(host):\(port)"
    }
    return "\(scheme)://\(host):\(port ?? own)"
  }
}
