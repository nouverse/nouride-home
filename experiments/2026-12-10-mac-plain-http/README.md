# What macOS does to plain HTTP at a private address

2026-12-10, a MacBook Air M1, macOS 27.2.1.

## The question

The address rule now takes `http://` to a private address (`spec/remote-address.md`): the same network, a tailnet, a
`.local` name, this computer. macOS has its own rule for plain HTTP, App Transport Security, which an app loosens in
its Info.plist. Which of those addresses does macOS refuse an app by itself, and what is the narrowest key that opens
them?

## How it was run

A command-line program (`evidence/probe.swift`) asks each address once with `URLSession` and prints the HTTP status or
the error's code. It was built six times with the Command Line Tools' `swiftc`, each with another Info.plist put into
the binary (`evidence/run.sh`, `-sectcreate __TEXT __info_plist`): no App Transport Security key at all (`none`),
`NSAllowsLocalNetworking` (`local`), `NSAllowsArbitraryLoads` (`arbitrary`), an exception for the range
`100.64.0.0/10` (`cidr`), an exception for the one address `100.100.100.100` (`oneip`), and
`NSAllowsArbitraryLoadsInWebContent` (`webcontent`). `arbitrary` is there to show the Info.plist in the binary is read:
with it, `http://example.com/` answers.

Error -1022 is App Transport Security refusing the load before any connection. Any other answer, a status or a
network error from an address nothing listens at, means it let the load through.

## What was seen

`evidence/output.txt`.

| Address | No key | `NSAllowsLocalNetworking` | Exception for `100.64.0.0/10` |
| --- | --- | --- | --- |
| The same network (`10/8`, `172.16/12`, `192.168/16`) | let through | let through | let through |
| Link-local (`169.254/16`), IPv6 `fc00::/7` and `fe80::/10` | let through | not asked | let through |
| A `.local` name, a name with no dot | let through | not asked | let through |
| This computer (`127.0.0.1`, `localhost`) | let through | let through | not asked |
| A tailnet (`100.64.0.0/10`) | **refused, -1022** | **refused, -1022** | let through |
| The internet (`http://example.com/`) | refused, -1022 | refused, -1022 | refused, -1022 |

- macOS lets an app with no key at all load plain HTTP from the private ranges of a home network, a `.local` name and
  itself. `NSAllowsLocalNetworking` changed nothing that was asked.
- The tailnet's range is not "local" to macOS: it is refused like the internet, with or without
  `NSAllowsLocalNetworking`.
- `NSExceptionDomains` takes a range: the key `100.64.0.0/10` with `NSExceptionAllowsInsecureHTTPLoads` opens the whole
  range (`100.64.0.1` and `100.100.100.100` both), and the internet stays refused. An exception for one address opens
  that address only.

## What it means

`apps/desktop/src-tauri/Info.plist` carries that one exception, and nothing wider. The app's own rule refuses
`http://` to the internet before anything is loaded; macOS refuses it again.

## What was not measured

- `URLSession` was asked, not the app's `WKWebView`. WebKit's loads go through the same App Transport Security, and the
  app itself is checked at a private address on a Mac before a release.
- One version of macOS. The app's minimum is macOS 13, and whether macOS 13 reads a range in `NSExceptionDomains` was
  not tried: there, a Nouride at a tailnet address may not open over plain HTTP, and `https://` or its address on the
  same network does.
- The app's question to the other computer's `/health` is asked by Rust's own HTTP client, which App Transport
  Security does not see.
