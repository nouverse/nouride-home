import { expect, test } from "bun:test";
import { readFileSync } from "node:fs";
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
    /gh release upload "\$RELEASE_TAG" --clobber \\\n\s+"dist-mac\/nouride-home-\$NOURIDE_HOME_VERSION\.dmg" "dist-mac\/nouride-home-\$NOURIDE_HOME_VERSION\.dmg\.sha256" \\\n\s+dist-mac\/nouride-home-macos\.dmg dist-mac\/nouride-home-macos\.dmg\.sha256\n/,
  );
  expect(packaging).toContain("FIXED=nouride-home-macos.dmg");
  expect(packaging).toContain('cp "$dmg" "$out/$FIXED"');
  expect(packaging).toContain('shasum -a 256 "$FIXED" > "$FIXED.sha256"');
  // A dry run keeps them too: the artifacts take both names.
  expect(apk).toContain("nouride-home.apk*");
  expect(mac).toContain("path: dist-mac/nouride-home-*.dmg*");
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
