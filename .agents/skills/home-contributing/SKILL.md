---
name: home-contributing
description: How to work on Nouride Home, the Android app (Kotlin, proot and a Debian rootfs on the phone), the desktop app (Tauri v2, macOS first) and the iOS app (Swift, remote only) in one repository with one version - the repository's layout, VERSION and scripts/bump-version, the behaviour the apps share in spec/, building and testing each app, testing on a real phone over adb, a real Mac over ssh or in the iOS simulator, CI and releases, and recording a measurement in experiments/. Use when changing an app's code, its build, the shared spec, CI or a release, or testing on a device.
---

# Working on Nouride Home

One repository, three apps, one version. Each app's own rules are in `references/`: read the one for the app you
change, each of them when a change touches what they share.

- `references/android.md`: the Android app (`apps/android`): how it works, its constraints and why, building it with
  proot and the Debian layer, testing an update, testing on a real phone over adb.
- `references/desktop.md`: the desktop app (`apps/desktop`, `crates/`, `packages/ui-kit`): how it works, the release
  and Dev builds, the crates' tests on Linux, testing on a real Mac over ssh with the e2e hooks.
- `references/ios.md`: the iOS app (`apps/ios`): how it works, its rules as a Swift package tested on Linux, the Xcode
  project written by XcodeGen, the walk in the simulator, and what has never been run on a real iPhone.

## The layout

| Path | What it is |
| --- | --- |
| `apps/android/` | The Android app, the Gradle project as it is (`app/`, `gradle/`, `gradlew`) |
| `apps/desktop/` | The desktop app in Tauri's layout: the screens (React, Tailwind) at its root, the binary in `src-tauri/` |
| `apps/ios/` | The iOS app: `Rules/` (a Swift package, its logic, pure and tested on Linux), `App/` (its screens, SwiftUI and a WKWebView), `UITests/` and `e2e/` (the walk in the simulator), `project.yml` and `make-project` (the Xcode project, written by XcodeGen) |
| `crates/` | The desktop's logic, pure and tested on Linux: `shared`, `place`, `daemon`, `service`, `updates`, `link-policy`, `downloads`, `looks` |
| `packages/ui-kit/` | The desktop's colours, fonts, the cat's poses, shared React pieces, its words |
| `spec/` | The behaviour the apps share, a page each, and `spec/fixtures/*.json` read by every test suite |
| `assets/` | Icons and brand, the source for every app |
| `scripts/` | The Android toolchain, proot and rootfs builds and `assets.lock`; the release certificate; the desktop's Mac scripts and icons; `bump-version` |
| `docs/` | Design documents (`docs/rfc/`) |
| `experiments/` | What was run and measured on real phones and computers, a folder per run |
| `VERSION` | The one version of both apps |
| `Cargo.toml`, `package.json` | The Cargo workspace (`crates/*`, `apps/desktop/src-tauri`) and the bun workspaces (`apps/desktop`, `packages/*`) |

## One version

`VERSION` holds the version of both apps, `x.y.z`. Change it with `scripts/bump-version x.y.z`, never by hand: it
writes the version into the desktop's `tauri.conf.json`, the Cargo workspace (every crate and the Tauri binary take
it from there) and `Cargo.lock`. The Android build reads `VERSION` itself; its version code is
major × 1 000 000 + minor × 1 000 + patch, so a release must always be higher than the last. The iOS app's project
is written with VERSION and that same number as its build (`apps/ios/make-project`). `scripts/bump-version
--check` names any file that disagrees, and `crates/shared/tests/one_version.rs` fails on one.

A release tag `vX.Y.Z` is VERSION, nothing else: bump VERSION on `main` first, then publish the release.

## Behaviour the apps share

Where the apps do the same thing (the address of a Nouride on another machine, which links the dashboard's window
keeps and Back, release versions), the rule is a page in `spec/` and its cases are in `spec/fixtures/`. Every suite
reads them: the Android tests in `apps/android/app/src/test/.../spec/`, the Rust tests in `crates/*/tests/spec_*.rs`,
the Swift tests in `apps/ios/Rules/Tests/`. Change the page, the fixture and every app that has the rule in one
change. Where the apps answer a case differently today, the case says so (`android`, `desktop` or `ios`) and the page
lists it; it is decided, not quietly made to match. See `spec/README.md`.

## Tests

Every change carries a test that fails without it: break the change, watch the test go red, put it back, and say
"sabotage: ..." in the commit body. What a test cannot reach is checked on a real phone or a real Mac, and the change
says which, and what was seen.

```sh
(cd apps/android && ./gradlew testDebugUnitTest assembleDebug)                 # after the Android setup (references/android.md)
for d in crates/*/; do (cd "$d" && cargo test -q) || exit 1; done              # the desktop's logic and the shared spec
bun install --frozen-lockfile && (cd apps/desktop && bun test && bun run build)  # the desktop's screens
swift test --package-path apps/ios/Rules                                        # the iOS app's rules and the shared spec
scripts/bump-version --check
```

CI runs the same: `.github/workflows/android.yml` on a change to `apps/android/`, `spec/` or `scripts/`,
`.github/workflows/desktop.yml` on a change to `crates/`, `apps/desktop/`, `packages/` or `spec/`,
`.github/workflows/ios.yml` on a change to `apps/ios/` or `spec/` (the rules on Linux, then the app built and walked
in the simulator on a Mac, `references/ios.md`).
`.github/workflows/release.yml` builds, signs and attaches the APK and the Mac app's `.dmg` to a published release
`vX.Y.Z`, each under its version and under a name that never changes (`nouride-home.apk`, `nouride-home-macos.dmg`),
with the Mac app's own update (its signed `.app.tar.gz` and `latest.json`, checked by `scripts/check-update-feed`),
and keeps the `nouride-home` cask in nouverse/homebrew-tap at that release (`references/desktop.md`, Releases). Its
scripts and wiring are held by `apps/desktop/tests/release.test.ts`.

## Recording a measurement

A run that measures something on a real device (a soak, a battery reading, a new phone, a run on a real computer)
gets a folder in `experiments/`, named `<the date it started>-<what>`: a `README.md` with the question, how it was
run, what was measured or seen and what it means, and `evidence/` with the raw logs, output and scripts, credentials,
personal ids, personal paths and addresses removed. No screenshot of anything but the app's own windows. Add its row
to `experiments/README.md`. A folder is the record of its run: a later run gets its own.

## Commits

Conventional commits (`feat(service): ...`, `fix(install): ...`, `feat(daemon): ...`, `fix(tray): ...`), one change
each, attributed to the person you work for, with no AI co-author or attribution line. Work on a branch; a pull
request to `main`. Do not push to `main` unless asked.
