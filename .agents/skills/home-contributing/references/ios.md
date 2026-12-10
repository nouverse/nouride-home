# Nouride Home for iOS

The iOS app (`apps/ios`): Swift, SwiftUI for its own screens and a WKWebView for the dashboard, no third-party
library. It opens a Nouride that runs on another computer and runs none itself: an iPhone cannot keep a server
running. The rules the apps share are in `../SKILL.md`.

**Where it stands**: it is built unsigned and walked in the simulator by CI on every change. It is in no release, and
it has never run on a real iPhone: installing it needs a signed build, which needs an Apple Developer account. What
only a real iPhone shows is listed at the end of this page, and stays untested until then.

## How it works

1. `Rules/` is a Swift package with no screen, `NourideHomeRules`: the address a person types (`RemoteHost`, on a
   strict reader of its own, `Address`, as Foundation's `URL` reads differently from one system to the next), which
   links stay in the dashboard (`LinkPolicy`), which downloads are taken and under which name (`Downloads`), what
   Home's card says (`RemoteState`, `RemoteReply`), and every word the app says (`Words`, `AddressForm`). Its tests
   read `spec/fixtures/`, as the Android and Rust suites do, and hold its words to the Android app's `strings.xml`
   and to `Info.plist`.
2. `App/` draws and wires: `Place` keeps the address (`UserDefaults`), `Health` asks the other computer's `/health`,
   `AddressScreen` and `HomeScreen` are the two screens of its own, `DashboardScreen` shows the dashboard over Home,
   `Style` is the colours, the type and the buttons.
3. **The dashboard** (`Dashboard`): one WKWebView with WebKit's default data store, so the session the person signs in
   with on that Nouride's own page is kept. Its user agent carries the mark (`LinkPolicy.userAgentMark`), so the
   dashboard draws its two ways out, which arrive as links and are answered by `LinkPolicy.back` and
   `LinkPolicy.leave`. A link outside Nouride goes to Safari (`UIApplication.open`); a link that asks for a new window
   opens in the one there is. The swipe from the screen's edge is WebKit's own
   (`allowsBackForwardNavigationGestures`), switched on only while `LinkPolicy.backInside` says Back would stay inside
   the dashboard. A PDF is drawn by WebKit; a page that is a file and not HTML has no Back of the dashboard's, so
   the screen draws its own over it (`Dashboard.file`). What the server hands over to be kept is a `WKDownload` into a folder of
   its own in the temporary files, then the share sheet, and the folder is removed when the sheet closes.
4. **Plain HTTP**: `RemoteHost.opens` is asked before the question to `/health`, the first page, and every page and
   frame. `Info.plist` opens App Transport Security for a tailnet's range by name and nothing wider
   (`spec/remote-address.md`).

## The Xcode project

The project is not in the repository: `project.yml` describes it and [XcodeGen](https://github.com/yonaskolb/XcodeGen)
writes `NourideHome.xcodeproj` from it. A `.pbxproj` is thousands of lines that change with every added file, and
nobody reviews them; `project.yml` is forty.

```sh
brew install xcodegen          # once, on a Mac
apps/ios/make-project          # writes apps/ios/NourideHome.xcodeproj at VERSION
open apps/ios/NourideHome.xcodeproj
```

The fonts are the Android app's files (`apps/android/app/src/main/assets/fonts`), named in `project.yml` and in
`Info.plist`'s `UIAppFonts`; the code names them by the name inside each file (`Style.swift`). The icon and the cat's
poses are written as PNG by `scripts/make-icons.py`, as an asset catalogue takes no WebP.

## Tests

```sh
swift test --package-path apps/ios/Rules     # on Linux or a Mac: the rules, the shared spec, the words
```

The rules need only a Swift toolchain, so a change to them is tested anywhere. The app compiles only with Xcode. CI
(`.github/workflows/ios.yml`) is where it is built: the rules on Linux, then on a Mac the rules again on Apple's own
Foundation, an unsigned build for an iPhone (`CODE_SIGNING_ALLOWED=NO`), and the walk.

**The walk** (`UITests/WalkTests.swift`) drives the app in the simulator as a person does, against `e2e/stand-in.py`,
a few lines of Python that answer `/health` and serve a dashboard of two pages with one of each kind of link: a page
further, the dashboard's Back, "Back to Nouride Home", a PDF in a new tab, a file to keep, another site. A second
one, started with `off`, answers as a tunnel whose computer is off, after a pause, which is what keeps the card that
says it is reconnecting on screen long enough for the walk to see it. It checks
what is on screen after each step (the swipe from the edge is the one thing it cannot do) and keeps a still of every
screen, by day and by night, as the run's artifact
`ios-screens`. The stand-in listens on the runner's loopback, on its address in a private network, and on an address
in a tailnet's range given to the loopback for the run, so plain HTTP is opened at each kind of private address.

On a Mac with Xcode, the same by hand:

```sh
python3 apps/ios/e2e/stand-in.py &
xcodebuild test -project apps/ios/NourideHome.xcodeproj -scheme NourideHome -destination 'platform=iOS Simulator,name=<an iPhone>'
```

## Never run on a real iPhone

The simulator is not an iPhone. Until the app is installed on one, nothing here is known:

- The swipe from the screen's edge in the dashboard. A test's drag is not taken for one in the simulator, so the walk
  leaves a page by the dashboard's Back and a PDF by the app's bar, and the swipe itself has never been seen to work.
- iOS's own question before an app reaches the local network (`NSLocalNetworkUsageDescription`): the simulator never
  asks it. Until the person allows it, an address on the same Wi-Fi does not answer.
- A tailnet through the Tailscale app, and a `.local` name.
- The share sheet's Save to Files with a real file, the keyboard over the address field on a small iPhone, the
  dashboard itself (the walk opens a stand-in, not Nouride).
- Coming back to the app after hours: whether the session is still there.
