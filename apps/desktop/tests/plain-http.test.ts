import { expect, test } from "bun:test";
import { readFileSync } from "node:fs";
import { join } from "node:path";

// What macOS is told about plain HTTP (App Transport Security), in the Info.plist Tauri merges into the app's own.
// The address rule (spec/remote-address.md) takes `http://` on a private network only, and macOS is the second lock on
// that door: it is opened for the one range macOS refuses by itself, the tailnet's, and never for everything.
const plist = readFileSync(join(import.meta.dir, "../src-tauri/Info.plist"), "utf8").replace(/<!--[\s\S]*?-->/g, "");

function keys(text: string): string[] {
  return [...text.matchAll(/<key>([^<]+)<\/key>/g)].map((match) => match[1]);
}

test("plain HTTP is opened for the tailnet's range and nothing else", () => {
  expect(keys(plist)).toEqual(["NSAppTransportSecurity", "NSExceptionDomains", "100.64.0.0/10", "NSExceptionAllowsInsecureHTTPLoads"]);
  expect(plist).toMatch(/<key>NSExceptionAllowsInsecureHTTPLoads<\/key>\s*<true\/>/);
});

test("macOS is never told to allow every plain HTTP load", () => {
  expect(plist).not.toMatch(/NSAllowsArbitraryLoads/);
});

test("the release's packaging refuses an app that lost the exception", () => {
  const script = readFileSync(join(import.meta.dir, "../../../scripts/package-mac.sh"), "utf8");
  expect(script).toContain("NSAppTransportSecurity:NSExceptionDomains:100.64.0.0/10:NSExceptionAllowsInsecureHTTPLoads");
});
