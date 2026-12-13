<div align="center">

<img src="packages/ui-kit/src/mascot/hello.webp" alt="The Nouride cat, waving hello" width="180">

# Nouride Home

### Nouride on your phone or your computer, no terminal needed

Nouride Home runs [Nouride](https://github.com/nouverse/nouride) on an Android phone or a Mac and keeps it running,<br>
or opens a Nouride that already runs on another computer.

[**Nouride**](https://nouride.com) · [**Guide**](https://nouride.com/en/docs/deployment/nouride-home/) · [**Releases**](https://github.com/nouverse/nouride-home/releases) · [**Nouride's source**](https://github.com/nouverse/nouride)

[![License: AGPL-3.0](https://img.shields.io/badge/License-AGPL--3.0-blue.svg?style=flat-square)](#licence)
[![Release](https://img.shields.io/github/v/release/nouverse/nouride-home?style=flat-square&label=Release)](https://github.com/nouverse/nouride-home/releases)
[![GitHub Sponsors](https://img.shields.io/badge/Sponsor-GitHub-ea4aaa?style=flat-square&logo=githubsponsors&logoColor=white)](https://github.com/sponsors/gadingnst)
[![Ko-fi](https://img.shields.io/badge/Support-Ko--fi-29abe0?style=flat-square&logo=kofi&logoColor=white)](https://ko-fi.com/gadingnst)
[![Trakteer](https://img.shields.io/badge/Support-Trakteer-red?style=flat-square)](https://trakteer.id/gadingnst)
[![KaryaKarsa](https://img.shields.io/badge/Support-KaryaKarsa-ffb800?style=flat-square)](https://karyakarsa.com/gadingnst)

<br>

<img src="docs/media/desktop-home.png" alt="Nouride Home on a Mac: Nouride is running, a new Nouride is ready, and where Nouride runs" width="880">

</div>

<br>

## What it does

<table>
<tr>
<td width="110" align="center"><img src="packages/ui-kit/src/mascot/ride.webp" alt="" width="96"></td>
<td><b>Your phone or your computer becomes Nouride's home.</b> The app installs Nouride with its official installer and
keeps it running, with the screen off on a phone and with the window closed on a Mac. An old phone in a drawer is
enough.</td>
</tr>
<tr>
<td align="center"><img src="packages/ui-kit/src/mascot/pointing.webp" alt="" width="96"></td>
<td><b>Or open the Nouride you already have.</b> Give the address of a Nouride on another computer once (an HTTPS
address, or its address on your own network or tailnet), and the app opens its dashboard. Nothing runs on the device
itself.</td>
</tr>
<tr>
<td align="center"><img src="packages/ui-kit/src/mascot/update.webp" alt="" width="96"></td>
<td><b>Updates without a terminal.</b> The app says when a new Nouride is ready and puts it in, and each app updates
itself from this repository's releases (the Mac app from 0.2.4 on). Your agents, chats and settings stay as they are.</td>
</tr>
<tr>
<td align="center"><img src="packages/ui-kit/src/mascot/thumbs.webp" alt="" width="96"></td>
<td><b>Made for people who are not technical.</b> Every screen is written for the person holding the phone or sitting
at the computer. Logs and the rest live on one screen of their own, Technical Logs, for whoever helps them.</td>
</tr>
</table>

## Two apps, one release

Android and desktop live in this repository with one version (`VERSION`): a release `vX.Y.Z` is both. An iOS app
(`apps/ios`, Swift) is here too, for opening a Nouride on another computer from an iPhone: it is built unsigned and
walked in the simulator on every change, and is in no release yet, as a build an iPhone installs has to be signed.

| | Android | Desktop |
| --- | --- | --- |
| Code | `apps/android` (Kotlin) | `apps/desktop` (Tauri v2, React), `crates/` (Rust), `packages/ui-kit` |
| Status | Released (0.2.1) for phones; Android TV on `main`, not released yet | macOS 13 or later, Apple silicon and Intel in one app; part of every release from 0.2.3 |
| Download | [nouride-home.apk](https://github.com/nouverse/nouride-home/releases/latest/download/nouride-home.apk), the newest release's | [nouride-home-macos.dmg](https://github.com/nouverse/nouride-home/releases/latest/download/nouride-home-macos.dmg), the newest release's, or `brew install --cask nouverse/tap/nouride-home` |

What the apps do the same way (the address of another computer, which links stay in the dashboard's window, release
versions) is written once in `spec/`, with cases each app's tests read.

## Android

An Android app for Nouride, two ways. The phone runs Nouride itself: choose **Run it on this phone** and Nouride runs
on the phone, reachable from the phone itself and from other devices on the same Wi-Fi. No Termux, no terminal. Or the
phone opens a Nouride that already runs on another computer: choose **Use Nouride on another computer** and give its
address once: an HTTPS address (a computer at home behind a Cloudflare tunnel), or the address it has on the same
Wi-Fi or tailnet (`192.168.0.20:18254`).

The question is asked once, on the first screen of a phone without Nouride, and changed on More at any time. On another
computer the app runs nothing of its own; the Debian and Nouride this phone may already hold stay where they are, so
choosing this phone again picks the install up as it was.


### What it does

- Carries proot (static, so it needs nothing from Android's own libraries) and a Debian arm64 system inside the APK. On the first start it unpacks Debian, then runs the official
  Nouride installer inside it (`https://get.nouride.com/install.sh`), so the phone gets the same Nouride as any Linux
  install, at the latest release.
- Keeps Nouride running from a foreground service, with the screen off, and starts it again if it stops on its own.
- Shows whether Nouride is running and opens the dashboard inside the app; its Connect tab has a QR code and the
  address for opening Nouride on a tablet, a computer or another phone on the same Wi-Fi.
- Opens a Nouride that runs on another computer instead, if that is what the person chooses: its dashboard, at the
  address that computer is reached at, with its own login page as the way in. Home says whether it answers. The
  choice and the address are changed on More, either way.
- Starts Nouride again after the phone restarts, once the phone has been unlocked (on some Xiaomi phones, once
  Autostart allows it).
- Updates itself: when a newer release is on this repository's Releases page, the app says so (a card on its screen
  and in its notification), downloads it, checks its sha256 and hands it to Android's installer. Nouride, Debian and
  the agents stay as they are, and Nouride starts again by itself once the new version is in.

Nouride listens on its default port, `18254`. The dashboard is `http://<the phone's address>:18254/dashboard/`.

Android TV and Google TV: the app is in the TV's launcher, every screen works with a remote's D-pad, its words say
"this TV", and Connect finds the TV's address on Wi-Fi or a network cable. Most TV boxes run 32-bit apps on a 64-bit
kernel; the APK installs there too and runs the same aarch64 proot (tested on a Google TV Streamer, Android TV 14,
`experiments/2026-11-24-android-tv/`). Android TV has no screen to exempt an app from battery saving, so the app does
not ask for it there.

Limits: a 64-bit kernel is needed (Nouride has no 32-bit ARM build); a device with a 32-bit kernel says so on its
first screen and can still open a Nouride on another computer. Sideloaded (not on Google Play: `targetSdk` is 28 on
purpose, see `AGENTS.md`). Another computer is reached over HTTPS, or over plain HTTP at a private address only (the
same network, a tailnet, a `.local` name: `spec/remote-address.md`): a dashboard on the open internet is a login, so a
password on the wire is not offered. The app checks that itself before every request (`RemoteHost.opens`), as
Android's own setting cannot name a range of addresses.

### Download

The newest release's APK is always at
[releases/latest/download/nouride-home.apk](https://github.com/nouverse/nouride-home/releases/latest/download/nouride-home.apk).
Each release on the [Releases](https://github.com/nouverse/nouride-home/releases) page has it under that name and as
`nouride-home-X.Y.Z.apk`, each with its sha256. Open it on the phone and allow installing from that app when Android asks.
Every release is signed with the same key, so a new one installs over the old one and keeps Nouride's data. After
the first install the app finds its own updates; the first one asks once to allow installing from Nouride Home.
More, then Versions and updates, shows the app's version and Nouride's, and updates either from there.

### Releasing

First make VERSION say X.Y.Z on `main` (`scripts/bump-version X.Y.Z`, in a pull request). Then publish a release
`vX.Y.Z` on GitHub (Releases → Draft a new release, a new tag on `main`). The `Release` workflow runs on that, never
on a push, and refuses a tag that is not VERSION: it builds the APK from the pinned inputs, runs the unit tests, signs it with the
release key (the repository's `NOURIDE_HOME_*` secrets), checks the signature against `scripts/release-cert.sha256`,
and attaches it to the release twice: as `nouride-home-X.Y.Z.apk` and as `nouride-home.apk`, the name that never
changes, which is what `releases/latest/download/nouride-home.apk` answers with. Run the workflow by hand for a dry run of VERSION: the APK is kept as the run's artifact and nothing is published. The release key is the owner's; losing it means no phone
can update to a later release without uninstalling, so it is kept outside the repository and backed up.

### Building

Everything installs without root, into one directory:

```sh
scripts/setup-toolchain.sh ~/android-toolchain   # JDK 17, Android SDK, build tools, NDK
. ~/android-toolchain/env.sh
scripts/build-proot.sh                           # static aarch64 proot, into apps/android/app/src/main/jniLibs/arm64-v8a/
scripts/build-rootfs.sh                          # the Debian arm64 layer, into apps/android/app/src/main/assets/rootfs.tgz
cd apps/android && ./gradlew assembleDebug testDebugUnitTest
```

The APK is `apps/android/app/build/outputs/apk/debug/app-debug.apk`. Gradle copies proot into `armeabi-v7a` as well
and refuses an APK whose two folders differ. Every downloaded input is pinned by sha256 in `scripts/assets.lock`; the
built proot and rootfs are not committed.

### Installing on a phone

```sh
adb install -r apps/android/app/build/outputs/apk/debug/app-debug.apk
```

The debug build is another app beside the release, so a developer's phone can keep both: **Nouride Home Dev**
(`tech.nouverse.nouride.home.dev`), with a yellow icon, its own Debian and Nouride, Nouride on `18264` and its LLM
gateway on `18266` (the release: `18254` and `18256`), and its own way back from a sign-in (`nouridehome-dev://`).
Testing it never stops or replaces the Nouride the release runs. It is never offered an update.

Over wireless ADB, Google Play Protect asks for a confirmation on the phone's screen: someone has to be at the phone
to tap it, or the install is refused.

## Desktop

A desktop app for Nouride, two ways, as the Android app is. The computer runs Nouride itself: choose **Run it on this
computer** and the app installs Nouride with the official installer and keeps it running, reachable from this
computer and, when allowed, from other devices on the same network. Or the computer opens a Nouride that already runs
somewhere else: choose **Use Nouride on another computer** and give its address once, an HTTPS address or the one it
has on the same network or tailnet.

Its icon sits in the menu bar: the state in one line, Open Nouride (the dashboard, or the app itself while there is no
dashboard to reach), Start or Stop Nouride server, a new version when one is ready, and Quit Nouride, which stops
Nouride with the app (it asks first). Opening the app from the Dock does the same as Open Nouride, and starts Nouride
when it was stopped. Closing the window keeps it there.

Status: macOS 13 or later, on Apple silicon and Intel (one universal app; the Intel half is built and never run on an
Intel Mac). Linux is planned and the code is kept ready for it. Builds are not signed with a Developer ID yet; see
`docs/rfc/0001-desktop-v0.1.md`.

### What it does

- Asks once where Nouride should run, and changes it in Settings at any time.
- On this computer: uses a Nouride that already answers on this computer's default port, or installs one with
  `https://get.nouride.com/install.sh` into the app's own folder (`~/Library/Application Support/<bundle id>/nouride`)
  and runs it as the app's own LaunchAgent while the app is in the menu bar: closing a window keeps it running, Quit
  Nouride stops it with the app, opening the app starts it again, and the app opens at login and starts it.
- Opens the dashboard in a window of the app, signed in with the account the app made on the first setup. Links to
  anything but Nouride open in the browser.
- Says when a new Nouride is ready (on Home, in the menu bar and with a dot on Versions and updates) and puts it in through Nouride's own update.
- Updates itself from this repository's Releases (from 0.2.4 on): it looks when it opens and twice a day, and when a
  newer release is out it says so in a notification, in the menu bar and with the dot on Versions and updates. One
  press on Update there downloads it, checks its signature against the key the app carries, puts it in place of the
  app and opens it again.
- Connect: lets other devices on the same network open Nouride (off as installed), with a QR code.
- Technical Logs, at the bottom of the sidebar, holds what a helper needs: the state, the app's events and Nouride's log.

What it is built on: [Tauri](https://tauri.app) 2 (the window, the WebView, the tray and the updater are Tauri's and
the system's WebKit), React and Tailwind for the screens, and launchd for keeping Nouride running. Nouride itself is
downloaded and checked by its own installer.

### Download

Each release from 0.2.3 on has the Mac app, one for Apple silicon and Intel, macOS 13 or later. The newest is always at
[releases/latest/download/nouride-home-macos.dmg](https://github.com/nouverse/nouride-home/releases/latest/download/nouride-home-macos.dmg):
open it and drag Nouride Home to Applications.

The app is signed ad-hoc, not with an Apple Developer ID, and is not notarized, so macOS stops a downloaded copy the
first time it is opened ("Nouride Home" Not Opened). Press Done, open System Settings, Privacy & Security, scroll down
to "Nouride Home" was blocked to protect your Mac, and press Open Anyway (macOS asks you to confirm); after that it
opens like any app. The same from a terminal, once:

```sh
xattr -dr com.apple.quarantine "/Applications/Nouride Home.app"
```

Or with [Homebrew](https://brew.sh), which needs neither:

```sh
brew install --cask nouverse/tap/nouride-home
```

The cask (in [nouverse/homebrew-tap](https://github.com/nouverse/homebrew-tap)) removes the quarantine attribute
itself after installing.

From 0.2.4 on the app updates itself (above), and the cask says so (`auto_updates true`), so `brew upgrade` leaves it
to the app. 0.2.3 has no updates of its own: install 0.2.4 over it once, from the `.dmg` or with
`brew upgrade --cask nouride-home`, and it keeps its settings and the Nouride it opens.

### Releasing

The same `Release` workflow as the APK's (see Android, Releasing) builds the Mac app on GitHub's Apple silicon runner
from the pinned toolchain as one universal app (`--target universal-apple-darwin`), signs it and attaches it
(`scripts/package-mac.sh`) as `nouride-home-X.Y.Z.dmg` and as `nouride-home-macos.dmg`, the name that never changes,
each with its sha256. It adds the downloads to the release notes (`scripts/release-downloads.sh`), then writes the cask
in nouverse/homebrew-tap for that `.dmg` (`scripts/mac-cask.sh`, pushed with a deploy key of that repository, the
`HOMEBREW_TAP_DEPLOY_KEY` secret). A dry run keeps the `.dmg` as the run's artifact and only shows the cask's change.

The same app is also the Mac app's own update: `scripts/package-mac.sh` puts the signed app in
`nouride-home-X.Y.Z.app.tar.gz`, the workflow signs it with the updater key, bound to its version
(`tauri signer sign --app-version`), and `scripts/mac-update-feed.sh` writes `latest.json`, which names it for both of
the Mac's architectures. The app reads that file at `releases/latest/download/latest.json`. `scripts/check-update-feed`
reads the feed back as the app does (the signature against the public key in that tag's `tauri.conf.json`, the
version in the signature and in the app inside) before anything is attached, and again from the release once it is:

```sh
scripts/check-update-feed v0.2.4
```

The updater key is Tauri's own (minisign), not Apple's. Its private half and its password are the
`TAURI_SIGNING_PRIVATE_KEY` and `TAURI_SIGNING_PRIVATE_KEY_PASSWORD` secrets; its public half is the updater's
`pubkey` in `tauri.conf.json`. Every installed app trusts that one key and refuses an update signed with another, so,
like the APK's keystore, it is kept outside the repository and backed up.

How it is signed is decided by the repository's secrets (`scripts/mac-signing-mode`). With none of the five below it
is signed ad-hoc and not notarized, which is every release so far. With all five it is signed with the Developer ID
certificate and the hardened runtime, notarized by Apple (`notarytool`) and stapled, the app and the disk image both,
and the cask no longer touches the quarantine attribute. With only some of them the job stops before it builds. The
Developer ID path has never run: there is no Apple Developer account yet. To switch it on:

1. Enrol in the [Apple Developer Program](https://developer.apple.com/programs/) (the account that will be named as
   the app's developer).
2. In the account's Certificates, make a **Developer ID Application** certificate (from a certificate signing request
   made in Keychain Access on a Mac), install it, and export the certificate with its private key from Keychain Access
   as a `.p12` with a password. Secrets `MACOS_DEVELOPER_ID_P12_B64` (`base64 -i developer-id.p12`) and
   `MACOS_DEVELOPER_ID_P12_PASSWORD`.
3. In App Store Connect, Users and Access, Integrations, make a team API key with the Developer role and download its
   `.p8` (offered once). Secrets `MACOS_NOTARY_API_KEY_P8_B64` (`base64 -i AuthKey_<id>.p8`), `MACOS_NOTARY_API_KEY_ID`
   (the key's id) and `MACOS_NOTARY_API_ISSUER_ID` (the issuer id shown above the keys).
4. Run the workflow by hand: a dry run signs and notarizes for real and attaches nothing. Check its `.dmg` on a Mac
   (`spctl --assess --type open --context context:primary-signature -v`, then open a downloaded copy) before the next
   release.

### Building

Needs Rust (through rustup, `rust-toolchain.toml` pins it), Bun 1.4, and on macOS the Xcode Command Line Tools.

```sh
bun install --frozen-lockfile
for d in crates/*/; do (cd "$d" && cargo test -q); done     # the logic, on any OS
(cd apps/desktop && bun test && bun run build)               # the screens
cd apps/desktop
bun run build:dev        # Nouride Home Dev: tauri build --debug --features dev --config src-tauri/tauri.dev.conf.json
bun run build:release    # Nouride Home (both build the screens first)
```

The Tauri CLI runs under Bun (`bun --bun`), so Node is not needed. `build:release` also makes the updater's tarball,
so it wants the updater key in `TAURI_SIGNING_PRIVATE_KEY` (and `TAURI_SIGNING_PRIVATE_KEY_PASSWORD`); the Dev build
makes none and needs no key.

The app is `target/<debug|release>/bundle/macos/Nouride Home[ Dev].app`, under the repository's root.

### The Dev build

**Nouride Home Dev** (`tech.nouverse.nouride.home.dev`) is another app beside the release, so a developer's Mac can
keep both: the cat on yellow, its own folder, Nouride on `18264` and its LLM gateway on `18266` (the release: `18254`
and `18256`), its own LaunchAgent and link scheme. Testing it never stops or replaces the Nouride the release runs, or
one installed by hand. It is never offered an update, and it alone answers the e2e hooks (`--e2e <action>`, see the
contributing skill).

## Layout

| Path | What it is |
| --- | --- |
| `apps/android/app/src/main/kotlin/.../server/` | The foreground service, the supervisor that restarts Nouride, the health check, proot's command line, where Nouride runs (`Place`, `RemoteHost`, `RemoteReply`) |
| `apps/android/app/src/main/kotlin/.../install/` | Unpacking the Debian rootfs and running the installer on the first start |
| `apps/android/app/src/main/kotlin/.../ui/` | The tabs (Home, Connect, More), the address screen, the dashboard in a WebView, Technical Logs |
| `apps/android/app/src/main/kotlin/.../power/` | The battery exemption and the phone's own battery settings |
| `apps/android/app/src/main/kotlin/.../boot/` | Starting on boot |
| `apps/android/app/src/test/` | Unit tests, on the JVM |
| `apps/desktop/src-tauri/` | The Tauri binary: windows, the tray, commands. Wiring only |
| `apps/desktop/src/` | The desktop's screens (React, Tailwind), by module: first-run, home, connect, versions, settings, logs |
| `crates/shared/` | The build's names and ports, and the types the other crates share |
| `crates/place/` | Where Nouride runs, and the other computer's address (`RemoteHost`, `RemoteReply`) |
| `crates/daemon/` | Nouride on this computer: health, the installer's run and progress, `.env` and `config.toml`, the first account, the state |
| `crates/service/` | The LaunchAgent and `launchctl` |
| `crates/updates/` | Nouride's update routes, its notice, the stall watch, versions |
| `crates/link-policy/` | What stays in the dashboard's window, and Back |
| `crates/looks/` | Each state's sentence, cat and button, as keys into the words |
| `packages/ui-kit/` | Colours, fonts, the cat's poses, shared React pieces, the words |
| `apps/ios/` | The iOS app: its rules as a Swift package (`Rules/`), its screens (`App/`), the walk in the simulator (`UITests/`, `e2e/`), and `project.yml`, from which `make-project` writes the Xcode project |
| `spec/` | The behaviour the apps share, and the fixtures every test suite reads |
| `assets/` | Icons and brand, the source for every app |
| `scripts/` | The Android toolchain, proot and rootfs builds, `assets.lock`, the release certificate; the desktop's Mac scripts and icons; `bump-version` |
| `experiments/` | What was tried and measured on real phones and computers, a folder per run |

## Working on it

Read `AGENTS.md` first. The skills in `.agents/skills/` hold the detail: `home-ui` for anything a person sees,
`home-contributing` for building, testing and the rules of the code, each with a page per app in `references/`.

## Licence

Nouride Home is licensed under the [GNU Affero General Public License v3.0 only](./LICENSE) (`AGPL-3.0-only`). You may
use, change and share it; a changed version you give to others, or let others use over a network, comes with its
source under the same licence.

Nouride itself, which the apps install and run, is a separate program with its own licence (`FSL-1.1-ALv2`, see
[its repository](https://github.com/nouverse/nouride)). The Nouride name, the Nouride Home name, the cat and the logo
are trademarks of Nouverse and are not licensed: a changed copy is not called Nouride or Nouride Home. The licence text
governs; this summary does not replace it.

<br>

<div align="center">
<img src="packages/ui-kit/src/mascot/thumbs.webp" alt="The Nouride cat, thumbs up" width="120">
<br>
<sub>Made by <a href="https://nouverse.com">Nouverse</a>.</sub>
</div>
