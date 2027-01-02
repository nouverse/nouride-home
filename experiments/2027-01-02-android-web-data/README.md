# What Android keeps of what the dashboard wrote, when the app is ended

2027-01-02, an emulator on one of GitHub's hosted Linux machines: Android 15 (API 35, x86_64, the size of a Pixel 6), its
web view 124 and then 133. The released app, 0.2.4 and then 0.2.5, and this repository's debug build with the change below.

## The question

The dashboard keeps the conversations opened last on the device and draws them before it has asked Nouride for anything
(`spec/web-data.md`). Android ends an app without asking it, and updates the app and its web view over what they keep. Is
the conversation there the next time, before Nouride has answered?

## How it was run

`evidence/run.sh` does all of it. The workflow that ran it was on a branch of its own and is not kept.

- On the same machine runs a Nouride built from its branch for 0.8.75 (`3d1537e58`), with a small stand-in for a model
  (`model.py`) and one conversation of thirty turns (`seed.py`). The app is aimed at it as at a Nouride on another
  computer.
- `page.ts` signs in through the web view's debugging socket, which an emulator opens for every app, and opens the
  conversation once. Forty seconds later the app is ended, and opened again. Then it is updated and opened again, and so
  on down the table, on the same data.
- `between.ts` stands between the app and Nouride. As the app is opened again it holds each of Nouride's answers back for
  ten seconds, and the page is asked how many of them had come before its first message was there.
- The control: the app's data is cleared, as in Android's own settings. Nothing may be kept then.

## What was seen

`evidence/table.txt`.

| What happened to the app | The conversation was kept | Answers that had come before its first message | Signed in still |
| --- | --- | --- | --- |
| Killed in the background (`kill -9`) | yes | 0 | yes |
| Stopped by its person (`force-stop`) | yes | 0 | yes |
| Updated from 0.2.4 to 0.2.5 | yes | 0 | yes |
| The phone started again | yes | 0 | yes |
| The web view updated from 124 to 133 | yes | 0 | yes |
| Its data cleared (the control) | no | | no |
| Killed ten seconds after a sign-in, 0.2.5 | yes, until Nouride said that nobody is signed in | 0 | **no** |
| The same, this repository's build | yes | 0 | yes |

Each time all sixty messages were drawn, under a line that says from when they are.

The app starts its own process again after a restart of the phone, so that row's process was there before the dashboard was
opened; the machine's `uptime` said that it had started less than a minute before.

## What it means

- What the page itself keeps is there after all of these, and nothing in the app has to change for it.
- **The session was lost where the app was ended soon after a sign-in.** A web view writes its cookies down by itself only
  every half minute. The app had them written after its own sign-in on the phone's Nouride, and not after a person's
  sign-in to a Nouride on another computer. Who closed the app sooner had to sign in again, and the dashboard, told that
  nobody was signed in, let go of its conversations. `DashboardActivity` now has the cookies written as it goes out of
  sight.

## What was not measured

- A phone in the hand. Some makers end and clean up apps in ways of their own.
- How fast it is. An emulator without a graphics card says nothing of a phone.
- The phone's own Nouride, at `http://127.0.0.1`. The address here was a plain `http://` one of another computer, where a
  page has no `navigator.storage` to ask that its data be kept.
- A phone that runs out of room.
