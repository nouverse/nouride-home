import Foundation
import NourideHomeRules

/// One question to the other computer's `/health`: the code it answered with, 0 when nothing answered, and what
/// Nouride said of itself when the body is Nouride's own.
enum Health {
  /// Long enough for a tunnel on a slow connection, short enough that a wrong address is said soon.
  private static let seconds: TimeInterval = 8

  /// With no cookie and no cache: the question is whether that computer answers now.
  private static let session = URLSession(configuration: .ephemeral)

  static func ask(_ base: String) async -> (code: Int, status: String?) {
    let address = RemoteReply.healthUrl(base)
    guard RemoteHost.opens(address), let url = URL(string: address) else { return (0, nil) }
    let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: seconds)
    do {
      let (data, response) = try await session.data(for: request)
      guard let http = response as? HTTPURLResponse else { return (0, nil) }
      return (http.statusCode, RemoteReply.status(of: String(decoding: data.prefix(65_536), as: UTF8.self)))
    } catch {
      return (0, nil)
    }
  }
}
