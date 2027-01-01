import AppKit
import WebKit

// One launch of a small app that shows pages in WebKit's own web view with its lasting store, as Nouride Home's window
// does. It opens each address in turn, says what the page keeps, has WebKit go through its records of who was pressed and
// when (`_processStatisticsAndDataRecords:`, WebKit's own name for it, which only a test may call), and ends.
//
//   Proof write|read <address>...      `+` before an address: the page is pressed, as a person presses it.

let write = """
  const db = await new Promise((ok, no) => {
    const asked = indexedDB.open('nouride', 1);
    asked.onupgradeneeded = () => asked.result.createObjectStore('chats', { keyPath: 'id' });
    asked.onsuccess = () => ok(asked.result);
    asked.onerror = () => no(asked.error);
  });
  await new Promise((ok, no) => {
    const put = db.transaction('chats', 'readwrite');
    put.objectStore('chats').put({ id: 'ses_1', at: new Date().toISOString().slice(0, 10) });
    put.oncomplete = ok;
    put.onerror = () => no(put.error);
  });
  db.close();
  localStorage.setItem('nouride-kept', 'yes');
  const held = navigator.storage ? 'asked to be held on to: ' + (await navigator.storage.persist()) : 'no navigator.storage here';
  return 'written, pressed ' + (window.pressed || 0) + ' times, ' + held;
  """

let read = """
  const names = (await indexedDB.databases()).map((one) => one.name);
  const said = 'localStorage ' + (localStorage.getItem('nouride-kept') ? 'there' : 'gone') + ', pressed ' + (window.pressed || 0) + ' times';
  if (!names.includes('nouride')) return 'IndexedDB gone, ' + said;
  const db = await new Promise((ok, no) => {
    const asked = indexedDB.open('nouride');
    asked.onsuccess = () => ok(asked.result);
    asked.onerror = () => no(asked.error);
  });
  const row = await new Promise((ok, no) => {
    const asked = db.transaction('chats').objectStore('chats').get('ses_1');
    asked.onsuccess = () => ok(asked.result);
    asked.onerror = () => no(asked.error);
  });
  db.close();
  return 'IndexedDB there, written on ' + (row ? row.at : 'nothing') + ', ' + said;
  """

@MainActor final class Proof: NSObject, NSApplicationDelegate, WKNavigationDelegate {
  private var window: NSWindow!
  private var web: WKWebView!
  private var loaded: CheckedContinuation<String?, Never>?

  func applicationDidFinishLaunching(_ notification: Notification) {
    web = WKWebView(frame: NSRect(x: 0, y: 0, width: 800, height: 600), configuration: WKWebViewConfiguration())
    web.navigationDelegate = self
    window = NSWindow(contentRect: web.frame, styleMask: [.titled], backing: .buffered, defer: false)
    window.contentView = web
    window.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
    Task {
      let script = CommandLine.arguments[1] == "write" ? write : read
      for one in CommandLine.arguments.dropFirst(2) {
        let isPressed = one.hasPrefix("+")
        let address = isPressed ? String(one.dropFirst()) : one
        if let refused = await open(address) {
          print("  \(address): did not load, \(refused)")
          continue
        }
        if isPressed {
          press()
          try? await Task.sleep(nanoseconds: 700_000_000)
        }
        do { print("  \(address): \(try await web.callAsyncJavaScript(script, contentWorld: .page) ?? "nothing")") }
        catch { print("  \(address): \(error)") }
        try? await Task.sleep(nanoseconds: 1_000_000_000)
      }
      try? await Task.sleep(nanoseconds: 2_000_000_000)
      print("  WebKit's records: \(await goneThrough())")
      try? await Task.sleep(nanoseconds: 2_000_000_000)
      NSApp.terminate(nil)
    }
  }

  private func open(_ address: String) async -> String? {
    await withCheckedContinuation { done in
      loaded = done
      web.load(URLRequest(url: URL(string: address)!))
    }
  }

  private func goneThrough() async -> String {
    let store = web.configuration.websiteDataStore
    let name = NSSelectorFromString("_processStatisticsAndDataRecords:")
    guard store.responds(to: name) else { return "not gone through by hand, this WebKit has no such call" }
    return await withCheckedContinuation { done in
      let block: @convention(block) () -> Void = { done.resume(returning: "gone through") }
      store.perform(name, with: unsafeBitCast(block, to: AnyObject.self))
    }
  }

  private func press() {
    for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
      let event = NSEvent.mouseEvent(
        with: type, location: NSPoint(x: 400, y: 300), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
        windowNumber: window.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: type == .leftMouseDown ? 1 : 0)!
      if type == .leftMouseDown { web.mouseDown(with: event) } else { web.mouseUp(with: event) }
    }
  }

  func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
    loaded?.resume(returning: nil)
    loaded = nil
  }

  func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
    loaded?.resume(returning: "\(error.localizedDescription)")
    loaded = nil
  }
}

MainActor.assumeIsolated {
  let app = NSApplication.shared
  let proof = Proof()
  app.setActivationPolicy(.regular)
  app.delegate = proof
  withExtendedLifetime(proof) { app.run() }
}
