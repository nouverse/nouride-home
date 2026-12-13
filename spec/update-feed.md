# Release versions and the update feed

Both apps compare release versions: for their own update, and for Nouride's. Cases: `fixtures/versions.json`.

## Versions

A release version is `x.y.z`, three numbers of digits only; a leading `v` is read (`v0.8.39` is `0.8.39`). Anything
else is no release: `0.8`, `nightly`, `0.1.1-beta`, `0.1.+1`, and `0.0.0-dev`, the version of a developer's build.

`newer(candidate, installed)` is true only when both are releases and the candidate is later, number by number
(`0.10.0` is later than `0.9.0`). A developer's build is therefore never offered an update.

## The app's own update feed

Android reads the newest release of this repository, `https://api.github.com/repos/nouverse/nouride-home/releases/latest`
(drafts and pre-releases left out): a tag `vX.Y.Z` with `nouride-home-X.Y.Z.apk` and `nouride-home-X.Y.Z.apk.sha256`
attached, over https only. That JSON is Android's alone: its cases stay in `UpdateFeedTest`.

The Mac app reads the same newest release through Tauri's updater, at
`https://github.com/nouverse/nouride-home/releases/latest/download/latest.json`, over https only: the release's
version, and for `darwin-aarch64` and `darwin-x86_64` the one universal app as `nouride-home-X.Y.Z.app.tar.gz` in
that release with its minisign signature, made with the updater key and bound to the version. The app checks the
signature against the public key it carries and refuses one made for another version; `scripts/check-update-feed`
checks a release's feed the same way.

## Where the apps differ

No case differs today.
