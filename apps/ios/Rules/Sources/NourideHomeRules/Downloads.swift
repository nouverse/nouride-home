/// A file the dashboard hands its screen to keep (System → Files, a chat's attachment, "Download all"): whether the
/// app takes it, and the name it is handed on under (`spec/downloads.md`, whose cases the Android and desktop apps pass
/// too). An iPhone has no Downloads folder an app writes to: the file goes to the share sheet, where the person says
/// where it is kept, so the number a second copy gets is not this app's to give.
public enum Downloads {
  public enum Source: String {
    /// Nouride's own file, or a `blob:` the dashboard made: fetched with the dashboard's session.
    case save
    /// Another machine's: Safari's to fetch, so the dashboard's session never goes there.
    case outside
    /// Nothing to keep: a `blob:` of another origin, `data:`, `file:`, `javascript:`.
    case refused
  }

  /// The name of a file when nothing else names it.
  public static let fallback = "download"

  /// Long enough for any name a person gives a file; a server's longer one is cut before its extension.
  private static let maxScalars = 200

  /// Refused in a name by a phone's shared storage and other systems: each becomes `_`.
  private static let unsafe: Set<Unicode.Scalar> = ["/", "\\", ":", "*", "?", "\"", "<", ">", "|"]

  /// The compressions a `.tar` is wrapped in: `logs.tar.gz` keeps `.tar.gz` when its name is cut.
  private static let tarWraps: Set<String> = ["gz", "bz2", "xz", "zst"]

  /// Whether `url` is kept, sent to Safari or refused, for the dashboard at `origin`.
  public static func source(_ url: String, origin: String) -> Source {
    guard let target = Address(url), let home = Address(origin)?.origin else { return .refused }
    switch target.scheme {
    case "http", "https":
      return target.origin == home ? .save : .outside
    case "blob":
      // A blob's address is the origin that made it, then its id.
      return target.rest.flatMap { Address($0) }?.origin == home ? .save : .refused
    default:
      return .refused
    }
  }

  /// The name a download is handed on under: the page's own name for it, the server's, the URL's, or `fallback`, made
  /// safe.
  public static func name(given: String?, disposition: String?, url: String) -> String {
    if let given = given, !given.isEmpty { return safe(given) }
    return safe(disposition.flatMap(fromDisposition) ?? fromUrl(url) ?? "")
  }

  /// The file name in a `Content-Disposition`: its `filename*` (RFC 5987, UTF-8) first, then its `filename`.
  static func fromDisposition(_ value: String) -> String? {
    let all = params(value)
    var star: String?
    if let coded = all.first(where: { $0.0 == "filename*" })?.1 {
      let parts = coded.split(separator: "'", maxSplits: 2, omittingEmptySubsequences: false)
      if parts.count == 3, parts[0].lowercased() == "utf-8" { star = percentDecode(String(parts[2])) }
    }
    guard let name = star ?? all.first(where: { $0.0 == "filename" })?.1, !name.isEmpty else { return nil }
    return name
  }

  /// `name` as a file of its own: never a path, never hidden, nothing a file system refuses.
  static func safe(_ name: String) -> String {
    var cleaned: [Unicode.Scalar] = []
    for c in name.unicodeScalars {
      if c.value < 0x20 || (c.value >= 0x7f && c.value <= 0x9f) { continue }
      cleaned.append(unsafe.contains(c) ? "_" : c)
    }
    let edge = { (c: Unicode.Scalar) in c == "." || c.properties.isWhitespace }
    var trimmed = cleaned[...]
    while let first = trimmed.first, edge(first) { trimmed.removeFirst() }
    while let last = trimmed.last, edge(last) { trimmed.removeLast() }
    if trimmed.isEmpty { return fallback }
    if trimmed.count <= maxScalars { return text(trimmed) }
    let (stem, ext) = splitExtension(Array(trimmed))
    let keep = Swift.max(maxScalars - ext.count, 0)
    return text(stem.prefix(keep)) + text(ext[...])
  }

  /// The last part of an http(s) URL's path, percent-decoded. A `blob:`'s is a random id, never a name.
  private static func fromUrl(_ url: String) -> String? {
    guard let address = Address(url), address.scheme == "http" || address.scheme == "https" else { return nil }
    guard let last = address.path.split(separator: "/", omittingEmptySubsequences: false).last, !last.isEmpty else { return nil }
    return percentDecode(String(last))
  }

  /// The name before its extension, and the extension with its dot (`.tar.gz` as one), or empty.
  private static func splitExtension(_ name: [Unicode.Scalar]) -> ([Unicode.Scalar], [Unicode.Scalar]) {
    guard let dot = name.lastIndex(of: "."), dot > 0 else { return (name, []) }
    let stem = Array(name[..<dot])
    let tar = Array(".tar".unicodeScalars)
    if tarWraps.contains(text(name[(dot + 1)...])), stem.count > tar.count, Array(stem.suffix(tar.count)) == tar {
      let cut = stem.count - tar.count
      return (Array(name[..<cut]), Array(name[cut...]))
    }
    return (stem, Array(name[dot...]))
  }

  /// A header's `; key=value` parameters, keys lower-cased, a quoted value read with its `\` escapes and its `;`.
  private static func params(_ value: String) -> [(String, String)] {
    let v = Array(value.unicodeScalars)
    var out: [(String, String)] = []
    guard let first = v.firstIndex(of: ";") else { return out }
    var i = first + 1
    while i < v.count {
      let keyEnd = v[i...].firstIndex(where: { $0 == "=" || $0 == ";" }) ?? v.count
      let key = text(trim(v[i..<keyEnd])).lowercased()
      i = keyEnd + 1
      if keyEnd < v.count, v[keyEnd] == ";" {
        if !key.isEmpty { out.append((key, "")) }
        continue
      }
      while i < v.count, v[i].properties.isWhitespace { i += 1 }
      var read: [Unicode.Scalar] = []
      if i < v.count, v[i] == "\"" {
        i += 1
        while i < v.count {
          let c = v[i]
          i += 1
          if c == "\\" {
            if i < v.count {
              read.append(v[i])
              i += 1
            }
          } else if c == "\"" {
            break
          } else {
            read.append(c)
          }
        }
        i = i < v.count ? (v[i...].firstIndex(of: ";").map { $0 + 1 } ?? v.count) : v.count
      } else {
        let start = Swift.min(i, v.count)
        let next = v[start...].firstIndex(of: ";") ?? v.count
        read = Array(trim(v[start..<next]))
        i = next + 1
      }
      if !key.isEmpty { out.append((key, text(read[...]))) }
    }
    return out
  }

  /// `%xx` read as UTF-8 bytes; a `%` not followed by two hex digits, or bytes that are not UTF-8, kept as written.
  private static func percentDecode(_ coded: String) -> String {
    let bytes = Array(coded.utf8)
    var out: [UInt8] = []
    var i = 0
    while i < bytes.count {
      if bytes[i] == UInt8(ascii: "%"), i + 2 < bytes.count, let high = hex(bytes[i + 1]), let low = hex(bytes[i + 2]) {
        out.append(high * 16 + low)
        i += 3
        continue
      }
      out.append(bytes[i])
      i += 1
    }
    var decoded = String.UnicodeScalarView()
    var codec = UTF8()
    var rest = out.makeIterator()
    while true {
      switch codec.decode(&rest) {
      case .scalarValue(let scalar): decoded.append(scalar)
      case .emptyInput: return String(decoded)
      case .error: return coded
      }
    }
  }

  private static func hex(_ byte: UInt8) -> UInt8? {
    switch byte {
    case UInt8(ascii: "0")...UInt8(ascii: "9"): return byte - UInt8(ascii: "0")
    case UInt8(ascii: "a")...UInt8(ascii: "f"): return byte - UInt8(ascii: "a") + 10
    case UInt8(ascii: "A")...UInt8(ascii: "F"): return byte - UInt8(ascii: "A") + 10
    default: return nil
    }
  }

  private static func trim(_ part: ArraySlice<Unicode.Scalar>) -> ArraySlice<Unicode.Scalar> {
    var out = part
    while let first = out.first, first.properties.isWhitespace { out.removeFirst() }
    while let last = out.last, last.properties.isWhitespace { out.removeLast() }
    return out
  }

  private static func text(_ scalars: ArraySlice<Unicode.Scalar>) -> String {
    String(String.UnicodeScalarView(scalars))
  }
}
