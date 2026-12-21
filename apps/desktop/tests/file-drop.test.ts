import { expect, test } from "bun:test";
import { readFileSync } from "node:fs";
import { join } from "node:path";

// A file dragged from Finder onto the dashboard's window is the page's, as in a browser, so a chat attaches it. Tauri's
// own drag-and-drop handler is on for every window unless turned off, and on a Mac it answers the drag itself: WebKit
// never passes it on and the page hears no `dragover` or `drop`. Only a Mac compiles the window, so this holds the
// wiring in its source.
const rust = (name: string) => readFileSync(join(import.meta.dir, "../src-tauri/src", name), "utf8");

test("the dashboard's window turns Tauri's own drag-and-drop handler off", () => {
  const dashboard = rust("windows/dashboard.rs");
  const builder = dashboard.slice(dashboard.indexOf("let window = WebviewWindowBuilder::new"), dashboard.indexOf(".build()?;"));
  expect(builder).toContain("WebviewWindowBuilder::new(handle, LABEL,");
  expect(builder).toContain(".disable_drag_drop_handler()");
});
