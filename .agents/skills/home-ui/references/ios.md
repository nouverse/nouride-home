# Nouride Home for iOS: what a person sees

The rules the apps share are in `../SKILL.md`; this page is the iPhone's.

## It opens Nouride, it does not run it

An iPhone cannot keep a server running, so this app has no "Run it on this phone", asks no first question, and has
nothing to start, stop, set up or update. It opens the Nouride a person already has on another computer, at home or
in the cloud. Everything the Android app shows only while Nouride runs on the phone is absent here: Connect, keeping
it running, Stop Nouride server, Versions and updates, Technical Logs.

## What is never shown

A log line, a file path, a bundle id, an error's own message or code, JSON, the words health, server, daemon or
service. The app has nothing technical of its own to show, so it has no Technical Logs screen. The one address on
screen is the one the person typed.

## The address screen

The first screen, and the screen behind **Change address** on Home (`AddressScreen`): the cat on its disc and
"Nouride on another computer" at the top, then one card, "Type the address you open it at.", one field in DM Mono
with a web-address keyboard (up as the screen opens) and `nouride.example.com` as its hint, filled with the address
in use as it is typed (`RemoteHost.shown`), then **Connect**, and **Cancel** when there is a Home to go back to.

What is wrong is said under the field, in its own sentence, when Connect is pressed, and goes as the person types
again (`AddressForm`, the Android app's words): nothing typed, an `http://` address that is not on a private network
("Over the internet Nouride Home only opens https:// addresses: your password would travel unencrypted."), something
that is not an address, and an address nothing answers at, which Connect asks once before taking it ("Checking…"), as
a typo is the likeliest cause. An address that is opened unencrypted (`192.168.0.20:18254`) says so as it is typed,
in a muted line and not as an error: "Not encrypted: use this on your own network or your tailnet."

The first time the app reaches a computer on the same Wi-Fi, iOS asks the person whether it may, over the app, with
the app's sentence under its own question (`Words.localNetworkReason`). It is iOS's dialog, not the app's.

## Home

One card and one button for the other computer's Nouride (`HomeScreen`, `spec/remote-state.md`): the cat on its disc
and "Home" at the top; on the card the cat in the state's pose, the title, one sentence, the address as it is typed in
DM Mono in a soft lavender pill, and the main button. Its `/health` is asked when the screen opens, when the app comes
back to the front, after the dashboard closes, and on Try again.

| What that computer said | What the person reads | Cat | Button |
| --- | --- | --- | --- |
| Not asked yet | "Nouride is on another computer", "Checking that it answers." | waving | Open Nouride |
| It answers | "Nouride is running", "It runs on another computer. This phone opens it." | thumbs up | Open Nouride |
| A page stands in front of it | "Nouride is on another computer", "Open it to sign in." | waving | Open Nouride |
| Nothing answers | "Nouride isn't answering", "Check that the other computer is on and online, then try again." | unplugged | Try again |
| Try again was pressed | "Reconnecting to Nouride", "Checking that the other computer answers." | on its scooter | none, for a second at the least |

Under the card, **Change address** as quiet words, and the app's version in a muted line ("Nouride Home 0.2.3").

## The dashboard

Open Nouride shows the dashboard over Home, the whole screen (`DashboardScreen`). That Nouride's own sign-in page is
the way in, and the session is kept between openings.

- **While it opens**: the cat on its scooter, "Opening Nouride…", and **Back to Nouride Home** as quiet words, as an
  iPhone has no Back of its own.
- **Nouride does not answer**: the unplugged cat, "Nouride isn't answering", the sentence, **Try again** and **Back to
  Nouride Home**, in place of the web view's own error page.
- **Ways out** are the dashboard's own, drawn because the app marks its user agent (`spec/link-policy.md`): the
  header's Back goes a page back and asks at the first page; "Back to Nouride Home" asks at once. The swipe from the
  left edge is switched on wherever Back would go a page back.
- **The one question over the screen**: "Go back to Nouride Home?", "Nouride keeps running and your agents keep
  answering. Tap Open Nouride on Home to come back.", **Go back** and **Stay**. It is the app's only dialog: everything
  else is said on the page.
- **A link outside Nouride** opens in Safari.
- **A PDF**, or any file the web view draws in place of a page, has none of the dashboard's ways out on it. While
  one is on screen the app draws a bar at the top with **Back**, which returns to the page it was opened from; the
  swipe leaves it too.
- **A file to keep**: a line at the bottom, "Downloading report.pdf.", then the system's share sheet with the file
  (Save to Files, AirDrop, another app). A file that did not arrive: "report.pdf didn't download. Try again.", which
  goes after a few seconds.

## How it looks

Nouride's soft look, as the other apps (`Style.swift`): the cream page, white cards with round corners, a hairline
and a soft shadow; the peach pill with ink words for the one main button, 56 points tall; quiet words in the peach's
deepened shade; lavender for the address; pink words for what is wrong with an address. Home's card is lit as the
dashboard's greeting is: the state's colour at its left, peach at its right. Fredoka for headings, Manrope for
everything else, DM Mono for an address. The night palette follows the iPhone's own appearance; the app has no
appearance setting of its own. The icon is the cat's head on lavender.

The content is at a readable width, in one column, and scrolls when the keyboard or a large type size leaves it no
room. It is an iPhone app: an iPad runs it as one.

## Checking a change

- Read every new sentence as someone who has never used a computer for work would.
- A sentence the Android app also says is its sentence, word for word: `WordsTests` compares them.
- Look at the stills the walk keeps (`ios-screens`, by day and by night) and say in the change that you did. They are
  from the simulator: say plainly what was not seen on a real iPhone.
