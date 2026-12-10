/// The address of a Nouride that runs on another computer, which is the only Nouride an iPhone opens: a computer at
/// home reached through a Cloudflare tunnel, a machine on the same Wi-Fi or the same tailnet, or any other machine with
/// an HTTPS address in front of it (`spec/remote-address.md`, whose cases the Android and desktop apps pass too).
///
/// A person is handed that address once and types it, so what is taken is generous: with or without a scheme, with a
/// port, or the dashboard's own address pasted out of a chat. With no scheme, a private address is `http` (a Nouride on
/// the same network has no certificate) and any other name `https`. `http` is taken to a private address only: over the
/// internet a dashboard is a login, and a password on the wire. `opens` is the gate for everything the app asks itself.
public enum RemoteHost {
  /// The dashboard's own path. A pasted dashboard address becomes the machine it is on.
  private static let dashboardPath = "/dashboard"

  /// Long enough for a tunnel's own name, short enough that nothing else is in there.
  private static let max = 200

  /// What a person typed, read: an address to open, or why it cannot be one, each with its own sentence on screen.
  public enum Read: Equatable {
    case address(String)
    /// Nothing typed.
    case empty
    /// `http://` to a machine that is not on a private network: said on its own, as `https://` is what fixes it.
    case plainHttp
    /// A space inside, another scheme, a query or a fragment, a path that is not the dashboard's.
    case notAnAddress
  }

  /// The base URL of the Nouride at `typed`, or why there is none.
  public static func read(_ typed: String) -> Read {
    let text = trimmed(typed)
    if text.isEmpty { return .empty }
    if text.utf16.count > max || text.unicodeScalars.contains(where: { $0.properties.isWhitespace }) { return .notAnAddress }
    let bare = !text.contains("://")
    guard let address = Address(bare ? "https://\(text)" : text) else { return .notAnAddress }
    let given = address.scheme
    guard given == "http" || given == "https" else { return .notAnAddress }
    guard let host = host(address) else { return .notAnAddress }
    let isPrivate = isPrivate(host)
    if given == "http" && !isPrivate { return .plainHttp }
    let scheme = bare && isPrivate ? "http" : given
    let path = address.path.hasSuffix("/") ? String(address.path.dropLast()) : address.path
    if !path.isEmpty && path != dashboardPath { return .notAnAddress }
    if address.query != nil || address.fragment != nil { return .notAnAddress }
    if let port = address.port, !(1...65535).contains(port) { return .notAnAddress }
    // A scheme's own port is dropped: kept, the origin would not match the links the dashboard writes (`LinkPolicy`).
    let own = scheme == "http" ? 80 : 443
    let port = address.port.flatMap { $0 == own ? nil : ":\($0)" } ?? ""
    return .address("\(scheme)://\(host)\(port)")
  }

  /// The base URL of the Nouride at `typed`, or nil when it cannot be one.
  public static func base(_ typed: String) -> String? {
    if case .address(let base) = read(typed) { return base }
    return nil
  }

  /// How an address is shown to a person, and what the field is filled with: the shortest thing they can type that
  /// reads as this address again. That is the address without its scheme, unless the scheme is not the one a bare
  /// address would be given (`https://` to a private address).
  public static func shown(_ base: String) -> String {
    guard let cut = base.range(of: "://") else { return base }
    let bare = String(base[cut.upperBound...])
    return self.base(bare) == base ? bare : base
  }

  /// Whether an address is opened unencrypted, which the address screen says under the field as it is typed.
  public static func plain(_ base: String) -> Bool { base.hasPrefix("http://") }

  /// The dashboard at that machine, which is what this app opens: the same path as a device's own Nouride.
  public static func dashboard(_ base: String) -> String { "\(base)\(dashboardPath)/" }

  /// Whether the app may ask `url` over the network at all: `https` anywhere, `http` only on a private network or this
  /// device. The question to the other computer's `/health`, the dashboard's every page and a download each ask this
  /// first. What is not `http` (a `blob:` or `data:` the page made itself) never reaches the network.
  public static func opens(_ url: String) -> Bool {
    guard url.lowercased().hasPrefix("http:") else { return true }
    guard let address = Address(url), let host = host(address) else { return false }
    return isPrivate(host)
  }

  /// The machine's name or address, lower-cased, an IPv6 address in its shortest form and in brackets; nil for what is
  /// no host. An IPv4 address is four plain numbers: what a browser would read as one (`127.1`, `010.0.0.1`) is another
  /// machine than the one typed.
  private static func host(_ address: Address) -> String? {
    guard let host = address.host?.lowercased(), !host.isEmpty else { return nil }
    if host.hasPrefix("[") {
      guard host.hasSuffix("]"), let groups = ipv6(String(host.dropFirst().dropLast())) else { return nil }
      return "[\(shortest(groups))]"
    }
    if host.unicodeScalars.allSatisfy({ Address.digit($0) || $0 == "." }) && ipv4(host) == nil { return nil }
    return host
  }

  /// Whether `host` is on a private network, where `http` is taken: the same network (10/8, 172.16/12, 192.168/16), a
  /// tailnet (100.64/10), this device (127/8, `localhost`, `::1`), a name the local network gives (`.local`), and
  /// IPv6's own private ranges (fc00::/7, fe80::/10).
  private static func isPrivate(_ host: String) -> Bool {
    if host.hasPrefix("[") {
      guard let groups = ipv6(String(host.dropFirst().dropLast())) else { return false }
      let loopback = groups.dropLast().allSatisfy { $0 == 0 } && groups.last == 1
      return loopback || groups[0] & 0xfe00 == 0xfc00 || groups[0] & 0xffc0 == 0xfe80
    }
    if let ip = ipv4(host) {
      let (a, b) = (ip[0], ip[1])
      return a == 10 || a == 127 || (a == 172 && (16...31).contains(b)) || (a == 192 && b == 168) || (a == 100 && (64...127).contains(b))
    }
    return host == "localhost" || (host.hasSuffix(".local") && host.count > ".local".count)
  }

  /// Four numbers of 0 to 255 with dots between, none written with a leading zero; nil for anything else.
  private static func ipv4(_ host: String) -> [Int]? {
    let parts = host.split(separator: ".", omittingEmptySubsequences: false)
    guard parts.count == 4 else { return nil }
    var numbers: [Int] = []
    for part in parts {
      let digits = part.unicodeScalars
      guard !digits.isEmpty, digits.count <= 3, digits.allSatisfy(Address.digit), !(digits.count > 1 && digits.first == "0") else { return nil }
      guard let number = Int(part), number <= 255 else { return nil }
      numbers.append(number)
    }
    return numbers
  }

  /// An IPv6 address as its eight groups, an IPv4 tail included; nil for what is not one (a zone, a ninth group).
  private static func ipv6(_ text: String) -> [Int]? {
    let halves = text.components(separatedBy: "::")
    if halves.count > 2 { return nil }
    guard let head = groups(halves[0]) else { return nil }
    if halves.count == 1 { return head.count == 8 ? head : nil }
    guard let tail = groups(halves[1]) else { return nil }
    let gap = 8 - head.count - tail.count
    return gap < 1 ? nil : head + Array(repeating: 0, count: gap) + tail
  }

  private static func groups(_ text: String) -> [Int]? {
    if text.isEmpty { return [] }
    let parts = text.split(separator: ":", omittingEmptySubsequences: false)
    var out: [Int] = []
    for (i, part) in parts.enumerated() {
      if i == parts.count - 1 && part.contains(".") {
        guard let ip = ipv4(String(part)) else { return nil }
        out.append(ip[0] << 8 | ip[1])
        out.append(ip[2] << 8 | ip[3])
      } else {
        guard !part.isEmpty, part.unicodeScalars.count <= 4, part.unicodeScalars.allSatisfy(Address.hex), let group = Int(part, radix: 16) else { return nil }
        out.append(group)
      }
    }
    return out
  }

  /// RFC 5952's form, which the other apps write too: lower case, the longest run of two or more zeros as `::`.
  private static func shortest(_ groups: [Int]) -> String {
    var best = -1
    var length = 0
    var i = 0
    while i < groups.count {
      if groups[i] != 0 {
        i += 1
        continue
      }
      var end = i
      while end < groups.count && groups[end] == 0 { end += 1 }
      if end - i > length && end - i >= 2 {
        best = i
        length = end - i
      }
      i = end
    }
    let written = { (part: ArraySlice<Int>) in part.map { String($0, radix: 16) }.joined(separator: ":") }
    if best == -1 { return written(groups[...]) }
    return "\(written(groups[..<best]))::\(written(groups[(best + length)...]))"
  }

  /// Without the spaces around it, as a person's paste has them.
  private static func trimmed(_ text: String) -> String {
    var scalars = Substring(text).unicodeScalars
    while let first = scalars.first, first.properties.isWhitespace { scalars.removeFirst() }
    while let last = scalars.last, last.properties.isWhitespace { scalars.removeLast() }
    return String(scalars)
  }
}
