# Working on Nouride Home

Nouride Home is three apps in one repository, with one version (`VERSION`):

- **Android** (`apps/android`, `tech.nouverse.nouride.home`): runs Nouride on the phone (or an Android TV) itself, with
  proot and a Debian arm64 rootfs inside the APK, the official Nouride installer run inside Debian on the first start, and a
  foreground service that keeps `nouride start` running; or opens a Nouride on another computer. Kotlin, Gradle, no
  third-party Android libraries.
- **Desktop** (`apps/desktop`, `crates/`, `packages/ui-kit`, `tech.nouverse.nouride.home`): runs Nouride on this
  computer with the official installer and runs it under launchd while the app is open (Quit stops both), or opens a
  Nouride on another computer, and shows its dashboard in a window of its own, with a menu bar icon. Tauri v2 (Rust) with a React UI. macOS first;
  Linux later. It mirrors the Android app in concept, features and words. Its code for Windows is there, to open a
  Nouride on another computer only, and has never been built or run on Windows.
- **iOS** (`apps/ios`, `tech.nouverse.nouride.home`): opens a Nouride on another computer and runs none itself, as an
  iPhone cannot keep a server running. Swift, SwiftUI and a WKWebView, no third-party libraries. Built unsigned and
  walked in the simulator by CI; not released, and never run on a real iPhone yet.

This file is for any coding agent working here.

## The user is not technical

The person holding the phone or sitting at the computer has never opened a terminal and should never need to.
Everything the apps show is for them. **By default neither app shows** a log, a file path, a port number on its own, a
process state, an exception, JSON, a shell command, or the words health, daemon, service; on the phone also proot,
Debian, rootfs; on the computer also launchd, LaunchAgent, plist. Those live on one screen of their own, "Technical
Logs", at the end of the phone's More tab and at the bottom of the window's sidebar (the iOS app has nothing
technical to show, and no such screen). Read the `home-ui` skill before
you change anything a person sees: a screen, a notification, a tray item, a button, an error.

## Start here

- `README.md`: what the apps do, how to build them and install them.
- `.agents/skills/home-ui/`: the rules for every screen and every word on it, with a page per app in `references/`.
- `.agents/skills/home-contributing/`: the layout, the one version, the shared spec, building, testing, CI and
  releases, with a page per app in `references/` (testing on a real phone, testing on a real Mac).
- `spec/`: the behaviour the apps share, and the fixtures every test suite reads.
- `docs/rfc/0001-desktop-v0.1.md`: what desktop v0.1 is, and why each choice was made.
- `experiments/`: what was measured on real phones and computers. Numbers in docs come from there.

## Rules

Every app:

1. Nouride itself is never bundled: the app runs the official installer, so the device gets the release every other
   install gets.
2. Never log, show or commit a credential: the admin or dashboard password, the control token, a bot token, a
   Telegram or other personal id, a Wi-Fi name. Evidence in `experiments/` has them removed.
3. Every change carries a test that fails without it (`./gradlew testDebugUnitTest` in `apps/android`; Rust unit tests
   in the crates and Bun tests for the desktop's screens; `swift test` in `apps/ios/Rules`); break the change, watch
   the test go red, put it back, and say so in the commit. What a test cannot reach is checked on a real phone or a
   real Mac, or for the iOS app in the simulator, and said so.
4. Every text a person reads is in the app's one place for words, never a literal in code: `res/values/strings.xml`
   on Android, `packages/ui-kit/src/words.json` on desktop, `apps/ios/Rules/Sources/NourideHomeRules/Words.swift` on
   iOS. Every app is in English only, whatever the device's language: there is no `values-<language>` folder.
5. One version: `VERSION`, changed with `scripts/bump-version`. A release tag is `v` and VERSION.
6. Behaviour more than one app implements is written in `spec/` and its cases in `spec/fixtures/`, read by each
   app's test suite. Change the page, the fixtures and every app that has the rule together.

Android:

7. `targetSdk` stays 28. From 29 on, Android forbids running files from the app's data directory, and proot runs every
   Debian program from there. The app is sideloaded, never on Google Play, for the same reason.
8. A 64-bit kernel is required: Nouride has no 32-bit ARM build, and proot and Debian are aarch64. The APK also
   carries `armeabi-v7a`, so devices with a 32-bit userspace on a 64-bit kernel (most Google TV and Android TV boxes)
   install it; the files in both folders are the same static aarch64 proot and loader (`scripts/build-proot.sh`,
   `Arm32Copy` in `apps/android/app/build.gradle.kts`). A device whose kernel is 32-bit is told so on its first screen
   (`server/DeviceSupport`).
9. Every downloaded input is pinned by sha256 in `scripts/assets.lock`. A new version of proot, talloc or the Debian
   layer changes the lock in the same commit.

Desktop:

10. `crates/` never import Tauri, and are tested on Linux without a screen (`cargo test` in each). Dependencies go one
    way: `shared` <- the other crates <- `apps/desktop/src-tauri`; no crate imports a sibling except through `shared`.
11. `apps/desktop/src-tauri` has no business logic: it wires the crates to windows, the tray and commands. A rule worth
    a test goes in a crate.
12. The screens (`apps/desktop/src`) talk to Rust only through `apps/desktop/src/commons/lib/ipc.ts`.
13. The installer runs with `HOME` and `PATH` of its own so it writes nothing outside the app's folder (no
    `~/Library/LaunchAgents/tech.nouverse.nouride.plist`, no `~/.local/bin/nouride`). A person's own Nouride,
    installed by hand, is never stopped, replaced or written to.
14. Anything that names a port, a bundle id, a LaunchAgent label or a link scheme reads `shared::Build`, never a
    literal, or the Dev build reaches the person's Nouride. (On Android the same holds for `BuildConfig`.)

iOS:

15. A rule worth a test goes in `apps/ios/Rules`, a Swift package with no screen, tested on Linux and on a Mac; the
    app (`apps/ios/App`) draws and wires. The Xcode project is written from `apps/ios/project.yml` by
    `apps/ios/make-project` (XcodeGen) and is not kept in the repository.

## Verify

```sh
# Android, after scripts/setup-toolchain.sh once
. ~/android-toolchain/env.sh
scripts/build-proot.sh && scripts/build-rootfs.sh
(cd apps/android && ./gradlew assembleDebug testDebugUnitTest)

# Desktop, on any OS
for d in crates/*/; do (cd "$d" && cargo test -q) || exit 1; done
bun install --frozen-lockfile && (cd apps/desktop && bun test && bun run build)
scripts/bump-version --check
# on a Mac:
cd apps/desktop && bun run build:dev

# iOS: the rules on any OS with Swift; the app needs a Mac with Xcode (CI is .github/workflows/ios.yml)
swift test --package-path apps/ios/Rules
```

## Writing

Code, comments, commits and docs in English; the apps' words in plain English. A comment says why. Commits are
conventional (`fix(service): ...`, `feat(daemon): ...`), attributed to the person you work for, with no AI co-author or
attribution line. Do not push to `main` unless asked; work goes through a pull request.
