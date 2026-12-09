# Nouride Home for Android: what a person sees

The rules both apps share are in `../SKILL.md`; this page is the phone's.

## A phone server for people who are not technical

The person using this app wants their phone to keep Nouride running. They do not know what a log, a port, a process
or Debian is, and they should not have to learn. If a screen needs one of those words to make sense, the screen is
wrong, not the person.

## What is never shown by default

- Log lines, of the installer, of Nouride or of the app. Not a tail, not "the last error".
- File paths, package names, process states (`RUNNING`, `phase`), enum names, exit codes, exception messages, JSON.
- The words health, proot, Debian, rootfs, daemon, service, PID, SIGTERM, localhost, `127.0.0.1`.
- A port number on its own, or a URL a person has to type, where a button can open it or a share sheet can send it.
- Monospace text.

All of it lives on one screen of its own, **Technical Logs** (`ui/SupportActivity.kt`), reached from the end
of the More tab, "Technical Logs ›". It is for whoever helps: the technical state, the
address with its port, the app's events and Nouride's log, the log taking the rest of the screen and opening at its
end. Copy and Share send it all, Share straight into a chat. Never a box of log inside the scrolling status screen:
two scrolls in one another catch the wrong finger.

## Nothing over the screen

A dialog over the screen is only for a confirmation, before something the person may not have meant: **Stop Nouride
server** on More, and leaving the dashboard (`DashboardActivity`): "Go back to Nouride Home?", with Go back and Stay,
asked by Back at the dashboard's first page and by the dashboard's "Back to Nouride Home" on any page
(`spec/link-policy.md`). Everything else is said on the page (the owner,
2026-11-16): a new version is a card on Home, a permission Android needs is a sentence and a button on the card that
needs it, and a question with something to type is a screen of its own, with its back at the top as Versions and
Technical Logs have. `ModalsTest` lists every dialog the app builds, by the function that builds it: a new one changes
that list, and needs a reason that holds.

## The tabs

Three tabs along a bar at the bottom (`ui/BottomBar.kt`), each opened with the same header, the cat on its disc and
the tab's name, so no tab jumps in size: **Home** (the state and its one button), **Connect** (Nouride on another
device) and **More** (what is rarely needed). The open tab's icon sits in a soft pill; a dot on More says something
there needs the person. The bar is hidden while the first start sets Nouride up: its progress is the one thing to
watch. Back from Connect or More goes Home; from Home it leaves the app (`ui/Tabs.kt`).

## A wide screen

A tablet, a TV, a phone turned sideways or a wide split screen gets the desktop's shape, not the phone's stretched
(`spec/layout.md`, `ui/Sections.kt`). The window's width in dp decides, read as the screen is made; turning the phone or
resizing a split screen makes the screen again, and the open section carries over (More is Settings, and back).

| Width | What the person sees |
| --- | --- |
| under 720 dp | the phone: the bar at the bottom, as above, unchanged |
| 720 to 959 dp | the desktop's sidebar (`ui/Sidebar.kt`) and one column |
| 960 dp and up | the sidebar, and two columns where a page has them |

- **The sidebar**, white, down the left, 228 dp: the cat on its disc and "Nouride Home" on top, then **Home**,
  **Connect**, **Versions and updates**, **Settings**, and **Technical Logs** set apart at the bottom, each an icon and
  its name; the open one in the lavender pill. A dot on Versions and updates while an update waits, on Settings while
  the phone may stop Nouride with the screen off. It scrolls when the screen is too short for it (a phone turned
  sideways), so Technical Logs is never cut off. No sidebar before the first question is answered nor while the first
  setup runs: the question, or the setup's progress, stands alone in the middle of the screen.
- **More's split**: Settings holds More's cards (where Nouride runs, keeping it running, the appearance, Stop
  Nouride server); Versions and updates and Technical Logs are the same pages as the phone's screens of their own
  (`ui/VersionsPage.kt`, `ui/LogsPage.kt`), drawn in the page with its name on top and no back arrow. Words that send
  the person to More say Settings there (`home_battery_banner_settings`, `where_stops_here_settings`).
- **Pages**: the section's name in Fredoka on top (the cat is in the sidebar), then the content, centred at a readable
  width: 960 dp, Settings 720 dp; Technical Logs takes the whole page, its summary scrolling in the log's own box, as a
  wide screen is often short. From 960 dp: Home's state card with the updates and the battery line beside it; Connect's
  code on the left, the switch over the address beside it; the two version cards side by side. A column with nothing in
  it gives its room to the other, which stands centred (`ui/Columns.kt`).
- **A remote**: every item is reached with the D-pad and ringed (`FocusRing`, in the pill's own corners). Focus starts
  on the open section; Left from the page goes back to it, not to whichever item lies nearest; Up and Down look only on
  their own side, the sidebar or the page, and stop at its ends; Right goes to the page (`SidebarLayout`,
  `SidebarFocus`). Back from any section goes Home, the remote with it, and from Home it leaves the app.
- **Short screens**: a wide screen is often short (a TV is 540 dp tall, a phone turned sideways about 340 dp), so the
  cat on Home's card and the first question is drawn smaller there (150 dp, Connect's 120 dp), and the card with its
  button fits a TV.

## Home

On a phone without Nouride, before anything runs, the first screen asks the one thing the app cannot answer for the
person: where Nouride should run (`server/Place`). Two answers, plain words: **Run it on this phone**, which starts the
first setup at once (the press is the person asking for it), and **Use Nouride on another computer**, which opens the
address screen. A phone that already has Nouride on it (an update over an install older than the question) is never
asked: it is "this phone".

The address screen (`ui/AddressActivity.kt`) is a screen of its own, as Versions is: its back and "Nouride on another
computer" at the top, then one card, "Type the address you open it at.", one field in DM Mono with a web-address
keyboard (up as the screen opens) and `nouride.example.com` as its hint, filled with the last address given, then
Connect and Cancel. Connect, once the address answers, keeps it and opens Home; Cancel and back return to where the
person came from, the first screen or More, with nothing changed. What is wrong is said under the field, in its own
sentence (`ui/AddressForm.kt`): nothing typed, an `http://` address that is not on a private network ("Over the
internet Nouride Home only opens https:// addresses: your password would travel unencrypted."), something that is not
an address, and an address nothing answers at, which
Connect checks once before taking it ("Checking…"), as a typo is the likeliest cause. An address that is opened unencrypted (`192.168.0.20:18254`, a
private address over http) says so as it is typed, in a muted line of its own under the field, not as an error: "Not
encrypted: use this on your own network or your tailnet." While Nouride runs on this phone, the screen says first, on
pink, that its server stops and its agents stop answering until the person switches back in More.

Answered "another computer", Home keeps its one card and one button, for that computer's Nouride: its `/health` is
asked when the screen opens and on Try again (`server/RemoteReply`), and the card says "Nouride is running" with the
thumbs up, "Nouride isn't answering" with the unplugged cat and Try again (no answer, or a tunnel whose computer is
off), or "Nouride is on another computer", "Open it to sign in." with the waving cat when a page stands in front of it
(Cloudflare Access). Under the sentence, the address as it is typed (`RemoteHost.shown`), in DM Mono in a soft pill. Try again says
"Reconnecting to Nouride", "Checking that the other computer answers.", with the cat on its scooter and no button,
until the answer is in and for at least a second, never the last answer or the waving cat with Open while it asks
(`spec/remote-state.md`).

Answered "this phone", one sentence of state, in plain words, and one main button. Each state has its own sentence and
its own button:

| State | What the person reads | Main button |
| --- | --- | --- |
| Stopped | "Nouride is off." | Start |
| First start: unpacking, installing | "Setting up Nouride. This takes a few minutes the first time; keep the phone on Wi-Fi and plugged in." with a progress bar | (none; Cancel as a text button) |
| Starting | "Starting Nouride..." | (none) |
| Running and answering | "Nouride is running." | Open Nouride |
| Restarting on its own | "Nouride stopped for a moment and is starting again." | (none) |
| Failed | What went wrong in one sentence, and what to do: "Nouride could not start. Check that the phone is on Wi-Fi, then try again." | Try again |
| This phone cannot run it (`server/DeviceSupport`: a 32-bit kernel) | "Nouride can't run on this phone. This phone's system is too limited for Nouride. You can still open a Nouride that runs on another computer, at home or in the cloud." with the unplugged cat | Use Nouride on another computer |

The first start shows a real bar under the sentence (`server/SetupProgress.kt`): what is happening now in plain words
("Downloading and installing Nouride"), "Step 4 of 5" and the percent. It never goes back and reaches 100 only when
Nouride answers. A later start is seconds long and only says it is busy.

Under the main state, only what a person acts on:

- **Open Nouride**: the dashboard inside the app, already signed in. Not a URL to copy, and never a login page on
  the phone: the app makes the dashboard account on the first start (`server/FirstAdmin.kt`) and keeps the dashboard
  signed in with a device token, again whenever it reaches its sign-in page, Sign out included
  (`signin/DeviceSignIn.kt`, `spec/device-sign-in.md`). No password is ever shown; a person who wants the dashboard
  elsewhere sets their own in the dashboard. A file the
  dashboard downloads goes to the phone's Downloads under its own name (`ui/DashboardDownloads.kt`,
  `spec/downloads.md`), with a short line when it is there, did not download, or does not fit. A PDF is not kept
  but read: opened or downloaded, it is shown on a screen of its own (`ui/PdfActivity.kt`, `spec/file-opened.md`),
  as Versions is, with its back and the file's name at the top, then Share and Save to Downloads; its pages one under
  another, two fingers or a double tap to zoom, a remote's arrows to scroll. Back, the bar's or the phone's, returns
  to the dashboard where it was. What went wrong is said in the middle of that screen, never over it: the file did
  not arrive (Try again), or it cannot be drawn (it can still be saved or shared).
- **A new version of Nouride** (`ui/NourideUpdateCard.kt`, `update/NourideNotice.kt`): while this phone's Nouride
  answers and its update route says a newer one can go in, a small card at the top, "A new Nouride is ready", the
  version and that the agents, chats and settings stay as they are, and Update, which opens Versions and updates and
  starts the update there, where its progress and restart are followed. Asked when the app opens (15 minutes apart at
  most) and twice a day from the service; gone by itself once Nouride runs that version. Never while Nouride runs on
  another computer. More carries the dot and its Versions line says it too (`ui/UpdateNotices.kt`).
- **Keep running with the screen off**: only while the phone may stop the app, one amber line, "Nouride may stop when
  the screen is off. Fix it in More ›", which opens More, where it is fixed.
- **A new version of the app** (`ui/UpdateCard.kt`, its sentence and button `ui/UpdateLooks.kt`): a small card at
  the top until it is installed, "A new version is ready", the version and that Nouride and the agents stay as they
  are, and Update: the download's percent, then "Almost done. When your phone asks, tap Update." The card is the only
  place it is offered: nothing comes over the screen for it, not even the first time. Android 8 and later first need
  the person to allow installing from the app: the same card says so in one sentence with Allow, which opens that
  setting, and the update goes on when they come back. Nothing of it shows while the first start sets Nouride up.
  Words only: no version code, sha, URL or file name; a failed download says to check the Wi-Fi and try again.

On such a phone the first screen asks nothing: it says the same sentence, and its one button is Use Nouride on
another computer. Try again is never offered there: nothing the person does on this phone changes the answer.

## Connect

On top, once Nouride is installed, a switch: **Open from other devices**, "Let a tablet, a computer or another phone on
the same Wi-Fi open Nouride. Turn it off on a Wi-Fi you don't trust." On as installed. Off, Nouride answers only this
phone (the app's own dashboard keeps working) and the card under it says "Only this phone can open Nouride"; a change
says "Nouride starts again for a moment", which it does, for about a second.

While Nouride runs on another computer the tab shows that computer instead, the same card as below for its address
(the code, the address as it is typed, Copy and Share address), with no switch and no Wi-Fi needed: this phone
runs nothing for the switch to open, and the address works from anywhere.

On this phone, only when Nouride answers, others may open it, and the phone is on Wi-Fi: "Open Nouride on another device", one sentence, a QR code a
tablet's or a phone's camera opens (`ui/QrCode.kt`, dark on white in both themes, as a camera reads contrast), the
address large in a soft pill, Copy and Share address, and how to sign in there: "Use the username and password you
chose when you set up Nouride." Before that, the cat and "Nouride isn't running yet" with Go to Home; off Wi-Fi, "This
phone isn't on Wi-Fi". Never an address that leads nowhere, and never `http://10.x.x.x:18254/...` in a sentence.

## More

- **Where Nouride runs**, first: **This phone** or **Another computer**, side by side as Appearance's choices are.
  This phone switches at once and starts Nouride here; Another computer opens the address screen, filled with the last
  address given. Under the choice, one sentence, and while it is another computer its address and Change address.

Keeping it running and turning it off are not this phone's business while Nouride runs on another computer, so both
go away with it. Versions and updates keeps this app's card only, as its own Nouride's version
is that computer's.

- **Keep Nouride running**: a green check and one sentence once the phone lets Nouride run with the screen off; before
  that, why ("Your phone may stop Nouride to save battery.") and Allow. On Xiaomi's phones (Xiaomi, Redmi, POCO), Start
  again after a restart: some of them keep Nouride off after a restart without Autostart, so the card says so as a
  maybe, and Open settings goes straight to Security's Autostart list, where the person turns on the app by the name
  the list shows (`PowerSettings.asksForAutostart`, `PowerSettings.autostartSettings`). Allow already sets HyperOS's
  battery saver to No restrictions (both builds showed it on the owner's phone), so the card does not ask for it.
- **Appearance**: Same as phone, Light or Dark, side by side; a choice applies at once, to every screen and to the
  dashboard (`ui/Appearance.kt`).
- **Versions and updates ›**: the two versions in one line ("Nouride Home 0.1.8, Nouride 0.8.25"), or that a new
  Nouride Home is ready. It opens a screen of its own (`ui/VersionsActivity.kt`) with two cards, the same shape each:
  what it is, its version, one sentence of where its update is, and one button.
  - **Nouride Home**: Check for updates (asks the feed at once), then "Update to 0.1.9", the same download and
    install as Home's card (`AppUpdater`). Before Android lets the app install, the card asks for that with Allow,
    as Home's does.
  - **Nouride**: Check for updates, then "Update to 0.8.26" in one press: the download with its percent, the install,
    and "The update is in" with when Nouride starts again (now, once the agents are not busy, or once their background
    work is done). The card follows Nouride back and says the new version. Off, it says to turn Nouride on; a download
    started on the dashboard is followed, then offered as "Install the update".
  The sentences and buttons are `ui/VersionLooks.kt`, pure and tested, as the status screen's are.
- **No button for Nouride's files.** Taking Nouride's chats, memories, agents and files out, or to another device, is
  Nouride's own Export and import, in the dashboard's Settings: one file Nouride can read back. The app makes no copy
  of its own (it had a zip on this tab, taken out before 0.2.1 was released).
- **Stop Nouride server**: amber words, not a button, so it is never pressed by mistake. It asks once: "Stop Nouride
  server?", "Your agents stop answering until you start it again.", Stop and Cancel.
- **Technical Logs ›**, last.

## On a TV

The same app runs on Android TV and Google TV, used from the sofa with a remote.

- **Words**: Android reads `res/values-television` on a TV. Every sentence that calls the device a phone, taps, or
  takes Wi-Fi as the only network has its TV form there ("Run it on this TV", "Select to update"), and
  `TelevisionWordsTest` fails on a new one without it. A new sentence of that kind gets its TV form in the same change.
- **Where the remote is**: a lavender ring around what the D-pad has reached (`ui/FocusRing`), on every screen. A new
  screen calls `FocusRing.follow(this)` (`FocusRingTest`). Every button is reached with the arrows; nothing is reached
  only by touch.
- **Keep Nouride running**: Android TV offers no way to let an app run unrestricted, so the card, Home's reminder and
  More's dot are not shown there (`PowerSettings.keepRunning`).
- **Connect** works on a network cable as on Wi-Fi.
- **The shape**: a TV is a wide screen (above): the Google TV Streamer is 960 × 540 dp, the sidebar and two columns.
- **The launcher**: the banner is the cat's head on lavender and "Nouride Home" (on yellow, "Nouride Home Dev"), made
  by `scripts/make-icons.py`.

## How it looks

Fun and calm: the Nouride cat, soft colours, round shapes, big touch targets.

- **The cat changes with the state** (`ui/StatusLook.kt`, the poses in `res/drawable-nodpi/mascot_*.webp`). It is
  Nouride's soft mascot, the tuxedo cat in the lavender hoodie, and each pose means what it means in the dashboard
  (Nouride's design rules, `.agents/skills/nouride-contributing/references/design-rules.md` in the nouride repository):
  waving when off and while turning off, riding its scooter while setting up or starting (it floats gently), thumbs up
  when running, sad beside an unplugged cable when something failed or there is no Wi-Fi. A pose is copied from nouride's
  `packages/shared/assets/mascot/` (or `docs/design/mascot/` for one the dashboard does not draw yet) and trimmed to
  the cat, as the screens size it by height: `magick <pose>.webp -trim +repage -strip -quality 92 -define
  webp:alpha-quality=100 mascot_<name>.webp`.
- **Nouride's soft colours**, the dashboard's (its `main.css` and the design rules), in `res/values/colors.xml`: a
  cream page and white cards; the peach pastel `#F08A6C` for the one main button, with ink words on it, never white;
  lavender for where the person is (the open tab, the appearance chosen on More); sage mint for what is moving or done
  (the progress bar, the card when Nouride is running); pink for what needs the person (the card when it failed, the
  battery reminder and its dot). While Nouride starts, the card is plain white and the mint bar moves. Words in a colour
  take its deepened shade (`brand_text`, `place`, `good`, `warn`), which reads at AA on the card and on its tint; a
  new colour or a new pair is checked to 4.5:1 in both themes before it ships. No pure black, no saturated red. The
  night palette (`values-night`, the dashboard's violet grey) is used when the phone is dark or Dark is chosen on More.
- **Type**, the dashboard's (`ui/Fonts.kt`, the files in `assets/fonts` with their OFL licences): Fredoka 500 for
  headings, a little tight; Manrope for everything else, semibold where words are bold; DM Mono for an address and the
  logs. A screen says only a size and whether it is bold: bold from 17sp is a heading, smaller bold a label.
- **Soft and floating**, as the dashboard's look: cards with 22dp corners, a hairline and a soft shadow in the theme's
  shade (`ui.card`, `ui.float`; Android 9 and later, plain before); the card that says how Nouride is lit like the
  dashboard's greeting, the mood's colour at its left and peach at its right (`ui.hero`); the page cream with a faint
  lavender light at its top right (`ui.page`); the tab bar a floating card too. Buttons are pills; the main one is 56dp
  tall, full width, and glows faintly in its own peach, which nothing else does.
- **The icon** is the cat's head on pastel lavender (`mipmap/ic_launcher`, `drawable-nodpi/icon_cat.webp`: the
  dashboard's head with its sparkles cut, and a margin so a round disc never cuts its ears); the notification's small
  icon is a white paw (`drawable/ic_notification`), as Android draws small icons as a silhouette. The developer's build, "Nouride
  Home Dev", is the same cat on yellow (`apps/android/app/src/debug/res`), on its icon and at the top of its screen, so the two
  apps on one phone are never mistaken for each other.
- No third-party UI library: the pieces are in `ui/Ui.kt`.

## Words

- The app is "Nouride Home"; what it runs is "Nouride", never the server, the daemon or the service, except the one
  control that stops it, **Stop Nouride server** (the owner, 2026-11-28; the computer's words). Say "the phone", not
  the device.
- Times as people say them: "a few minutes", "just now". Not timestamps.
- Every string is a resource in `res/values/strings.xml`. The app is English only, whatever language the phone is
  set to (the owner, 2026-11-07): no `values-<language>` folder. Plain everyday English: "Nouride is running.", not
  "The server is in the running state."
- No exclamation marks, no emoji, no jargon.

## The notification

The foreground service must show one: Nouride runs only while something shows it, and on the phone this is it. It
says the state in the same words as the screen ("Nouride is running") and
nothing technical. Tapping it opens the status screen. It has no log line and no address. When a new version of the
app is waiting, its second line says "A new version is ready. Tap to update."; of Nouride, "A new Nouride is ready. Tap to
update."; of both, "Updates are ready. Tap to update." (`UpdateNotices`).

## Errors

A failure the person can fix says how in one sentence (no Wi-Fi, no space left, battery setting). A failure they
cannot fix says so plainly and offers Try again and the "Technical Logs" link. Never
a stack trace, never a raw message from Linux or Android. When Nouride does not answer the dashboard, the leaning cat
and "Nouride isn't answering" with Try again and Back to Nouride Home stand in for the WebView's own error page
(`DashboardActivity`, `LinkPolicy.unreachable`).

## Checking a change

- Read every new screen and message as someone who has never used a computer for work would. If a word needs
  explaining, replace it.
- Test the state-to-words mapping as a unit test (the sentence and the button for each state), so a new state cannot
  ship without words.
- Look at it on a real phone, in the light and the dark theme, and say in the change that you did.
