import { expect, test } from "bun:test";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { t } from "../src/commons/lib/words";
import { pressHere } from "../src/modules/first-run/hereAnswer";

const screen = readFileSync(join(import.meta.dir, "../src/modules/first-run/WhereScreen.tsx"), "utf8");

test("Run it on this computer starts the setup where Nouride runs, and says it is coming where it does not", () => {
  expect(pressHere(true)).toBe("setup");
  expect(pressHere(false)).toBe("soon");
});

test("the answer that is coming is marked, never hidden and never a dead button", () => {
  expect(screen).toContain('t("where_here_soon")');
  expect(screen).not.toMatch(/\bdisabled\b/);
  // It is drawn whatever the system: no branch leaves it out.
  expect(screen).not.toMatch(/runsHere\s*&&\s*<Answer/);
});

test("pressed, it says so in one sentence and offers the other answer", () => {
  expect(t("where_here_soon")).toBe("Coming soon");
  expect(t("where_here_soon_body")).toBe("Nouride will run on Windows in a later version.");
  expect(t("where_here_soon_body").match(/[.!?]/g)).toHaveLength(1);
  const said = screen.slice(screen.indexOf('t("where_here_soon_body")'));
  expect(said.slice(0, 200)).toContain('t("where_remote")');
});

test("what was wrong with an address leaves as soon as the address is changed", () => {
  const card = readFileSync(join(import.meta.dir, "../src/modules/first-run/AddressCard.tsx"), "utf8");
  const typing = card.slice(card.indexOf("onChange={(e) =>"), card.indexOf("onKeyDown="));
  expect(typing).toContain("setError(null)");
  expect(typing).toContain("setTyped(e.target.value)");
});
