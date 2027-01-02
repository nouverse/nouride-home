# Behaviour the apps share

Nouride Home is three apps, Android (Kotlin, `apps/android`), desktop (Rust and React, `apps/desktop`, `crates/`) and
iOS (Swift, `apps/ios`), that do some of the same things. Where they do, the behaviour is written down here once, a
short page each, and its cases are in `fixtures/` as JSON that every test suite reads: the Android unit tests
(`apps/android/app/src/test/kotlin/tech/nouverse/nouride/android/spec/`, given this folder by Gradle as
`nouride.spec`), the crates' Rust tests (`crates/*/tests/spec_*.rs`), or the desktop's Bun tests
(`apps/desktop/tests/`) for what only its screens decide, and the iOS rules' Swift tests
(`apps/ios/Rules/Tests/NourideHomeRulesTests/`). A case changed here is checked against each app on its next test
run.

| Page | Fixture | Android | Desktop | iOS (`apps/ios`) |
| --- | --- | --- | --- | --- |
| [remote-address.md](remote-address.md) | `fixtures/remote-address.json` | `server/RemoteHost.kt` | `crates/place/src/remote_host.rs` | `Rules/…/RemoteHost.swift` |
| [link-policy.md](link-policy.md) | `fixtures/link-policy.json` | `ui/LinkPolicy.kt` | `crates/link-policy` | `Rules/…/LinkPolicy.swift` |
| [update-feed.md](update-feed.md) | `fixtures/versions.json` | `update/UpdateFeed.kt` | `crates/shared/src/version.rs` | none: no release of its own yet |
| [downloads.md](downloads.md) | `fixtures/downloads.json` | `download/Downloads.kt` | `crates/downloads` | `Rules/…/Downloads.swift` (which are kept, and the name; the page says how the apps differ) |
| [file-opened.md](file-opened.md) | `fixtures/file-opened.json` | `download/FileOpened.kt` | none: WebKit draws a PDF itself (the page says how the apps differ) | none: WebKit draws a PDF itself |
| [device-sign-in.md](device-sign-in.md) | `fixtures/device-sign-in.json` | `signin/DeviceSignIn.kt` | `crates/daemon/src/device_sign_in.rs` | none: it opens another computer's Nouride only, whose sign-in page is the way in |
| [remote-state.md](remote-state.md) | `fixtures/remote-state.json` | `ui/StatusLook.kt` | `crates/looks/src/status.rs` | `Rules/…/RemoteState.swift` |
| [web-data.md](web-data.md) | `fixtures/web-data.json` | `ui/DashboardActivity.kt` | `apps/desktop/src-tauri/src/windows/dashboard.rs` (its test, `apps/desktop/tests/web-data.test.ts`, reads the sources) | `App/Dashboard.swift` |
| [layout.md](layout.md) | `fixtures/layout.json` | `ui/Sections.kt` | `apps/desktop/src/commons/lib/sections.ts` (its test, `apps/desktop/tests/layout.test.ts`, as the screens are TypeScript) | none: an iPhone app, one column |

## Reading a case

A case's `expect` is the answer of every app. When the apps answer differently today, the case also carries
`android`, `desktop` or `ios`, that app's own answer, and each test suite takes its own one first. Such a case is
listed under "Where the apps differ" on its page, and stays there until it is decided which answer is right: a
difference is recorded, never fixed by changing a fixture to match one app.

## Changing shared behaviour

Change the page, the fixture and every app that has the rule in the same change. A case that only one app can run (a
platform's own rule) stays in that app's own tests, not here.
