import { expect, test } from "bun:test";
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";

// What the dashboard keeps in this app's web view stays there: spec/web-data.md, its words in spec/fixtures/web-data.json,
// which the Android and the iOS tests read too. A web view cannot run here, so the app's own sources are read for them.
const ROOT = join(import.meta.dir, "../../..");
const spec = JSON.parse(readFileSync(join(ROOT, "spec/fixtures/web-data.json"), "utf8")).desktop as { never: string[]; needs: string[] };

const files = (folder: string): string[] => (existsSync(folder) ? readdirSync(folder, { recursive: true, encoding: "utf8" }).map((name) => join(folder, name)) : []);
const crates = readdirSync(join(ROOT, "crates")).flatMap((crate) => files(join(ROOT, "crates", crate, "src")));
const sources = [...files(join(ROOT, "apps/desktop/src-tauri/src")), ...crates].filter((file) => file.endsWith(".rs"));
const configs = readdirSync(join(ROOT, "apps/desktop/src-tauri")).filter((name) => /^tauri.*\.json$/.test(name)).map((name) => join(ROOT, "apps/desktop/src-tauri", name));

test("no source or config of the app clears what the dashboard keeps, moves it, or keeps nothing of it", () => {
  // Were the folders moved, this would hold of nothing.
  expect(sources.some((file) => file.endsWith("windows/dashboard.rs"))).toBe(true);
  expect(configs.length).toBeGreaterThan(0);
  expect(spec.never.length).toBeGreaterThan(0);
  const found = [...sources, ...configs].flatMap((file) => {
    const text = readFileSync(file, "utf8");
    return spec.never.filter((word) => text.includes(word)).map((word) => `${file.slice(ROOT.length + 1)}: ${word}`);
  });
  expect(found).toEqual([]);
});
