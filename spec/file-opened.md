# A file the dashboard opens

The dashboard hands its window a file in two ways: it opens it (a link to the file itself, a new tab on it), or it
downloads it (a link with a `download` name, a server's `attachment`, a `blob:` made in the page).
[downloads.md](downloads.md) says which of those an app keeps, and under which name. This page says which file an app
shows itself instead, so that a person who pressed a PDF reads it, and comes back with Back. Cases:
`fixtures/file-opened.json`.

## Which file is shown

`how(source, type, name)`, where `source` is `downloads.md`'s `source(url, origin)`, `type` is the content type the
file was handed over with, when it had one, and `name` is `downloads.md`'s name for it:

- `outside` and `refused` stay what they are: another machine's file goes to the browser, and what is refused is
  never fetched. Neither is ever shown in the app.
- `view`: a PDF of the Nouride the window shows. Its type is `application/pdf` (in any case, whatever follows a `;`);
  or it has no type, or one that says nothing (`application/octet-stream`, `binary/octet-stream`,
  `application/force-download`, `application/x-download`), and its name ends in `.pdf` (in any case).
- `save`: every other file. It goes to Downloads, as `downloads.md` says.

A type that names something else wins over the name: `report.pdf` handed over as `text/html` is saved, not shown.

## The viewer

A file to `view` is fetched with the dashboard's session into the app's own cache, never into Downloads, and shown on
a screen of the app's own: its pages one under another, two fingers to zoom, and a bar with Back, the file's name,
Share and Save to Downloads. Save to Downloads is `downloads.md`'s save, with its line. The system's Back closes the
screen too, and the dashboard is where it was. The copy in the cache is removed when the screen closes.

A file that cannot be drawn (it asks for a password, or is not a PDF after all) says so on that screen, where Save to
Downloads and Share still take it. A file that did not arrive says so, with Try again.

## Where the apps differ

- **Android** shows a PDF both ways: opened, or downloaded. Its WebView draws no PDF, so before this a PDF the
  dashboard opened went to Downloads with a line, and one opened in a new tab went nowhere.
- **The desktop** has no rule of its own here, and no code: its WebKit window draws a PDF the dashboard opens, in the
  window, where Back and ⌘[ leave it ([link-policy.md](link-policy.md)); a PDF the dashboard downloads is kept in
  Downloads like any file. The fixture is read by the Android suite alone.
- **iOS** is as the desktop: its web view draws a PDF the dashboard opens, a new tab included. An iPhone has no
  Back of its own and the PDF's page none of the dashboard's, so the app draws a bar with Back over a file, and the
  swipe from the screen's edge leaves it too. A PDF the dashboard downloads goes to the share sheet like any file.
