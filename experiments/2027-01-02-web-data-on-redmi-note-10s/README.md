# What a Redmi Note 10S keeps of what the dashboard wrote, and how fast it opens

2027-01-02, a Redmi Note 10S (`M2101K7BNY`, 8 GB) with MIUI 14 (`V14.0.5.0.TKLIDXM`), Android 13 and web view
159.0.8154.107, on its battery. Nouride Home Dev: the build of 21 December that was on it, then this branch's.

## The question

[The same on an emulator](../2027-01-02-android-web-data/) left two things open. MIUI ends and cleans up apps in ways of
its own: are the dashboard's conversations still there after that? And an emulator says nothing of how long a person
waits on a phone.

## How it was run

- Two Nourides in a sandbox on a computer of the same home: 0.8.74, and the branch for 0.8.75 (`bac260b9d`), which keeps
  the conversations opened last on the device. Each had a conversation of 130 turns and one of 30. The app was aimed at
  one of them as at a Nouride on another computer, over plain `http://`.
- `phone.ts` drove the phone over wireless adb: it ended the app, opened it again by its icon, and asked the page what it
  had seen only after that was over. Times are counted from Android's own line about the start (`START u0`).
- `between.ts` stood between the phone and Nouride and put `marks.js` into the page. For the first table it held each of
  Nouride's answers back for ten seconds.
- For the 150 ms rows the phone's connections crossed a link with 75 ms more each way, 15 ms of jitter and 2.5 % of the
  packets lost each way. `ping` over it: 148 ms, 3.3 % lost. The phone's own Wi-Fi: 4 ms, none lost.
- `between.ts` is kept as it was left: since the runs it names the marks after what is in them and always sends the page
  whole. One more opening and one more switch with it on the 150 ms link took 1,810 and 483 ms.

## What was kept

One run of each, `evidence/proofs.jsonl`: the first four one after another on the same data, the last two each after a
sign-in of its own. Each time all sixty messages were drawn from the phone before any of Nouride's answers had come, under
a line that says from when they are.

| What happened to the app | The conversations were kept | Signed in still |
| --- | --- | --- |
| Ended in the background, as Android does when it needs the room (`am kill`) | yes | yes |
| Stopped (`force-stop`) | yes | yes |
| Pushed off MIUI's list of open apps by a finger (Android's own record of it: `SwipeUpClean`) | yes | yes |
| Updated from the build of 21 December to this branch's | yes | yes |
| The build of 21 December, ended within half a minute of a sign-in | until Nouride said that nobody is signed in | **no** |
| This branch's build, ended 9 s after a sign-in | yes | yes |

## How long it took

With this branch's build of the app. From the press on the icon, the app ended in the background before, until the first
message was there. Middle of five runs, the lowest and the highest in brackets, in milliseconds; `evidence/times.jsonl`.

| | 0.8.74 | 0.8.75's branch |
| --- | --- | --- |
| At home | 2,584 (2,470 to 2,758), placeholders from 1,665 on | 1,846 (1,813 to 1,891), no placeholders |
| On the 150 ms link | 3,551 (3,237 to 4,496), placeholders from 1,662 on | 1,885 (1,858 to 1,975), no placeholders |

From the list of conversations to the shorter one, in the open app, middle of three:

| | 0.8.74 | 0.8.75's branch |
| --- | --- | --- |
| At home | 600 (568 to 664), placeholders from 311 on | 483 (470 to 488), no placeholders |
| On the 150 ms link | 1,203 (1,084 to 1,450), placeholders from 332 on | 507 (419 to 509), no placeholders |

## What it means

- MIUI kept all of it, and nothing in the app has to change for the dashboard's conversations.
- The session that was lost soon after a sign-in is lost on a real phone too, and kept with this branch's change.
- **What is left of the wait is the phone's own work.** About 0.6 s go by before the page begins to load. The page itself comes
  from the web view's cache: the app has the web view go back to where it was, and the web view then does not ask the
  network for a page it holds. (Three openings still carried marks that `between.ts` had replaced before them.) So the two
  links take the same time.
- The sixty messages of a conversation that the phone holds take it about half a second to draw.

## What was not measured

- **A restart of the phone.** Wireless debugging was off after the [Redmi Note 12](../2026-11-08-restart-on-hyperos/)
  started again, and without it nobody could have looked at this phone's app from here. The emulator was started again and
  had kept everything.
- **A secure address**, where the app's files come from the dashboard's service worker. It was tried at `http://127.0.0.1`
  through a program that adb started on the phone. Packets between the web view and that program got lost on the phone
  itself, with either Nouride, and the page never finished loading.
- The phone's own Nouride, a phone that runs out of room, and other makers' phones.
