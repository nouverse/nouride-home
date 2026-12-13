import { expect, test } from "bun:test";
import { copyFileSync, mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

// What a release attaches and how the Mac app is signed. The scripts that only decide and print run here as they
// are (plain sh); the ones that need a Mac (codesign, notarytool) and the workflow are read, so the wiring a release
// depends on cannot be dropped without a test saying so. The build itself is proven by the workflow's dry run.
const root = join(import.meta.dir, "../../..");
const read = (path: string): string => readFileSync(join(root, path), "utf8");
const workflow = read(".github/workflows/release.yml");
const packaging = read("scripts/package-mac.sh");

const SECRETS = [
  "MACOS_DEVELOPER_ID_P12_B64",
  "MACOS_DEVELOPER_ID_P12_PASSWORD",
  "MACOS_NOTARY_API_KEY_P8_B64",
  "MACOS_NOTARY_API_KEY_ID",
  "MACOS_NOTARY_API_ISSUER_ID",
];
const SHA = "33d5c040d72fc548598c09e0a33eeecb6e7a3e1560eee8e9c39df12441445778";

function run(script: string, args: string[], env: Record<string, string> = {}): { code: number; out: string; err: string } {
  const done = Bun.spawnSync(["sh", join(root, "scripts", script), ...args], { env: { PATH: process.env.PATH ?? "", ...env } });
  return { code: done.exitCode, out: done.stdout.toString(), err: done.stderr.toString() };
}

/** One job of the workflow, from its name to the next job's. */
function job(name: string): string {
  const from = workflow.indexOf(`\n  ${name}:\n`);
  expect(from).toBeGreaterThan(-1);
  const next = workflow.slice(from + 1).search(/\n  [a-z]+:\n/);
  return next === -1 ? workflow.slice(from) : workflow.slice(from, from + 1 + next);
}

test("with no Developer ID secret the Mac app is signed ad-hoc, with all five by the Developer ID", () => {
  expect(run("mac-signing-mode", []).out.trim()).toBe("adhoc");
  const all = Object.fromEntries(SECRETS.map((name) => [name, "x"]));
  expect(run("mac-signing-mode", [], all).out.trim()).toBe("developer-id");
});

test("some of the secrets is a mistake that stops the release, naming what is missing", () => {
  for (const missing of SECRETS) {
    const env = Object.fromEntries(SECRETS.filter((name) => name !== missing).map((name) => [name, "x"]));
    const got = run("mac-signing-mode", [], env);
    expect(got.code).toBe(1);
    expect(got.out).toBe("");
    expect(got.err).toContain(`missing: ${missing}`);
  }
  for (const only of SECRETS) expect(run("mac-signing-mode", [], { [only]: "x" }).code).toBe(1);
});

test("the workflow asks that script, with every secret, before it builds", () => {
  const mac = job("mac");
  const asks = mac.indexOf("mode=$(scripts/mac-signing-mode)");
  expect(asks).toBeGreaterThan(-1);
  expect(asks).toBeLessThan(mac.indexOf("tauri build"));
  const step = mac.slice(mac.indexOf("- name: How it is signed"), asks);
  for (const name of SECRETS) expect(step).toContain(`${name}: \${{ secrets.${name} }}`);
});

test("the certificate is imported only for a Developer ID build, and its keychain is removed whatever happened", () => {
  const mac = job("mac");
  const imports = mac.slice(mac.indexOf("- name: Developer ID certificate"), mac.indexOf("- name: Sign and package"));
  expect(imports).toContain("if: steps.signing.outputs.mode == 'developer-id'");
  expect(imports).toContain('scripts/mac-identity.sh import "$keychain"');
  const removes = mac.slice(mac.indexOf("- name: Remove the certificate"), mac.indexOf("- uses: actions/upload-artifact"));
  expect(removes).toContain("if: always() && steps.signing.outputs.mode == 'developer-id'");
  expect(removes).toContain("scripts/mac-identity.sh remove");
  expect(removes).toContain("notary-key.p8");
});

test("a Developer ID build asks Apple's notary service about its key before it builds, and keeps no copy of it", () => {
  const mac = job("mac");
  const from = mac.indexOf("- name: Apple's notary service takes the key");
  expect(from).toBeGreaterThan(-1);
  const step = mac.slice(from, mac.indexOf("- name:", from + 1));
  expect(step).toContain("if: steps.signing.outputs.mode == 'developer-id'");
  expect(step).toContain("xcrun notarytool history");
  expect(step).toContain("trap 'rm -f \"$key\"' EXIT");
  expect(from).toBeLessThan(mac.indexOf("tauri build"));
  for (const name of SECRETS.filter((one) => one.startsWith("MACOS_NOTARY"))) expect(step).toContain(`${name}: \${{ secrets.${name} }}`);
});

test("the Mac app is one build for Apple silicon and Intel", () => {
  const mac = job("mac");
  expect(mac).toContain("rustup target add aarch64-apple-darwin x86_64-apple-darwin");
  expect(mac).toContain("tauri build --target universal-apple-darwin -- --locked");
  expect(mac).toContain('"target/universal-apple-darwin/release/bundle/macos/Nouride Home.app"');
  // The packaging refuses an app that is not: a release never attaches half of it.
  expect(packaging).toContain('archs=$(lipo -archs "$binary")');
  expect(packaging).toContain("for arch in arm64 x86_64; do");
});

test("a Developer ID build has the hardened runtime, is notarized and stapled, the app and the disk image both", () => {
  expect(packaging).toContain('codesign --force --deep --options runtime --timestamp --sign "$identity"');
  expect(packaging).toContain("xcrun notarytool submit");
  expect(packaging).toContain('[ "$status" = Accepted ]');
  expect(packaging).toContain('notarize "$stage/app.zip"');
  expect(packaging).toContain('xcrun stapler staple "$app"');
  expect(packaging).toContain('notarize "$dmg"');
  expect(packaging).toContain('xcrun stapler staple "$dmg"');
  expect(packaging).toContain("spctl --assess --type open --context context:primary-signature");
  // And nothing is notarized without its key: the path cannot fall back to a signed, unnotarized app.
  expect(packaging).toContain(': "${MAC_NOTARY_KEY:?');
});

test("each app is attached under its version and under the name that never changes, each with its sha256", () => {
  const apk = job("apk");
  expect(apk).toContain("cp \"$apk\" nouride-home.apk");
  expect(apk).toContain("sha256sum nouride-home.apk > nouride-home.apk.sha256");
  expect(apk).toMatch(
    /gh release upload "\$RELEASE_TAG" --clobber \\\n\s+"nouride-home-\$NOURIDE_HOME_VERSION\.apk" "nouride-home-\$NOURIDE_HOME_VERSION\.apk\.sha256" \\\n\s+nouride-home\.apk nouride-home\.apk\.sha256\n/,
  );
  const mac = job("mac");
  expect(mac).toMatch(
    /gh release upload "\$RELEASE_TAG" --clobber \\\n\s+"dist-mac\/nouride-home-\$NOURIDE_HOME_VERSION\.dmg" "dist-mac\/nouride-home-\$NOURIDE_HOME_VERSION\.dmg\.sha256" \\\n\s+dist-mac\/nouride-home-macos\.dmg dist-mac\/nouride-home-macos\.dmg\.sha256 \\\n/,
  );
  expect(packaging).toContain("FIXED=nouride-home-macos.dmg");
  expect(packaging).toContain('cp "$dmg" "$out/$FIXED"');
  expect(packaging).toContain('shasum -a 256 "$FIXED" > "$FIXED.sha256"');
  // A dry run keeps them too: the artifacts take both names.
  expect(apk).toContain("nouride-home.apk*");
  expect(mac).toContain("path: |\n            dist-mac/nouride-home-*.dmg*\n");
});

test("the release notes link both downloads, and speak of the first opening only for an ad-hoc build", () => {
  const adhoc = run("release-downloads.sh", ["0.2.3", "adhoc"]);
  expect(adhoc.code).toBe(0);
  expect(adhoc.out).toContain("(https://github.com/nouverse/nouride-home/releases/download/v0.2.3/nouride-home.apk)");
  expect(adhoc.out).toContain("(https://github.com/nouverse/nouride-home/releases/download/v0.2.3/nouride-home-macos.dmg)");
  expect(adhoc.out).toContain("Apple silicon or Intel");
  expect(adhoc.out).toContain("not notarized");
  expect(adhoc.out).toContain("Open Anyway");
  const signed = run("release-downloads.sh", ["0.2.3", "developer-id"]);
  expect(signed.code).toBe(0);
  expect(signed.out).toContain("nouride-home-macos.dmg");
  expect(signed.out).not.toContain("notarized");
  expect(signed.out).not.toContain("Open Anyway");
  expect(run("release-downloads.sh", ["0.2.3", "signed"]).code).toBe(1);
  expect(run("release-downloads.sh", ["v0.2.3", "adhoc"]).code).toBe(1);
  // The workflow adds them once, and takes the mode from the same step as the build.
  const mac = job("mac");
  expect(mac).toContain('scripts/release-downloads.sh "$NOURIDE_HOME_VERSION" "$SIGNING"');
  expect(mac).toContain("if ! grep -q 'nouride-home-macos.dmg' \"$RUNNER_TEMP/notes.md\"; then");
});

test("the cask names no architecture, and clears the quarantine only for an ad-hoc build", () => {
  const adhoc = run("mac-cask.sh", ["0.2.3", SHA, "adhoc"]);
  expect(adhoc.code).toBe(0);
  expect(adhoc.out).toContain('  version "0.2.3"\n');
  expect(adhoc.out).toContain(`  sha256 "${SHA}"\n`);
  expect(adhoc.out).toContain('url "https://github.com/nouverse/nouride-home/releases/download/v#{version}/nouride-home-#{version}.dmg"');
  expect(adhoc.out).not.toContain("depends_on arch");
  // The app updates itself: brew leaves it to the app, in Homebrew's order of stanzas (after livecheck).
  expect(adhoc.out).toContain("    strategy :github_latest\n  end\n\n  auto_updates true\n  depends_on macos: :ventura\n");
  expect(adhoc.out).toContain('run "/usr/bin/xattr", args: ["-dr", "com.apple.quarantine", "{{appdir}}/Nouride Home.app"]');
  expect(adhoc.out.trimEnd().endsWith("end")).toBe(true);
  const signed = run("mac-cask.sh", ["0.2.3", SHA, "developer-id"]);
  expect(signed.code).toBe(0);
  expect(signed.out).not.toContain("quarantine");
  expect(signed.out).not.toContain("postflight");
  expect(signed.out).toContain('app "Nouride Home.app"');
  // Everything but the lines the mode decides is the same cask.
  const without = (text: string): string => text.replace(/\n\n  # The app is signed ad-hoc[\s\S]*?\n  end\n/, "\n");
  expect(without(adhoc.out)).toBe(signed.out);
});

test("the cask is not written from a version, a sha256 or a mode that is not one", () => {
  expect(run("mac-cask.sh", ["v0.2.3", SHA, "adhoc"]).code).toBe(1);
  expect(run("mac-cask.sh", ["0.2.3", SHA.slice(1), "adhoc"]).code).toBe(1);
  expect(run("mac-cask.sh", ["0.2.3", "", "adhoc"]).code).toBe(1);
  expect(run("mac-cask.sh", ["0.2.3", SHA, ""]).code).toBe(1);
  expect(run("mac-cask.sh", ["0.2.3", SHA, "notarized"]).out).toBe("");
});

test("the workflow writes the cask with that script, in the mode the app was signed in", () => {
  const cask = job("cask");
  expect(cask).toContain("SIGNING: ${{ needs.mac.outputs.signing }}");
  expect(cask).toContain('home/scripts/mac-cask.sh "$VERSION" "$SHA256" "$SIGNING" > tap/Casks/nouride-home.rb');
  expect(job("mac")).toContain("signing: ${{ steps.signing.outputs.mode }}");
});

// The Mac app's own update: the key it trusts, the feed a release publishes, and scripts/check-update-feed, which
// reads that feed back as the app does. Its cases run on a tarball signed for 0.2.4 by a key made for these tests
// (fixtures/update-feed: the public half only).
const fixtures = join(root, "apps/desktop/tests/fixtures/update-feed");
const appConf = JSON.parse(read("apps/desktop/src-tauri/tauri.conf.json"));
const devConf = JSON.parse(read("apps/desktop/src-tauri/tauri.dev.conf.json"));
const TARBALL = "nouride-home-0.2.4.app.tar.gz";

test("the app trusts one updater key, asks its feed over https only, and wants the version in the signature", () => {
  const updater = appConf.plugins.updater;
  const pub = Buffer.from(updater.pubkey, "base64").toString();
  expect(pub).toStartWith("untrusted comment: minisign public key: ");
  expect(Buffer.from(pub.split("\n")[1], "base64").length).toBe(42);
  expect(updater.endpoints).toEqual(["https://github.com/nouverse/nouride-home/releases/latest/download/latest.json"]);
  expect(updater.requireSignedVersion).toBe(true);
  expect(updater.dangerousInsecureTransportProtocol).toBeUndefined();
  expect(appConf.bundle.createUpdaterArtifacts).toBe(true);
  // A developer's build is never offered an update, and builds with no key.
  expect(devConf.bundle.createUpdaterArtifacts).toBe(false);
});

test("the feed names the one universal app for both of the Mac's architectures, in this release", () => {
  const sig = readFileSync(join(fixtures, `${TARBALL}.sig`), "utf8").trim();
  const got = run("mac-update-feed.sh", ["0.2.4", join(fixtures, `${TARBALL}.sig`)]);
  expect(got.code).toBe(0);
  const feed = JSON.parse(got.out);
  expect(feed.version).toBe("0.2.4");
  expect(feed.pub_date).toMatch(/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$/);
  const url = "https://github.com/nouverse/nouride-home/releases/download/v0.2.4/nouride-home-0.2.4.app.tar.gz";
  expect(feed.platforms).toEqual({ "darwin-aarch64": { signature: sig, url }, "darwin-x86_64": { signature: sig, url } });
  expect(run("mac-update-feed.sh", ["v0.2.4", join(fixtures, `${TARBALL}.sig`)]).code).toBe(1);
  expect(run("mac-update-feed.sh", ["0.2.4", join(fixtures, "test-key.pub")]).code).toBe(1);
  // A signature made for another version is refused here, before the app would refuse it.
  const other = run("mac-update-feed.sh", ["0.2.5", join(fixtures, `${TARBALL}.sig`)]);
  expect(other.code).toBe(1);
  expect(other.err).toContain("not a signature made for version 0.2.5");
});

type Feed = { version: string; platforms: Record<string, { signature: string; url: string }> };

/** check-update-feed on a feed of fixtures in a folder of its own, after `change` has had its way with the files. */
function checkFeed(change: (dir: string, feed: Feed, conf: typeof appConf) => void = () => {}, tag = "v0.2.4"): { code: number; out: string; err: string } {
  const dir = mkdtempSync(join(tmpdir(), "update-feed-"));
  try {
    for (const name of readdirSync(fixtures)) copyFileSync(join(fixtures, name), join(dir, name));
    const signature = readFileSync(join(dir, `${TARBALL}.sig`), "utf8").trim();
    const url = `file://${dir}/${TARBALL}`;
    const feed: Feed = { version: "0.2.4", platforms: { "darwin-aarch64": { signature, url }, "darwin-x86_64": { signature, url } } };
    const conf = structuredClone(appConf);
    conf.version = "0.2.4";
    conf.plugins.updater.pubkey = readFileSync(join(dir, "test-key.pub"), "utf8").trim();
    change(dir, feed, conf);
    writeFileSync(join(dir, "latest.json"), JSON.stringify(feed));
    writeFileSync(join(dir, "tauri.conf.json"), JSON.stringify(conf));
    const done = Bun.spawnSync([join(root, "scripts/check-update-feed"), tag, `file://${dir}/latest.json`, `file://${dir}/tauri.conf.json`]);
    return { code: done.exitCode, out: done.stdout.toString(), err: done.stderr.toString() };
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
}

test("check-update-feed holds for a feed signed with the app's key for its version", () => {
  const got = checkFeed();
  expect(got.err).toBe("");
  expect(got.code).toBe(0);
  expect(got.out).toContain("signed by the app's key for 0.2.4, the app inside says 0.2.4");
  expect(got.out).toContain("the update feed holds");
});

test("check-update-feed refuses a tarball that is not the one signed", () => {
  const got = checkFeed((dir) => {
    const bytes = readFileSync(join(dir, TARBALL));
    bytes[bytes.length - 9] ^= 1;
    writeFileSync(join(dir, TARBALL), bytes);
  });
  expect(got.code).toBe(1);
  expect(got.err).toContain("the signature does not match the file");
});

test("check-update-feed refuses a signature by another key than the app's", () => {
  const got = checkFeed((_dir, _feed, conf) => {
    conf.plugins.updater.pubkey = appConf.plugins.updater.pubkey;
  });
  expect(got.code).toBe(1);
  expect(got.err).toMatch(/signed by key [0-9A-F]{16}, the app trusts [0-9A-F]{16}/);
});

test("check-update-feed refuses a feed whose version is not the one signed, or not the app's inside", () => {
  // A newer number in front of a package signed for 0.2.4: what requireSignedVersion stops in the app.
  const newer = checkFeed((_dir, feed, conf) => {
    feed.version = "0.2.5";
    conf.version = "0.2.5";
  }, "v0.2.5");
  expect(newer.code).toBe(1);
  expect(newer.err).toContain("signature is for version 0.2.4, not 0.2.5");
  const inside = checkFeed((dir, feed) => {
    const url = `file://${dir}/says-0.2.3.app.tar.gz`;
    const signature = readFileSync(join(dir, "says-0.2.3.app.tar.gz.sig"), "utf8").trim();
    feed.platforms = { "darwin-aarch64": { signature, url }, "darwin-x86_64": { signature, url } };
  });
  expect(inside.code).toBe(1);
  expect(inside.err).toContain("says version 0.2.3, not 0.2.4");
  expect(checkFeed((_dir, feed) => void (feed.version = "0.2.3")).err).toContain("latest.json announces 0.2.3, the tag is v0.2.4");
});

test("check-update-feed refuses a feed without both architectures, or pointing outside its release", () => {
  const one = checkFeed((_dir, feed) => void delete feed.platforms["darwin-x86_64"]);
  expect(one.code).toBe(1);
  expect(one.err).toContain("no url and signature for darwin-x86_64");
  const outside = checkFeed((_dir, feed) => void (feed.platforms["darwin-aarch64"].url = `file://${tmpdir()}/${TARBALL}`));
  expect(outside.code).toBe(1);
  expect(outside.err).toContain("is not an .app.tar.gz of this release");
});

test("check-update-feed refuses an app that would read its feed over plain http or with no version in the signature", () => {
  const http = checkFeed((_dir, _feed, conf) => void (conf.plugins.updater.endpoints = ["http://example.com/latest.json"]));
  expect(http.err).toContain("endpoints are not all https");
  const insecure = checkFeed((_dir, _feed, conf) => void (conf.plugins.updater.dangerousInsecureTransportProtocol = true));
  expect(insecure.err).toContain("allows insecure transport");
  const unbound = checkFeed((_dir, _feed, conf) => void delete conf.plugins.updater.requireSignedVersion);
  expect(unbound.err).toContain("does not require the version in the signature");
  for (const got of [http, insecure, unbound]) expect(got.code).toBe(1);
});

test("a release signs the app's update, checks the feed before attaching it, and again from the release", () => {
  const mac = job("mac");
  const build = mac.slice(mac.indexOf("- name: Build"), mac.indexOf("- name: Developer ID certificate"));
  const feed = mac.slice(mac.indexOf("- name: Update feed"), mac.indexOf("- name: Remove the certificate"));
  for (const step of [build, feed]) {
    expect(step).toContain("TAURI_SIGNING_PRIVATE_KEY: ${{ secrets.TAURI_SIGNING_PRIVATE_KEY }}");
    expect(step).toContain("TAURI_SIGNING_PRIVATE_KEY_PASSWORD: ${{ secrets.TAURI_SIGNING_PRIVATE_KEY_PASSWORD }}");
  }
  expect(mac.indexOf("- name: Update feed")).toBeGreaterThan(mac.indexOf("- name: Sign and package"));
  expect(feed).toContain('bun --bun tauri signer sign --app-version "$NOURIDE_HOME_VERSION" "$tarball"');
  expect(feed).toContain('scripts/mac-update-feed.sh "$NOURIDE_HOME_VERSION" "$tarball.sig" > dist-mac/latest.json');
  expect(feed).toContain('scripts/check-update-feed "v$NOURIDE_HOME_VERSION" "file://$here/latest.json"');
  const attach = mac.slice(mac.indexOf("- name: Attach to the release"), mac.indexOf("- name: The update feed, as the apps read it"));
  expect(attach).toContain('"dist-mac/nouride-home-$NOURIDE_HOME_VERSION.app.tar.gz" "dist-mac/nouride-home-$NOURIDE_HOME_VERSION.app.tar.gz.sig"');
  expect(attach).toContain("dist-mac/latest.json");
  const after = mac.slice(mac.indexOf("- name: The update feed, as the apps read it"));
  expect(after).toContain("if: github.event_name == 'release'");
  expect(after).toContain('scripts/check-update-feed "$RELEASE_TAG"');
  expect(mac).toContain("dist-mac/nouride-home-*.app.tar.gz*");
  // The tarball is the app as signed, from the disk image's folder, after every signature and staple.
  const tarball = packaging.indexOf('COPYFILE_DISABLE=1 tar -C "$stage/image" -czf "$tarball" "Nouride Home.app"');
  expect(tarball).toBeGreaterThan(packaging.indexOf('xcrun stapler staple "$app"'));
  expect(tarball).toBeGreaterThan(packaging.indexOf('ditto "$app" "$stage/image/Nouride Home.app"'));
});
