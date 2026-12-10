import Foundation
import NourideHomeRules
import UIKit
import WebKit

/// A file the dashboard downloaded, waiting in the app's own temporary folder for the share sheet.
struct HandedOn: Identifiable {
  let id = UUID()
  let file: URL
  /// The folder made for this one file, removed with it.
  let folder: URL
}

/// The other computer's dashboard in a web view, with its own sign-in page as the way in: a session there is the
/// person's, and WebKit keeps its cookie between openings.
///
/// Only Nouride's own pages open here (`LinkPolicy`, `spec/link-policy.md`); every other link leaves for Safari or the
/// app that owns it. The user agent says it is the app, so the dashboard draws its two ways out, which arrive as links:
/// Back, a page back as a browser goes and a question at the first page, and "Back to Nouride Home", which asks at
/// once. The swipe from the screen's edge is WebKit's own and is on only while Back would stay inside the dashboard,
/// so it never walks onto the sign-in or out of Nouride.
///
/// A PDF is drawn by WebKit in the page. Such a page has none of the dashboard's own ways out, so while a file is on
/// screen the app draws a bar with Back over it (`file`); the swipe leaves it too. A file the dashboard downloads is
/// fetched with its session into a temporary folder and handed to the share sheet, where the person says where it
/// goes (`spec/downloads.md`): an iPhone has no Downloads folder an app writes to.
final class Dashboard: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate {
  /// The Nouride this screen shows.
  let base: String
  let web: WKWebView

  /// A page of the dashboard's is on screen. Until then the cat stands in for a blank web view.
  @Published private(set) var shown = false
  /// The page Nouride did not answer for, shown as the cat and Try again in place of WebKit's own error.
  @Published private(set) var failed: String?
  /// What is on screen is a file WebKit draws (a PDF, a picture), not a page of the dashboard's: it carries no Back
  /// of its own, so the screen draws one.
  @Published private(set) var file = false
  /// "Go back to Nouride Home?" is on screen.
  @Published var asking = false
  /// The one line about a download, at the bottom of the screen.
  @Published private(set) var line: String?
  /// A downloaded file for the share sheet.
  @Published var share: HandedOn?

  /// Closes this screen.
  var leave: () -> Void = {}

  private struct Running {
    let name: String
    let folder: URL
  }

  private var running: [ObjectIdentifier: Running] = [:]
  /// Downloads a link of the page started, whose name the page may have given (`<a download="…">`).
  private var fromLink: Set<ObjectIdentifier> = []
  /// The addresses that answered the web view with a file and not a page.
  private var files: Set<String> = []
  private var watching: [NSKeyValueObservation] = []

  init(base: String) {
    self.base = base
    let configuration = WKWebViewConfiguration()
    // WebKit's own last word in a user agent, then the mark the dashboard reads.
    configuration.applicationNameForUserAgent = "Mobile/15E148 \(LinkPolicy.userAgentMark)"
    web = WKWebView(frame: .zero, configuration: configuration)
    super.init()
    web.navigationDelegate = self
    web.uiDelegate = self
    web.isOpaque = false
    web.backgroundColor = Palette.ui(0xFAF7F2, 0x1B1A24)
    web.scrollView.backgroundColor = web.backgroundColor
    watching = [
      web.observe(\.url) { [weak self] _, _ in self?.moved() },
      web.observe(\.canGoBack) { [weak self] _, _ in self?.moved() },
    ]
  }

  func open() {
    if web.url == nil { load(RemoteHost.dashboard(base)) }
  }

  /// Try again, over the cat: the page that did not answer, once more.
  func retry() {
    let again = failed ?? RemoteHost.dashboard(base)
    failed = nil
    shown = false
    load(again)
  }

  /// "Go back to Nouride Home?" was answered, or the share sheet closed: nothing of the file is kept.
  func handedOn(_ one: HandedOn) {
    try? FileManager.default.removeItem(at: one.folder)
  }

  private func load(_ address: String) {
    guard RemoteHost.opens(address), let url = URL(string: address) else {
      failed = address
      return
    }
    web.load(URLRequest(url: url))
  }

  // MARK: Links

  func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
    decisionHandler(policy(navigationAction))
  }

  /// A link the page opens in a window of its own (`target="_blank"`, `window.open`): there is one window here, so
  /// Nouride's own page opens in it and anything else leaves.
  func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
    if policy(navigationAction) == .allow { web.load(navigationAction.request) }
    return nil
  }

  private func policy(_ action: WKNavigationAction) -> WKNavigationActionPolicy {
    guard let url = action.request.url?.absoluteString else { return .cancel }
    if action.shouldPerformDownload {
      switch Downloads.source(url, origin: base) {
      case .save: return .download
      case .outside: outside(url)
      case .refused: break
      }
      return .cancel
    }
    switch LinkPolicy.link(url, mainFrame: action.targetFrame?.isMainFrame ?? true, origin: base) {
    case .back:
      back()
      return .cancel
    case .leave:
      act(LinkPolicy.leave(dashboardShown: onScreen))
      return .cancel
    case .outside:
      outside(url)
      return .cancel
    case .here:
      // Plain HTTP is asked only on a private network, whatever the page asks for (`spec/remote-address.md`).
      return RemoteHost.opens(url) ? .allow : .cancel
    }
  }

  /// The dashboard's own Back, the chevron in its header, and the app's over a file.
  func back() {
    act(LinkPolicy.back(history: history, current: web.backForwardList.backList.count, dashboardShown: onScreen, origin: base))
  }

  private func act(_ back: LinkPolicy.Back) {
    switch back {
    case .page: web.goBack()
    case .ask: asking = true
    case .leave: leave()
    }
  }

  private var onScreen: Bool { shown && failed == nil }

  /// The web view's pages, oldest first, up to the one on screen.
  private var history: [String] {
    let list = web.backForwardList
    let current = web.url ?? list.currentItem?.url
    return list.backList.map { $0.url.absoluteString } + (current.map { [$0.absoluteString] } ?? [])
  }

  /// The page on screen changed, by a load or by the dashboard's own router. The swipe from the edge goes a page back
  /// without asking anyone, so it is on only where Back would do the same; and a file gets the app's own Back.
  private func moved() {
    web.allowsBackForwardNavigationGestures = LinkPolicy.backInside(history: history, current: web.backForwardList.backList.count, origin: base)
    let isFile = web.url.map { files.contains($0.absoluteString) } ?? false
    if file != isFile { file = isFile }
  }

  private func outside(_ address: String) {
    guard let url = URL(string: address) else { return }
    UIApplication.shared.open(url)
  }

  // MARK: Pages

  func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
    pageOnScreen()
  }

  func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
    pageOnScreen()
  }

  private func pageOnScreen() {
    guard let url = web.url?.absoluteString, url != "about:blank", LinkPolicy.inApp(url, origin: base) else { return }
    shown = true
    moved()
  }

  func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
    notAnswering(error)
  }

  func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
    notAnswering(error)
  }

  /// WebKit ended the page's process (the phone was short of memory): the page again, not a blank screen.
  func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
    web.reload()
  }

  private func notAnswering(_ error: Error) {
    let error = error as NSError
    // A load the app or the page stopped itself, and a page that became a download, are not Nouride not answering.
    if error.domain != NSURLErrorDomain || error.code == NSURLErrorCancelled { return }
    let url = error.userInfo[NSURLErrorFailingURLStringErrorKey] as? String ?? web.url?.absoluteString ?? RemoteHost.dashboard(base)
    if LinkPolicy.unreachable(mainFrame: true, url: url, origin: base) { failed = url }
  }

  // MARK: Downloads

  /// What the page shows stays a page, a PDF included, which WebKit draws. What the server hands over to be kept, or
  /// WebKit cannot show, is a download.
  func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
    let response = navigationResponse.response
    let disposition = (response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Disposition") ?? ""
    let kept = disposition.lowercased().hasPrefix("attachment") || !navigationResponse.canShowMIMEType
    guard navigationResponse.isForMainFrame, let url = response.url?.absoluteString else { return decisionHandler(.allow) }
    guard kept else {
      let page = ["text/html", "application/xhtml+xml"].contains(response.mimeType?.lowercased() ?? "text/html")
      if page { files.remove(url) } else { files.insert(url) }
      return decisionHandler(.allow)
    }
    decisionHandler(Downloads.source(url, origin: base) == .save ? .download : .cancel)
  }

  func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
    fromLink.insert(ObjectIdentifier(download))
    download.delegate = self
  }

  func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
    download.delegate = self
  }

  func download(_ download: WKDownload, decideDestinationUsing response: URLResponse, suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
    let url = response.url?.absoluteString ?? download.originalRequest?.url?.absoluteString ?? ""
    let given = fromLink.remove(ObjectIdentifier(download)) == nil ? nil : suggestedFilename
    let disposition = (response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Disposition")
    let name = Downloads.name(given: given, disposition: disposition, url: url)
    // A folder of its own, so the file keeps its name whatever was downloaded before it.
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    do {
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    } catch {
      say(Words.downloadFailed(name), passing: true)
      return completionHandler(nil)
    }
    running[ObjectIdentifier(download)] = Running(name: name, folder: folder)
    say(Words.downloadStarted(name), passing: false)
    completionHandler(folder.appendingPathComponent(name))
  }

  func downloadDidFinish(_ download: WKDownload) {
    guard let one = running.removeValue(forKey: ObjectIdentifier(download)) else { return }
    line = nil
    share = HandedOn(file: one.folder.appendingPathComponent(one.name), folder: one.folder)
  }

  /// No part of a file is handed on: what was written is removed, and the line says it did not download.
  func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
    guard let one = running.removeValue(forKey: ObjectIdentifier(download)) else { return }
    try? FileManager.default.removeItem(at: one.folder)
    say(Words.downloadFailed(one.name), passing: true)
  }

  /// One line at the bottom of the screen; `passing` when it has nothing after it to take it away.
  private func say(_ words: String, passing: Bool) {
    line = words
    guard passing else { return }
    Task { @MainActor [weak self] in
      try? await Task.sleep(nanoseconds: 5_000_000_000)
      if self?.line == words { self?.line = nil }
    }
  }
}
