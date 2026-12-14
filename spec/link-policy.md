# The dashboard's window: which links stay, Back, and the way back to Nouride Home

Every app shows Nouride's dashboard in a window of its own (Android's WebView, the desktop's WebKit window, the iOS
app's web view). What that window opens itself, what Back does there, and what "Back to Nouride Home" does, is the
same rule on each.
Cases: `fixtures/link-policy.json`.

## The mark

The window's user agent carries `NourideHome/2`. The dashboard draws its two ways out of a page only when it sees
`NourideHome/`, and reads the number after it to know which links this app catches (`commons/lib/home-app.ts` in
Nouride, from 0.8.41): to an app that says 2 or more, the Back in a phone's header is `nouridehome://back`; to one
that says 1, it is `nouridehome://home`, the only link such an app catches. The number is raised in the same change
that catches a new link, never before and never after: an app that says 2 and does not catch `nouridehome://back` has
a Back that does nothing, and one that catches it and says 1 is never sent it.

A Nouride older than 0.8.41 does not read the number: its header's Back is `nouridehome://home` for every app, so in
an app that says 2 it asks and leaves, where it used to go back a page.

## The origin

The window shows one Nouride, its `origin`: the device's own (`http://127.0.0.1:<port>`) or another machine's, the
base of [remote-address.md](remote-address.md) (https, or http at a private address). A URL is **in app** when it has that origin's scheme, host and
port. `localhost` is the loopback under another name and counts as `127.0.0.1`; nothing else does. The same name on
another port, or over the other scheme, is another server. `about:blank` is in app.

## Links

`link(url, main_frame, origin)`:

- `nouridehome://back`, the Back the dashboard draws in a phone's header, is `back`: what the system's Back does
  there (`back`, below), a page back each time and a question only at the first page.
- `nouridehome://home`, "Back to Nouride Home" (the menu's row, the folded menu's tile, and the button on the pages
  that have no header: the sign-in, the first password, the setup), is `leave`: it leaves the dashboard for the app's
  own screen, and asks first (`leave`, below), whatever the page. The two are never the same link: paging back from
  deep inside the dashboard took as many presses as pages, and leaving with no question lost the page a person was on.
- A frame inside a page is the page's business: `here`.
- A main-frame URL in app is `here`; anything else is `outside` and goes to the browser or the app that owns it, so a
  sign-in page there has the person's own session and a stranger's page never runs with the dashboard's cookie.

## Back

`back_inside(history, current, origin)` is true only when the page before `current` is an ordinary page of that
Nouride: not `about:blank`, in app, and not a page a person passes once on the way in (`/dashboard/login`,
`/welcome`, `/setup`, `/oauth`, and anything under them; `/setupguide` is an ordinary page). And never from one of
those pages: until that step is done, the dashboard sends every other page back to it, so a page back from the
first password landed on `/dashboard/`, which put the person on `/welcome` again, and Back never left.

`back(history, current, dashboard_shown, origin)`:

- `leave` when the dashboard is not on screen (the cat that says Nouride is not answering, or it is still opening):
  nothing to lose.
- `page` when `back_inside`.
- `ask` otherwise: Back would close the dashboard, so the app asks first.

On Android this is the phone's own Back (the button, the swipe from the edge) and `nouridehome://back` alike. On the
desktop it is `nouridehome://back`, the View menu's Back (⌘[) and a mouse's side button; the window's own close button
closes it with no question.

## Forward, and the desktop's own controls

A window on a computer also goes forward again. `forward_inside(history, current, origin)` is `back_inside` the other
way: true only when the page after `current` is an ordinary page of that Nouride, and never from a page passed once.
Forward goes a page forward then, and does nothing otherwise.

`ways(dashboard_in_front, history, current, dashboard_shown, origin)` is which of the two the View menu offers (Back
⌘[, Forward ⌘]; a mouse's side buttons, `side_button`, press the same two):

- neither while another window is in front: Nouride Home's own pages are siblings, with no Back between them;
- Back whenever the dashboard's window is in front, as it always does something there (`back`: a page back, the
  question, or closing from over the cat);
- Forward only when the dashboard is on screen and `forward_inside`.

The two-finger swipe on a Mac's trackpad is WebKit's own walk through the same history
(`allowsBackForwardNavigationGestures`), and asks none of this: it pages back and forward, stops at the first page
with no question, and may land on a page passed once, which the dashboard itself then sends on. The app's own pages in
that window (the cat while it opens, the cat that says Nouride is not answering) are in its history too, behind the
dashboard: a load of one goes through only when the app asked for it within the last ten seconds
(`own_page_loads`), so a swipe never lands on them.

## The window's own Back

`window_back(url, origin)` is true when the page on screen is in app but none of the dashboard's: its path is neither
`/dashboard` nor under `/dashboard/`, the dashboard router's base. That is a file opened as it is, a PDF in WebKit's
own viewer, a picture, a log: nothing of the dashboard's is on screen, so nothing on it leads back. Over such a page
the desktop's window shows a Back of its own in its title bar, beside the window's buttons, which is the View menu's
Back (`back`): a page back, and the question at the first page. The dashboard's own pages, the app's own (the cat)
and `about:blank` show none, as they draw their own ways out or need none.

`window_back_change(told, wanted)` is what the control is told as the page changes: shown or hidden, and nothing when
it was last told the same. A new window's control has been told nothing, so its first page always tells it.

## Back to Nouride Home

`leave(dashboard_shown)`:

- `ask` when the dashboard is on screen, whatever its page, the first one included: "Go back to Nouride Home?", with
  Go back and Stay. Go back leaves the dashboard for the app's own screen (on the desktop the dashboard's window
  closes and Nouride Home comes forward); Stay changes nothing.
- `leave` when it is not (the cat, or still opening): nothing to lose.

The question is the platform's own: a dialog on Android, a sheet on the dashboard's window on a Mac. It is never drawn
in the dashboard's page.

## Nouride not answering

`unreachable(main_frame, url, origin)` is true for a failed main-frame load of an in-app URL other than `about:blank`:
shown as the cat and Try again. A picture or a script that failed is the page's.

## Where the apps differ

No case differs today. The desktop's `new_window` (a page that asks for a new window) has no Android counterpart in
`LinkPolicy` (Android's `onCreateWindow` does it), so it stays in the crate's own tests. So do Forward, `ways`,
`side_button`, `own_page_loads` and `window_back`: a phone has one Back, the system's, and no menu.

An iPhone has no Back of its own at all: the dashboard's two links are the ways out, and the swipe from the screen's
edge, which is WebKit's and asks no one, is switched on only while `back_inside` says Back would stay inside the
dashboard (`Dashboard.moved`). While the dashboard opens, and over the cat when Nouride does not answer, the
screen carries "Back to Nouride Home" itself, which leaves without asking, as `leave` says for a dashboard that is
not shown. A file opened as it is has no Back drawn over it on an iPhone yet: the swipe from the edge goes back from
it, as `back_inside` holds there.
