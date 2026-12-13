# Nouride Home for desktop

The desktop app (Tauri v2, macOS first): the screens in `apps/desktop`, the binary in `apps/desktop/src-tauri`, the
logic in `crates/`, the shared look in `packages/ui-kit`. The rules both apps share are in `../SKILL.md`.

## How it works

1. `apps/desktop/src-tauri` (Tauri v2) opens the app's window on the screens in `apps/desktop/src` and puts the cat in the menu bar. It holds no
   business logic: every rule is in `crates/`, which `apps/desktop/src-tauri/src/commands/` calls and the screens reach only
   through `apps/desktop/src/commons/lib/ipc.ts` (Tauri's `invoke` and one `state` event).
2. The app keeps one state (`apps/desktop/src-tauri/src/state.rs`): where Nouride runs (`place`), the local phase
   (`daemon::phase`), the remote reply, the setup's progress, the update notices. A poller asks `/health` every few
   seconds while the window is open and every minute when it is hidden; each change is sent to the UI as `state` and
   redraws the tray menu.
3. **Installing** (`daemon::installer`): the official installer is downloaded into the app's folder and run with
   `HOME=<data>/home`, a `PATH` of links to the system's tools without `launchctl` (`daemon::installer::shim`), and
   `--dir <data>/nouride --port <build port> --host 127.0.0.1 --variant router`. On macOS the installer otherwise writes
   `~/Library/LaunchAgents/tech.nouverse.nouride.plist`, `~/.local/bin/nouride` and `~/.config/nouride/nouride.env`
   and loads launchd: a person's own Nouride, installed by hand, would be replaced. `installer::args` and `env` are
   tested; never run the installer any other way.
4. After it: the gateway port into `config.toml` for a non-default port (`daemon::config`), the first account into
   `.env` (`daemon::first_admin`), then `nouride service install --kind launchd --dir <dir>` with the same `HOME`
   makes Nouride's own plist in the install folder, and `service::launchd` gives it the app's label and writes it to
   the app's folder, `<data>/<label>.plist`, never `~/Library/LaunchAgents`, where launchd would load it at every login
   without the app. It builds the `bootstrap`, `bootout`, `kickstart -k` and `print` command lines and reads `print`'s
   answer. An install from 0.2.2 or before has its plist in `~/Library/LaunchAgents`: the app's first start moves it
   (`LaunchAgent::move_from`, its own label only), and the job loaded from it keeps running.
5. **Nouride runs only while the app shows it** (`service::rules`): opening the app starts a stopped Nouride
   (`windows::start_if_stopped`, from `open_nouride`); Quit Nouride asks while Nouride runs here, then boots it out and
   exits (`commands::quit_now`); whatever else ends the app (RunEvent::Exit: the Dock's Quit, a logout) stops it
   unasked (`commands::stop_on_exit`), except the restart after the app's own update. The app opens at login through a
   LaunchAgent of its own, `~/Library/LaunchAgents/<Build::login_label>.plist`, RunAtLoad, no KeepAlive, running the
   app with `--login` (`service::login`; kept in step with the place on each poll): the app then starts Nouride and
   opens no window. The menu bar's questions are an NSAlert run from the main queue (`questions.rs`): with no window,
   tauri-plugin-dialog asks through CFUserNotification, another process's alert the app can neither read nor close.
6. **Opening the dashboard**: `daemon::device_sign_in` trades the app's device token for a session over HTTP (making
   one with the control token first when there is none or it was refused, `spec/device-sign-in.md`), the session
   cookie is set on the dashboard's window (`set_cookie`), and the window's `on_navigation` asks `link_policy::link`
   what each load is. The dashboard's two ways out of a page are links it catches there: the header's Back is
   decided by `link_policy::back` from WebKit's own history of the window (`windows/history.rs`), "Back to Nouride
   Home" by `link_policy::leave`, and the question either may ask is a sheet on the window (`tauri-plugin-dialog`).
   The View menu's Back and Forward (`app_menu.rs`) and a mouse's side buttons (`mouse.rs`, an AppKit event monitor)
   go the same way, greyed by `link_policy::ways`, read again every second while the window lives; the two-finger
   swipe is WebKit's own (`history::allow_swipe`). Over a page of Nouride's that is none of the dashboard's
   (`link_policy::window_back`) the window shows a Back of its own, an AppKit title-bar accessory that presses the
   View menu's Back (`windows/title_back.rs`), followed as a page loads and every second. A script in the window (`device_sign_in::watch_script`) turns the dashboard's in-page move to its
   sign-in page into a load, which `on_navigation` cancels to sign in again. Its
   `on_download` asks `downloads::source` whether a download is kept, names it in Downloads (`downloads::free_path`,
   after taking back the number wry gives a taken name itself) and shows a line in the page (`downloads::line_call`).
7. **Nouride's update**: `updates::nouride` reads the control-token routes, `updates::notice` keeps what was heard,
   `updates::stall` restarts a stuck download. **The app's own** (`versions.rs`): `tauri-plugin-updater` reads
   `latest.json` of this repository's newest release (https only) and checks the tarball's signature against the
   updater key in `tauri.conf.json`, bound to the version. `updates::app` decides when it is asked (as the app opens,
   `windows::open_nouride`, 15 minutes apart at most; twice a day from the poller), keeps the answer in the prefs (a
   check that cannot ask keeps the last one), and tells the person once per version in a notification of the system's
   (`notify.rs`, `UNUserNotificationCenter`, asked for only then; its click opens Versions and updates). The menu bar's
   line and the dot say it while it waits. Update on the card downloads it with its percent, puts the new app in
   place of this one (in the same folder, usually /Applications) and starts it again (`AppHandle::restart`, through
   LaunchServices); Nouride is left running through it. The Dev build is never offered one, so it never asks to post
   notifications.

## Windows: the code, not yet a build

Nouride does not run on Windows (it is built for macOS and Linux), so the app there is remote only, and one rule
says so: `shared::platform::runs_nouride`. `place::answer` never gives "this computer" where it is false, whatever
was stored or is on disk, so nothing that follows from that answer runs: no setup, no LaunchAgent, no login item.
`commands::here_now` returns at once, and the screens are told through the snapshot's `runsHere` (`WhereScreen`,
`hereAnswer.ts`, `placeChoice.ts`: "Coming soon").

What is only Windows' is behind `cfg`: the user's number for launchd (`main.rs`, `libc` is a Unix dependency), and
`daemon::installer::make_shim`, which has nothing to make where there is no shell.

**It has never been built or run on Windows.** There is no workflow, no installer and no release asset for it. On
Linux, with a toolchain that has the target, `cargo check --target x86_64-pc-windows-msvc` passes for `shared`,
`place`, `service`, `looks`, `link-policy` and `downloads`; `daemon`, `updates` and the binary stop at `ring`'s build
script, which needs Microsoft's compiler, so their Windows code is unchecked. Not looked at for Windows at all: the
menu bar's icon and menu, the app's own update, opening at login, the dashboard window's Back and Forward
(`windows/history.rs` reads no history outside macOS, so Back asks at once), deep links, and where the app keeps its
files.

## Builds

`shared::Build` holds every name and number that differs between the release and the Dev build: the bundle id, the
app's name, Nouride's port and its gateway's, the LaunchAgent label, the link scheme. The cargo feature `dev` picks
`Build::DEV`; `tauri.dev.conf.json` (merged over `tauri.conf.json` with `--config`) gives the Dev app its id, name and
yellow icon. A literal port or id anywhere else is a bug: the Dev build would reach the person's Nouride.

```sh
cd apps/desktop
bun run build:dev        # Nouride Home Dev (debug), target/debug/bundle/macos/Nouride Home Dev.app
bun run build:release    # Nouride Home, target/release/bundle/macos/Nouride Home.app
```

`target/` is the Cargo workspace's, at the repository's root. Both build the screens first (`beforeBuildCommand` in
`tauri.conf.json`). The Tauri CLI runs under Bun (`bun --bun`): a Mac with no Node needs nothing more. Builds
are signed ad-hoc only: no Apple Developer account yet.

Nouride's `service install --kind launchd` writes its start command split on spaces (up to 0.8.38 at least), so an
install under `~/Library/Application Support` got a plist launchd could not run (exit 126). `service::launchd::
with_program` puts the binary's path back as one argument; keep it until Nouride writes the argv whole.

## Releases

A published release `vX.Y.Z` runs `.github/workflows/release.yml`. Its `mac` job builds the release app on GitHub's
Apple silicon runner (`macos-15`) with the pinned toolchain (`rust-toolchain.toml`, `bun.lock`, Cargo.lock held with
`--locked`) as one universal app (`--target universal-apple-darwin`: both architectures built there and joined), and
`scripts/package-mac.sh` refuses an app whose bundle id or version is not the release's or that lacks either
architecture (`lipo -archs`), signs it, checks the signature and makes `nouride-home-X.Y.Z.dmg` (the app beside a link
to /Applications), the same file again as `nouride-home-macos.dmg`, and a `.sha256` for each. All four are attached.
The name that never changes is what `releases/latest/download/nouride-home-macos.dmg` answers with, so a page links
it once (the APK's is `nouride-home.apk`). The downloads are added once to the release notes
(`scripts/release-downloads.sh`). The same app, put in `nouride-home-X.Y.Z.app.tar.gz` by `package-mac.sh` after it is
signed (Tauri's bundler makes a tarball of its own before that, which is not used), is the app's own update: the job
signs it with the updater key (`tauri signer sign --app-version`, secrets `TAURI_SIGNING_PRIVATE_KEY` and
`TAURI_SIGNING_PRIVATE_KEY_PASSWORD`; the public half is `tauri.conf.json`'s `pubkey`, and `requireSignedVersion`
makes the app refuse a signature made for another version), writes `latest.json` for `darwin-aarch64` and
`darwin-x86_64` (`scripts/mac-update-feed.sh`) and attaches the three. `scripts/check-update-feed` reads the feed as
the app does, from the files before they are attached and from the release after (`scripts/check-update-feed vX.Y.Z`
on any machine with Python 3). A release signed with another key is refused by every app out there: the key is
backed up outside the repository. The `cask` job then writes the whole of `Casks/nouride-home.rb` in
nouverse/homebrew-tap (`scripts/mac-cask.sh`: the cask is decided here, beside the build it installs) and pushes with
that repository's deploy key (secret `HOMEBREW_TAP_DEPLOY_KEY`; deploy keys are allowed in the nouverse organization
for this). Run by hand, the workflow is a dry run: the files are kept as artifacts for 7 days and the cask's change is
only shown, and the key checked with `git push --dry-run`.

How the app is signed follows the repository's secrets, asked once before the build (`scripts/mac-signing-mode`):

- **None of the five: ad-hoc** (`codesign --force --deep -s -`), not notarized. Every release so far. A quarantined
  copy is stopped at its first opening (Privacy & Security, Open Anyway), so the cask clears the attribute in
  `postflight_steps`; Homebrew removed `--no-quarantine` in 6.0.14.
- **All five: Developer ID.** Before the build, `notarytool history` asks Apple's notary service whether it takes the
  API key, so a key it refuses stops the job in seconds. `scripts/mac-identity.sh` imports the certificate into a
  keychain made for the run and removed after it, whatever happened. `package-mac.sh` signs with it, the hardened runtime and a timestamp, sends the
  app to Apple's notary service (`notarytool submit --wait`, an answer other than Accepted fails with Apple's log),
  staples it, makes the disk image, signs, notarizes and staples that too, and asks Gatekeeper what it would say
  (`spctl --assess`). The cask is written without the quarantine step and the notes without the first opening.
- **Some of them**: the job stops before it builds, naming what is missing.

The five secrets: `MACOS_DEVELOPER_ID_P12_B64` (the Developer ID Application certificate and its key, a `.p12`,
base64), `MACOS_DEVELOPER_ID_P12_PASSWORD`, `MACOS_NOTARY_API_KEY_P8_B64` (an App Store Connect team API key, `.p8`,
base64), `MACOS_NOTARY_API_KEY_ID`, `MACOS_NOTARY_API_ISSUER_ID`. The steps at Apple that make them are in the
README (Desktop, Releasing). The Developer ID path has never run (no Apple Developer account yet): its first run is a
dry run, checked on a Mac, before a release depends on it. The app asks for no entitlement: it loads no code but its
own and the system's WebKit; one that needs an entitlement under the hardened runtime gets it in the same change.

Check a dry run's `.dmg` on a Mac before trusting a change to the job: `codesign -dv` (`Signature=adhoc`,
`Identifier=tech.nouverse.nouride.home`), `codesign --verify --deep --strict`, `lipo -archs` on
`Contents/MacOS/nouride-home` (`x86_64 arm64`), and the Info.plist's `CFBundleShortVersionString`. Install the cask against it with a scratch tap whose `url` is the `.dmg`'s `file://`
path and `--appdir` in a scratch folder, with `HOMEBREW_NO_AUTOREMOVE=1` (else `brew uninstall` also removes the
Mac's unneeded formulae). A copy with the release's bundle id hands itself to an installed Nouride Home that runs
(single instance) and exits.

## Tests

- Crates: `cargo test` in each, on Linux, no screen: `for d in crates/*/; do (cd "$d" && cargo test -q) || exit 1; done`.
  The rules ported from Android keep Android's test cases, one for one, so a difference is visible; those both apps
  implement are also in `spec/fixtures/`, read by `crates/*/tests/spec_*.rs` and by the Android tests.
- UI: `cd apps/desktop && bun test` (the words, the sections and their shortcuts, the dashboard window's new-tabs script,
  formatting) and `bun run build`. Pictures of the screens without a Mac: `bun run build:fixture` (Tauri's API mocked
  by `apps/desktop/fixtures/`, never in the app's bundle) and `experiments/2026-11-16-desktop-layout/render.mjs`.
- A change carries a test that fails without it: break it, see it red, put it back, and say "sabotage: ..." in the
  commit body.

## Testing on a Mac (over ssh)

The owner's Mac is reached with `ssh mac`. The owner's own Nouride runs there (`~/nouride`, LaunchAgent
`tech.nouverse.nouride`, port 18254) and benchmark containers on 18354 and 18454: never stop, update, sign in to or
write to any of them. Test only Nouride Home Dev, which installs into
`~/Library/Application Support/tech.nouverse.nouride.home.dev/` and runs on 18264/18266 under the label
`tech.nouverse.nouride.home.dev.nouride`.

- Work in `~/nix-work/nouride-home` (rsync the tree there, without `target/` and `node_modules/`).
  rustup is user-level (`. ~/.cargo/env`); Bun is `~/.bun/bin/bun`; `zsh -lc` does not put either on PATH.
- Before and after every run: `scripts/mac-guard.sh` records the sha256 of
  `~/Library/LaunchAgents/tech.nouverse.nouride.plist` and the PID of `launchctl list tech.nouverse.nouride`, and
  fails when either changed.
- The e2e hooks (Dev build only, `apps/desktop/src-tauri/src/e2e.rs`): run the app's binary again with `--e2e <action>` and the
  running app does it (single instance): `dump` (the state as JSON into `<data>/e2e/state.json`), `place-here`,
  `place-remote <address>`, `start`, `stop`, `open-dashboard`, `close-dashboard`, `close-main` (both as the window's close
  button: Nouride Home's window is destroyed, the dashboard's hidden and destroyed after ten minutes, or after the
  milliseconds in `<data>/e2e/dashboard-kept-ms` in a Dev build), `show <home|connect|versions|settings|logs>` (makes the window again when it is closed),
  `dashboard-js <script>` (runs a script in the dashboard's window, as a click there would; it returns nothing, so a
  script that reads the page writes what it found into the address with `history.replaceState` for `dump` to show),
  `sheet [button's words]` (the question on the dashboard's window, "Go back to Nouride Home?": its words and
  buttons, and with a button's words a click on it; `dump` shows it as `question`, `null` when none is up),
  `alert [button's words]` (the menu bar's question, "Quit Nouride?" or "Stop Nouride server?", the same way; `dump`
  shows it as `alert`), `tray <item id>` (`open`, `start`, `stop`, `quit`, `updates`), `menu [item id]` (the menus at
  the top of the screen as JSON, each item with whether it is offered, and with `menu_settings`, `menu_home`,
  `menu_quit`, `menu_back` or `menu_forward` a press on that item; `dump` shows what Back and Forward were last told
  as `ways`),
  `terminate` (ends the app through AppKit, as the Dock's Quit and a logout do), `check-nouride-update`, `shot <name>`
  (a capture of the app's own window only, never the screen). `quit` ends the app as Quit does once answered: Nouride
  stops with it. `dump` shows `agent` (Nouride's plist) and `login` (the login item).
  `dump` gives each window's size and whether it is visible, and `null` for a window that is destroyed. Run by its login item the app
  has `--login` on its command line, which `scripts/e2e-mac.sh`'s `pgrep -fx` does not match: call the binary with
  `--e2e` directly then. While `<data>/e2e/no-browser` exists, a link the dashboard sends to the browser is
  only logged ("would go to the browser"): the browser is on the person's screen, so open it for real once, at the
  end, and say how many times you did.
- The first download from the dashboard's window makes macOS ask on screen whether the app may use the Downloads
  folder, and WebKit waits for the answer: the app stops answering its hooks until someone clicks Allow. Ask the
  person at the Mac before a first download test.
- Quit what you open (`--e2e quit`, which stops the Dev Nouride too), and remove only what you made: the Dev app's
  folder (Nouride's plist is in it), its LaunchAgent if loaded (`launchctl bootout
  gui/$(id -u)/tech.nouverse.nouride.home.dev.nouride`), and its login item
  (`~/Library/LaunchAgents/tech.nouverse.nouride.home.dev.login.plist`).
- A login can be tried without logging out: `launchctl bootstrap gui/$(id -u)` with the login item's plist runs it as
  launchd does at login.

