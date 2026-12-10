# The address of a Nouride on another machine

Every app can open a Nouride that runs somewhere else instead of running its own: a computer at home reached through
a Cloudflare tunnel, a machine on the same network or the same tailnet, or any machine with an HTTPS address in front
of it. A person is handed that address once and types it. Cases: `fixtures/remote-address.json`.

## What is taken

- With `https://`, with `http://` for a private address (below), or with no scheme. The scheme is read in any case.
- With no scheme, a private address means `http`: a Nouride on the same network has no certificate, and
  `192.168.0.20:18254` is what a person is told. Any other name means `https`, as a tunnel is https.
- Spaces around it and one trailing `/` are dropped.
- A port is kept, except the scheme's own (`443` for https, `80` for http): dropped, so the origin matches the links
  the dashboard writes.
- The dashboard's own address (`/dashboard` or `/dashboard/`) pasted from a chat becomes the machine it is on.
- The host is lower-cased; an IPv6 address stands in brackets and is written in its shortest form (RFC 5952). The
  result, the base, is `<scheme>://<host>[:<port>]`.

## A private address

Where `http` is taken, because what is sent stays on a network the person is on or inside a tailnet's own encryption:

| What | Range |
| --- | --- |
| The same network | `10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16` |
| A tailnet (Tailscale) | `100.64.0.0/10` |
| This device | `127.0.0.0/8`, `localhost`, `[::1]` |
| A name the local network gives | a name ending `.local` |
| IPv6's private ranges | `fc00::/7` (unique local), `fe80::/10` (link-local) |

Nothing else is: not a name that happens to resolve to such an address (`http://box.tail1234.ts.net` is refused; the
address it has in the tailnet is taken), and not `http://` to any other address.

An IPv4 address is four plain numbers. What a browser would also read as one (`127.1`, `0x7f.0.0.1`, `010.0.0.1`,
`2130706433`) is another machine than the one typed, and is not an address.

## What is refused, and how it is said

Each refusal has its own sentence on screen, so `read` says why:

- `empty`: nothing typed, or only spaces.
- `plain_http`: `http://` to a machine that is not on a private network. A dashboard reached over the internet is a
  login, and a password on the wire: "Over the internet Nouride Home only opens https:// addresses: your password
  would travel unencrypted."
- `not_an_address`: a space inside, another scheme, a path other than the dashboard's, a query, a fragment, no host,
  a port outside 1 to 65535, more than 200 characters, another spelling of an IP address, an IPv6 address without its
  brackets or with a zone, or what a strict URI parser refuses.

## Shown and opened

`shown(base)` is how the address is shown and what the field is filled with: the shortest thing a person can type that
reads as that address again. That is the base without its scheme, unless the scheme is not the one the bare address
would be given: `https://192.168.0.20:8443` is shown whole, as `192.168.0.20:8443` typed again would be `http`.

`plain(base)` is whether the address is opened unencrypted (`http`). While what is typed reads as such an address, the
address screen says so under the field, in a line of its own and not as an error: "Not encrypted: use this on your own
network or your tailnet."

What is wrong with an address (a refusal above, or nothing answering there) is said once Connect is pressed, and only
while the address stays as it was: a change to what is typed takes it away, so a refusal of the address before is never
shown beside the note for the new one.

`dashboard(base)` is `<base>/dashboard/`, the same path as the device's own Nouride.

## What each platform must allow

Plain HTTP is something each platform lets an app do only when told, and none of them can be told "private addresses
only" in the terms above, so the rule here is the gate and the platform's setting is as narrow as it can be made:

- **Android** allows cleartext for the whole app (`network_security_config.xml` cannot name a range of addresses), and
  the app asks `RemoteHost.opens` before every request it makes: the WebView's (`shouldInterceptRequest`), the
  question to the other computer's `/health`, a download. `CleartextGateTest` holds each in place.
- **macOS** (the desktop app) lets an app load plain HTTP from the same network, a `.local` name and the computer
  itself with no setting, and refuses a tailnet's range like the internet. `apps/desktop/src-tauri/Info.plist` opens
  that one range (`100.64.0.0/10`) and nothing wider (`experiments/2026-12-10-mac-plain-http`); the question to the
  other computer's `/health` is the app's own client, which reads only an address the rule took.
- **iOS** is told the same as macOS, in `apps/ios/Info.plist`: that one range and nothing wider, which
  `WordsTests` holds in place. The app asks `RemoteHost.opens` before its question to `/health`, before the first
  page, and for every page and frame the web view opens (`Dashboard.policy`). WebKit hands an app no say over a
  page's pictures and scripts, so for those iOS's own refusal of plain HTTP is the gate. The walk in the simulator
  opens the stand-in over plain HTTP at the loopback, at an address on a private network and at one in the
  tailnet's range (`.github/workflows/ios.yml`); on a real iPhone, where iOS also asks the person once before an
  app reaches the local network, it has not been run.

## Where the apps differ

Nowhere today.
