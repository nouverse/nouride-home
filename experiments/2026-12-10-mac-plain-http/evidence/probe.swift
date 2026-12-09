// Asks each address once with URLSession and prints the status or the error's code: -1022 is App Transport Security
// refusing the load before any connection is made.
import Foundation
let group = DispatchGroup()
let config = URLSessionConfiguration.ephemeral
config.timeoutIntervalForRequest = 6
let session = URLSession(configuration: config)
for text in CommandLine.arguments.dropFirst() {
  guard let url = URL(string: text) else { continue }
  group.enter()
  session.dataTask(with: url) { _, response, error in
    if let error = error as NSError? {
      print(text, "error", error.code)
    } else {
      print(text, "status", (response as? HTTPURLResponse)?.statusCode ?? -1)
    }
    group.leave()
  }.resume()
}
group.wait()
