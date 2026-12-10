# What Home says about Nouride on another computer

With Nouride on another computer, Home's one card and one button follow what that computer's `/health` last answered
(`remote-address.md` names the address, `RemoteReply` / `place::remote_reply` read the answer; an iPhone runs no
Nouride of its own, so this is the iOS app's whole Home), and whether the person has just asked again. Cases:
`fixtures/remote-state.json`.

- **Not asked yet** (the app has just opened, or a new address was just taken): "Nouride is on another computer",
  "Checking that it answers.", the waving cat, and Open, so the dashboard is never held back by the question.
- **It answers**: "Nouride is running", the thumbs up, Open.
- **Something stands in front of it** (a sign-in page such as Cloudflare Access): "Nouride is on another computer",
  "Open it to sign in.", the waving cat, Open.
- **Nothing answers**: "Nouride isn't answering", the unplugged cat, Try again.
- **Asked again** (Try again was pressed): "Reconnecting to Nouride", "Checking that the other computer answers.", the
  cat on its scooter, no button, until the new answer is in, and for at least `asked_again_shown_ms` so a quick answer
  never looks like nothing happened. Whatever the last answer was, it is not shown while the question is out: a card
  that said "Nouride is on another computer" with Open while it was asking read as Nouride running when it was not
  (the owner, 2026-11-30).
