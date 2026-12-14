# Nouride Home for desktop: what a person sees

The rules both apps share are in `../SKILL.md`; this page is the computer's.

## A computer's Nouride for people who are not technical

The person using this app wants their computer to keep Nouride running, or to open the one they have elsewhere. They do
not know what a log, a port, a process or launchd is, and they should not have to learn. If a screen needs one of those
words to make sense, the screen is wrong, not the person. The app mirrors Nouride Home for Android: the same
questions, states, sentences and cat. Where this page does not say otherwise, the Android app's page
(`android.md`, beside this one) holds, with "computer" for "phone".

## What is never shown by default

- Log lines, of the installer, of Nouride or of the app. Not a tail, not "the last error".
- File paths, bundle ids, process states, enum names, exit codes, error messages from Rust or macOS, JSON.
- The words health, daemon, launchd, LaunchAgent, plist, service, PID, localhost, `127.0.0.1`.
- A port number on its own, or an address a person has to type, where a button can open it or Copy can take it.
- Monospace text, except an address (DM Mono, in a soft pill) and Technical Logs.

All of it lives on **Technical Logs** (`apps/desktop/src/modules/logs`), set apart at the bottom of the sidebar: the technical state, the
address with its port, the app's events, the installer's log and Nouride's, the log taking the rest of the window and
opening at its end, and Copy.

## The window

A desktop window, not the phone's screen made wider: 980 × 640 when it opens, resizable down to 560 × 520
(`apps/desktop/src-tauri/tauri.conf.json`, and `tauri.dev.conf.json` for the Dev build). On macOS the title bar is an overlay with
the title hidden: the sidebar runs up under the window buttons and leaves them room, and a 32 px strip along the top
moves the window (`data-tauri-drag-region`). Linux and Windows keep the system's own title bar. Closing the window keeps the app in the menu
bar, and Nouride running.

**Windows live while they are open, the dashboard's ten minutes longer.** Closing the app's window destroys it, and its
WebKit processes with it (on a Mac, about 25 MB). Closing the dashboard's hides it: opened again within ten minutes
(`looks::window::DASHBOARD_KEPT_MS`) it is shown as it was, at the same page with nothing loaded again, which far from
the Nouride it shows is seconds saved; hidden longer, it is destroyed with its WebKit processes (70 to 200 MB, growing
with use; `experiments/2026-11-16-modals-memory`). A kept dashboard of another place (Nouride here, then another
computer) is loaded again for the place it is now. The app stays in the menu bar. Whatever shows a window makes it
again when it is gone: the menu bar, a Dock click, Open Nouride, the dashboard's back.

**Open Nouride is how the app opens.** The menu bar's Open Nouride, a Dock click with no window shown, opening the app
again and the app's own start all show the same window (`looks::tray::open_target`, `windows::open_nouride`): the
dashboard, signed in, when there is one to reach; Nouride Home's window before the first question is answered and
while Nouride is off, starting, failed or not answering, since Home says so and has Start. Opening the dashboard closes
Nouride Home's window, so closing the dashboard leaves no window and nothing comes forward in its place: Nouride Home
comes back through the dashboard's "Back to Nouride Home", or the menu bar's items that name one of its pages. A
dashboard already on screen is brought forward at the page it is on. So a window is looked up by its label
each time it is needed, never kept (`windows::main::show`, `windows::dashboard::open`); the app's window is made from
its config at the screen asked for (`looks::window::main_page`, read by `startSection`), the dashboard's signed in
again as it opens. Closing the last window does not quit the app (`looks::window::exits`); Quit does, and Nouride
stops with it (below).

**Nouride runs only while the app shows it** (the owner, 2026-11-28): the menu bar's icon is how a person knows
Nouride is on, so Nouride never runs without it (`service::rules`).

- **Opening the app starts Nouride.** Its start, a Dock click, opening it again and Open Nouride start this
  computer's Nouride first when the app installed it and it was stopped (by Quit or by Stop), then show what Open
  Nouride shows: Nouride Home while it starts, the dashboard once it answers (`windows::start_if_stopped`).
- **Quitting the app stops Nouride.** Quit Nouride asks first while Nouride runs here, then stops it and the app goes;
  with Nouride on another computer or stopped, it goes at once. The Dock's Quit and a logout end the app through the
  system and stop Nouride unasked. Only a crash leaves Nouride running, and opening the app again brings the icon
  back. The restart that finishes the app's own update leaves Nouride as it is.
- **The app opens at login, not Nouride.** Nouride's LaunchAgent is kept in the app's folder, where launchd does not
  load it on its own; the app's own login item opens the app at login, which starts Nouride and opens no window
  (`service::login`). The login item is there only while Nouride runs on this computer.

**A modal only for a confirmation.** Nothing stands over a window but a question that confirms something the person
pressed. The app's window has one, Settings' Stop Nouride server (`commons/components/Dialog.tsx`); the dashboard's
has one, "Go back to Nouride Home?", a sheet of the system's own since the page there is Nouride's
(`windows/dashboard.rs`); the menu bar has two, "Quit Nouride?" and "Stop Nouride server?", the system's alert over
every window since the menu bar has no window of its own (`questions.rs`, words in `looks::ask`). A
form, a choice, a message or an address opens in the page, where the person already is, and no other native dialog is
ever shown (`apps/desktop/tests/modals.test.ts` holds both).

**The sidebar** (`commons/components/Sidebar.tsx`, the logic in `commons/lib/sections.ts`), on a slightly tinted
surface down the left: the cat on its disc and "Nouride Home" at the top (with a yellow Dev badge on the Dev build), then
**Home**, **Connect**, **Versions and updates**, **Settings**, and **Technical Logs** set apart at the bottom. They are
siblings: none opens "inside" another, so there is no Back between them. The open one sits in the soft lavender pill; a
dot on Versions and updates says an update waits there. Cmd+1 to Cmd+5 open them in that order (Ctrl on Linux and Windows).

**Responsive**, from the window's width and the content's (`@container` on each page, Tailwind's container variants).
The breakpoints and the sections are shared with the Android app's wide screens: `spec/layout.md`, its cases read by
`apps/desktop/tests/layout.test.ts`.

| Window | Sidebar | Content |
| --- | --- | --- |
| about 960 px and up | labels, 228 px | Home in two columns, Connect's code beside the switch and the address |
| 720 to about 960 px | labels | one column: Home's facts under the state card; Connect's switch over the code and the address |
| under 720 px | an icon rail, 64 px: the cat on top, icons with their name as a tooltip and for a screen reader, the dot still on Versions | one column, one card under another |

There is no bottom tab bar at any width: a narrow window is still a desktop window. Nothing may be cut, overlap or
scroll sideways at any width from the minimum up. Each page keeps a readable width on a wide window (960 px, Settings
720 px); Technical Logs takes the whole content area. A page opens with its name in Fredoka, nothing else in its header
but Technical Logs' Copy.

No sidebar before the first question is answered, nor while the first setup runs: its progress is the one thing to
watch, alone in the middle of the window (`looks::sidebar`).

## Where Nouride runs (the first screen)

On a computer where the app has not installed Nouride, before anything runs, the first screen asks the one thing the
app cannot answer for the person: "Where should Nouride run?", "Run it on this computer, or open a Nouride you already
have on another computer, at home or in the cloud." Two answers: **Run it on this computer**, which starts the first
setup at once (the press is the person asking for it), and **Use Nouride on another computer**, which opens the address
card.

The address card is a round card in the app's look: "Nouride on another computer", "Type the address you open it at.",
one field in DM Mono with `nouride.example.com` as its placeholder, then Connect and Cancel. What is wrong is said under
the field, in its own sentence, Android's words: nothing typed, an `http://` address that is not on a private network,
something that is not an address, and an address nothing answers at, which Connect checks once ("Checking…"). An
address opened unencrypted says so as it is typed, in a muted line of its own: "Not encrypted: use this on your own
network or your tailnet." While Nouride runs on this computer, the
card says first, on pink, that its server stops and its agents stop answering until the person switches back in
Settings.

The screen is one centred column: the waving cat, the question and its sentence, then the two answers side by side as
two big choice cards (an icon, the answer, one line under it: "Nouride Home installs it and keeps it running.", "Type the
address of a Nouride you already have."), one under the other in a narrow window. The address card takes the answers'
place in the same column; in Settings it opens as a section of the place's card, under the choice (below).

**On Windows**, where Nouride does not run yet, the app opens a Nouride on another computer only. The first screen is
the same question with the same two answers: **Run it on this computer** is still there, marked **Coming soon** in a
small lavender pill, never hidden and never a dead grey button, and **Use Nouride on another computer** is the main
one. Pressed, Run it on this computer starts nothing and says so under the answers, in one sentence: "Nouride will run
on Windows in a later version.", with Use Nouride on another computer beside it as words to press. In Settings, This
computer says the same sentence under the choice and changes nothing. Everything else is the other systems' remote
mode: the address card, Home's card for the other computer, Connect, the dashboard's window. The code is there and
has never been built or run on Windows (`home-contributing`, `references/desktop.md`).

## Home

Another computer: one card, one button, from that computer's `/health`, asked every 30 s (`place::remote_reply`). Open
Nouride opens its dashboard at once, with no question first, unless the last answer was that it is down; then it asks
once more, and shows the cat with Try again if it still does not answer (`place::remote_reply::asks_first`). With no
answer yet, the dashboard's own page says whether it is reconnecting. The card: "Nouride is running"
with the thumbs up, "Nouride isn't answering" with the unplugged cat and Try again, or "Nouride is on another computer",
"Open it to sign in." with the waving cat when a page stands in front of it. Under the sentence, the address as it is typed
(`remote_host::shown`), in DM Mono in a soft pill. Try again says "Reconnecting to Nouride", "Checking that the other computer
answers.", with the cat on its scooter and no button, until the answer is in and for at least a second, never the last
answer or the waving cat with Open while it asks (`spec/remote-state.md`).

This computer: one sentence of state and one main button, from `looks::status`:

| State | What the person reads | Main button |
| --- | --- | --- |
| Off | "Nouride is off" / "Press Start, and this computer becomes the home of your AI assistant." | Start |
| First setup | "Setting up Nouride" / "This takes a few minutes the first time. Keep the computer on and online." with the bar | (none) |
| Starting | "Starting Nouride" / "Almost there." | (none) |
| Running, not answering yet | "Nouride is waking up" / "It will be ready in a moment." | (none) |
| Running and answering | "Nouride is running" / "Your assistant is ready. You can close this window: Nouride keeps running." | Open Nouride |
| Restarting on its own | "Nouride is starting again" / "It stopped for a moment. There is nothing you need to do." | (none) |
| Stopping | "Stopping Nouride server" / "Just a moment." | (none) |
| Failed | "Nouride could not start" / "Check that the computer is online, then try again." | Try again |
| Already on this computer (not the app's) | "Nouride is running" / "It was already on this computer. Nouride Home opens it." | Open Nouride |

The first setup's bar (`daemon::progress`): what is happening now ("Downloading Nouride", "Installing Nouride",
"Turning Nouride on for the first time"), "Step 2 of 3" and the percent. It never goes back and reaches 100 only when
Nouride answers.

Under the state card, its one main button. Beside it when there is room (under it otherwise), what a person may want
to read, never a port, a path or a process state:

- **A new Nouride is ready**, when one waits (a small card, "Nouride 0.8.40 is ready. Your agents, chats and settings
  stay as they are.", Update, which opens Versions and updates and starts the update there). Never while Nouride runs
  on another computer.
- One card of facts: **Where Nouride runs** ("This computer", or the other computer's address in its pill, the only
  place Home shows it); **Versions** ("Nouride Home 0.1.0", and "Nouride 0.8.39" while it runs here; a new Nouride
  Home's line when one waits, opening Versions and updates); **Open from other devices** (on, off, or as the other
  computer or the Nouride already here was set up) with Go to Connect.

## Connect

This computer, once Nouride is installed by the app: a switch, **Open from other devices**, "Let a tablet, a phone or
another computer on the same network open Nouride. Turn it off on a network you don't trust." Off as installed. A
change says "Nouride starts again for a moment". Off: "Only this computer can open Nouride". On and answering: "Open
Nouride on another device", a QR code (dark on white in both themes), the address large in a soft pill, Copy, and how to
sign in there. Not answering: the cat, "Nouride isn't running yet" and Go to Home. No network: "This computer isn't on
a network".

Another computer: that computer's address and its code, Copy, "Sign in with that Nouride's username and password.", no
switch.

With room, the code stands on the left and the switch over the address beside it; in a medium window the switch spans
the top with the code and the address side by side under it; in a narrow one: the switch, the code, the address.

## Versions and updates

Android's two cards (`looks::versions`), side by side when there is room: what it is, its version, where its update is,
one button. The sidebar's dot sits on it while an update waits.

**A new Nouride Home** is looked for as Android looks for one: when the app opens (15 minutes apart at most) and
twice a day while it runs, never in the Dev build. When one is out it is said where Android says it, the menu bar's
line in place of the notification's ("A new version of Nouride Home is ready"), the dot and Home's versions line, and
once per version in a notification of the system's, since the menu bar's line is read only when its menu is open:
"A new version of Nouride Home is ready", "Nouride Home 0.2.5 is ready. Nouride and your agents stay as they are."
(macOS asks the person once whether the app may notify; with a no, the rest still says it). Its click, and the menu
bar's line, open this screen, where the app's card says "Version 0.2.5 is ready. Nouride and your agents stay as they
are." with **Update to 0.2.5**: one press downloads it ("Downloading 0.2.5… 42%" with the bar), checks it, puts it in
("Almost done. Nouride Home starts again by itself.") and starts the app again, Nouride running through it. A check
that could not ask says nothing and keeps the last answer; the card never stays on "Checking…".

## Settings

One page of grouped sections, as a computer's settings window has them (a group's name above its card), not a list of
rows that open other screens:

- **Where Nouride runs**: one sentence, and This computer or Another computer as a choice; on another computer its
  address and Change address. Another computer (or Change address) opens the address as a section of the same card,
  right under the choice, never over the window: "Nouride on another computer", the pink warning while Nouride runs
  here, the field, Connect and Cancel. The choice shows Another computer while it is open; nothing changes until
  Connect works. Cancel, or pressing This computer, closes it and leaves the place as it was
  (`modules/settings/placeChoice.ts`).
- **Appearance**: "Nouride Home and Nouride's window look this way.", Same as computer, Light, Dark; applies at once
  to the app and to the dashboard's window.
- **No button for Nouride's files.** Taking Nouride's chats, memories, agents and files out, or to another computer,
  is Nouride's own Export and import, in the dashboard's Settings: one file Nouride can read back. The app makes no
  copy of its own (it had a zip here, taken out before 0.2.1 was released).
- **Nouride on this computer** (installed by the app, while it may be stopped): one sentence, "Stop it when you
  don't need it. It starts again when you press Start on Home or open Nouride Home again.", and **Stop Nouride
  server** in amber words, not a button. It asks once, the one modal on the app's window: "Stop Nouride server? Your
  agents stop answering until you start it again.", Stop and Cancel.

## The menu bar

The icon is the cat's head as a template image (macOS draws it in the menu bar's colour). The menu, top to bottom
(`apps/desktop/src-tauri/src/tray.rs`, words from `looks::tray`):

1. The state, greyed: Home's title ("Nouride is running").
2. The update notice when one waits: "A new Nouride is ready", "A new version of Nouride Home is ready", or "Updates are
   ready", which opens Versions and updates.
3. Open Nouride: the dashboard, or Nouride Home when there is no dashboard to reach (above). The menu has no Open
   Nouride Home.
4. Start Nouride server or Stop Nouride server (this computer, installed by the app). Start starts it at once. Stop
   asks first, "Stop Nouride server?", "Your agents stop answering until you start it again.", Stop and Cancel, then
   stops it at once; the app stays in the menu bar.
5. Quit Nouride: the app and Nouride with it. While Nouride runs here it asks first, "Quit Nouride?", "Your agents
   stop answering until you open Nouride again.", Quit and Cancel; otherwise the app goes at once.

The menu bar's icon is the cat's head in its helmet, turned as in the app icon, with the brim's line and the N cut out
of the silhouette (`icons/tray-helmet.png`, from `scripts/make-icons.py`). The N is a thin round stroke, turned with
the head and centred between the ears; it is drawn larger than in the app icon, or it would not read at 22 points. The
plain silhouette, `icons/tray.png`, is kept and still made by the script, though the app no longer draws it.

The Dev build's icon carries a dot in its lower right corner, cut out of the head (`icons-dev/tray-helmet.png`), and
its state line starts with "Dev · ", so it is told from the release app beside it. The release build's menu does not
change.

## The menus at the top of the screen

Tauri's own menus stay (the app's, File, Edit with copy and paste for the dashboard, View, Window, Help), with two ways
to Nouride Home's window that need nothing from the dashboard's page, so a page that breaks never leaves the person
without one (`apps/desktop/src-tauri/src/app_menu.rs`): Settings… (⌘,) under About in the app's menu opens Settings,
and the app's name at the end of the Window menu opens Home. The app's menu ends with Quit Nouride (⌘Q), the menu
bar's, in place of the system's own Quit, which would end the app with no question.

The View menu starts with **Back** (⌘[) and **Forward** (⌘]), the dashboard's window's, as a browser has them. Each is
greyed while it can do nothing (`link_policy::ways`): both while another window is in front; Forward until a Back left
a page ahead. Back is the dashboard's own Back: a page back, and at the first page "Go back to Nouride Home?". A
mouse's two side buttons press the same two over the dashboard's window (`mouse.rs`), and the two-finger swipe pages
back and forward as it does in Safari (`spec/link-policy.md`). So anything the dashboard shows in its window, a file's
preview included, has a way back that does not depend on the page drawing one (the owner, 2026-12-09).

One of them is seen too. Over a page of Nouride's that is none of the dashboard's, a file opened as it is (a PDF in
WebKit's own viewer, a picture, a log), the window shows **Back** in its title bar, right of its three buttons: the
system's own push button with its back chevron, the View menu's Back in the same word (`link_policy::window_back`,
`windows/title_back.rs`). It is gone on the dashboard's own pages, which draw their own ways out, from the window's
first page on (`link_policy::window_back_change`). The button is what hides, inside an accessory that stays: on a
real Mac the title bar put a hidden accessory back on screen, over the sign-in page. A person who never
opens a menu found no way back from a PDF filling the window (the owner, 2026-12-14).

## The dashboard's window

Opened by Open Nouride (in the menu bar or on Home): the dashboard, signed in, at 1200 × 800, titled "Nouride". Links outside Nouride open in the
default browser, the dashboard's sign-in buttons above all (Claude, ChatGPT, GitHub Copilot, Google Gemini): the
person's own session is there, and the dashboard's cookie never goes to a stranger's page. A link that asks for a new
tab (`target="_blank"`) goes the same way: WebKit drops such a click, so the window runs `link_policy::NEW_TABS_SCRIPT`
to turn it into `window.open`, and `link_policy::new_window` decides; a Nouride path that redirects out (the gateway's
`/oauth/start`, to Google) leaves for the browser as it redirects, and the page on screen stays. When Nouride does not answer, the leaning cat and "Nouride isn't answering", "It may still be starting, or it
the Nouride server is stopped. Check Home, then try again." with Try again stand in for the WebView's own error page. The dashboard's
"Back to Nouride Home" asks first, on any page, in a sheet on the window: "Go back to Nouride Home?", "Nouride keeps
running and your agents keep answering. Press Open Nouride on Home to come back.", with Go back and Stay
(`looks::leave`, the phone's words). Go back closes the window (hiding it for ten minutes, as its close button does,
which asks nothing) and brings Nouride Home forward, made again if it was closed; Stay changes nothing. Over the cat it closes
with no question. The Back in the dashboard's header, drawn when the window is narrow, goes back a page, and asks the
same question at the first page (`spec/link-policy.md`); the View menu's Back, ⌘[ and a mouse's side button are the
same Back at any width, with Forward beside it. A file the dashboard downloads goes to the person's Downloads under its own name, a second
copy numbered (`spec/downloads.md`), and a short line at the foot of the page says "Downloading report.pdf.", then
"report.pdf is in Downloads." or that it did not download (`downloads::LINE_SCRIPT`): the window has no list of
downloads as a browser does.

## How it looks

Nouride's soft look, the dashboard's tokens (`packages/ui-kit/src/theme.css`, the two daisyUI themes copied from the
dashboard's `main.css`): a cream page and white cards; peach for the one main button, ink words on it; lavender for
where the person is; sage mint for what is moving or done; pink for what needs the person. Fredoka 500 for headings,
Manrope for the rest, DM Mono for an address. Cards at 22px radius with a hairline and a soft shadow; buttons are pills,
the main one full width with a faint peach glow. The night palette when the computer is dark or Dark is chosen.

The cat changes with the state (`looks::Mascot`, the poses in `packages/ui-kit/src/mascot/`, copied from the Android
app): waving when off, riding while setting up or starting, thumbs up when running, the unplugged cable when something
failed, the wrench for a new version.

The icon is the Android app's: the cat's head on pastel lavender. The Dev build is the same cat on yellow, on its icon
and at the top of its window.

## Words

- The app is "Nouride Home"; what it runs is "Nouride", never the server, the daemon or the service, except the one control that stops and starts it, **Stop Nouride server** and **Start Nouride server**
  (the owner, 2026-11-28), so stopping it is never mistaken for closing or quitting the app. Say
  "the computer".
- Every string is in `packages/ui-kit/src/words.json`. English only. No exclamation marks, no emoji, no jargon.

## Checking a change

- Read every new screen and message as someone who has never used a computer for work would.
- The state-to-words mappings are tested (`crates/looks`, and the UI's test that every key has its words).
- Look at it at the window's sizes (1200 × 760, 980 × 640, 820 × 560, 560 × 520), light and dark: on a real Mac, or,
  as macOS refuses screen captures over ssh, in the fixture build (`cd apps/desktop && bun run build:fixture`, then
  `experiments/2026-11-16-desktop-layout/render.mjs`). Say in the change which you did.
