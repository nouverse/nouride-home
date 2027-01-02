# How long WebKit keeps what a page wrote, in an app on a Mac

2027-01-02, two of GitHub's hosted Macs, macOS 15.8.3 and macOS 26.7.3 (their clocks, in UTC, began on 2027-01-01).

## The question

The dashboard keeps the conversations opened last on the device and draws them before it has asked Nouride for anything
(`spec/web-data.md`). Safari throws away what a site's scripts wrote after seven days of use without a press on that
site. Does WebKit do that to an app's own web view too, and after how long?

## How it was run

- `evidence/Proof.swift` is a small app that shows pages in a `WKWebView` with the store WebKit gives an app by itself, as
  Nouride Home's window does. At an address it writes a row to IndexedDB and a key to `localStorage`, or reads both back;
  it can press the page with a mouse event; then it has WebKit go through its records of which site was pressed when
  (`_processStatisticsAndDataRecords:`, WebKit's own name for it, which only a test may call), and ends.
- `evidence/run.sh` starts it once a day, and moves the computer's clock on by a day between two starts, 33 times. Four
  pages are written and pressed on the first day. From then on `used.test` is opened and pressed every day,
  `opened.test` is opened every day and never pressed again, and `left.test` and `127.0.0.1` (the dashboard's own address
  when Nouride runs on the Mac) are not opened again. After each day it looks on the disk for what each page wrote.
- The control: all four are written and pressed once more, WebKit's own switch for its developers that shortens the limit
  is turned on (`InternalDebugIsFirstPartyWebsiteDataRemovalReproTestingEnabled`), and one more day passes. What was kept
  has to go then, or the run could not have seen a removal.
- On a hosted runner because the clock is moved, which is never done to a person's computer.

## What was seen

`evidence/output-macos-15.txt` and `evidence/output-macos-26.txt`, the same on both.

| The page | Day 7 | Day 29 | Day 30 | Day 33 |
| --- | --- | --- | --- | --- |
| Opened and pressed every day | there | there | there | there |
| Opened every day, not pressed again | there | there | **gone** | gone |
| Not opened again | there | there | **gone** | gone |

- The limit in an app is thirty days of use without a press on the page, not seven. A day on which the app was not
  opened does not count: WebKit counts the days it ran. Its source says the same: seven days are for a site reached by a
  tracker's link, and for the rest it is thirty.
- One press starts the thirty days again.
- IndexedDB and `localStorage` go together. Cookies were not looked at; by WebKit's source they stay.
- `navigator.storage.persist()` answers `false` in an app's web view at `http://127.0.0.1`, and at a plain `http://`
  address of another computer there is no `navigator.storage` to ask.
- The control removed what it should have.

## What it means

Neither the Mac app nor the iPhone app has to change. What the dashboard keeps is there the next week and the week after.
Who opens Nouride Home on thirty days and never once presses the dashboard finds it empty the next time, and it reads
everything from Nouride again, as on the first day. The dashboard throws its copy of the conversations away by itself long
before that, a week after it was last written.

## What was not measured

- Nouride Home itself was not started there: the small app uses the same view and the same store, and
  `apps/desktop/tests/web-data.test.ts` holds that the app asks for no other.
- Thirty-three starts in a few minutes with the clock moved, not thirty-three days.
- An iPhone, and macOS 27.
- A disk that runs full, when WebKit may make room by throwing away what sites keep.
