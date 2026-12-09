import { expect, test } from "bun:test";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { has, t } from "../src/commons/lib/words";

// Back and Forward in the dashboard's window: what each does is `link_policy`'s (crates/link-policy, tested there).
// These hold the wiring in the binary, which only a Mac compiles and runs: the View menu's two items with their
// shortcuts, the swipe switched on, a mouse's side buttons heard, and the app's own pages kept out of the swipe's reach.
const rust = (name: string) => readFileSync(join(import.meta.dir, "../src-tauri/src", name), "utf8");

test("the View menu has Back and Forward, with the shortcuts a browser gives them and their words", () => {
  const menu = rust("app_menu.rs");
  expect(menu).toMatch(/MenuItem::with_id\(handle, BACK, t\(BACK\), false, Some\("CmdOrCtrl\+\["\)\)/);
  expect(menu).toMatch(/MenuItem::with_id\(handle, FORWARD, t\(FORWARD\), false, Some\("CmdOrCtrl\+\]"\)\)/);
  expect(menu).toContain('pub const BACK: &str = "menu_back";');
  expect(menu).toContain('pub const FORWARD: &str = "menu_forward";');
  expect(has("menu_back") && has("menu_forward")).toBe(true);
  expect([t("menu_back"), t("menu_forward")]).toEqual(["Back", "Forward"]);
});

test("each is offered by the rule, and does what the rule says", () => {
  const menu = rust("app_menu.rs");
  expect(menu).toContain("BACK => windows::dashboard::back(handle, &app()),");
  expect(menu).toContain("FORWARD => windows::dashboard::forward(handle, &app()),");
  const dashboard = rust("windows/dashboard.rs");
  expect(dashboard).toContain("then(link_policy::ways(true, &pages, current, shown, &app.dashboard().1));");
  expect(dashboard).toContain("way_out(handle, app, link_policy::back);");
  expect(dashboard).toContain("if shown && link_policy::forward_inside(&pages, current, &app.dashboard().1) {");
});

test("the two-finger swipe is switched on for the dashboard's window", () => {
  expect(rust("windows/history.rs")).toContain("setAllowsBackForwardNavigationGestures(true)");
  expect(rust("windows/dashboard.rs")).toContain("window.with_webview(|webview| history::allow_swipe(&webview))");
});

test("the swipe cannot walk back onto the app's own pages", () => {
  const dashboard = rust("windows/dashboard.rs");
  expect(dashboard).toContain("let loads = link_policy::own_page_loads(asked, applog::now_ms());");
  // Each place the app loads one of its own pages there says so first: the window's first page, and the cat.
  const asks = dashboard.split("asks_own_page();").length - 1;
  expect(asks).toBe(2);
  expect(dashboard).toMatch(/asks_own_page\(\);\s*let window = WebviewWindowBuilder::new/);
  expect(dashboard).toMatch(/asks_own_page\(\);\s*let _ = window\.navigate\(Url::parse\("tauri:\/\/localhost\/index\.html#\/unreachable"\)/);
});

test("a mouse's side buttons are heard from the app's start, over the dashboard's window only", () => {
  const mouse = rust("mouse.rs");
  expect(mouse).toContain("link_policy::side_button(pressed.buttonNumber() as i64)");
  expect(mouse).toContain("NSEventMask::OtherMouseDown");
  expect(mouse).toContain("if over.is_none() || over != dashboard {");
  expect(rust("main.rs")).toContain("mouse::watch(&handle);");
});
