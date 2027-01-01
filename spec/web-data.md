# What the dashboard keeps in the app

The dashboard keeps on the device what it opens with: its own files, the session, its settings, and the conversations
opened last, which it draws before it has asked Nouride for anything. All of it is in the web view's own storage, for the
address the dashboard was opened at. Each app's part is to leave it there. Cases: `fixtures/web-data.json`.

- **The web view has its lasting store.** On Android its storage is on (`domStorageEnabled`), which is off unless an app
  asks for it; on a Mac and an iPhone it is the store WebKit gives an app by itself, never a private one.
- **No app clears any of it, or moves it.** Not at a start, not after an update, not as the dashboard is closed or the
  place changes, and not on "Back to Nouride Home". The dashboard would open on an empty page again, and ask its person
  to sign in.
- **Who does clear it:** the dashboard, when its person signs out or turns off keeping chats on the device; and the
  person, in the system's own settings.

The fixture names, for each app, the words in its code that would clear it, keep nothing or move it, which none of its
sources may hold, and those one of its sources has to hold. Each app's test reads its own sources for them.
