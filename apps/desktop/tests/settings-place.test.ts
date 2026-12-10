import { expect, test } from "bun:test";
import { pressPlace, shownPlace } from "../src/modules/settings/placeChoice";

test("the choice shows the place in use, and Another computer while its address is typed", () => {
  expect(shownPlace("here", false)).toBe("here");
  expect(shownPlace("remote", false)).toBe("remote");
  expect(shownPlace(null, false)).toBe("here");
  expect(shownPlace("here", true)).toBe("remote");
});

test("Another computer opens the address section and changes nothing yet", () => {
  expect(pressPlace("here", "remote", true)).toEqual({ asking: true, chooseHere: false, soon: false });
  expect(pressPlace("remote", "remote", true)).toEqual({ asking: true, chooseHere: false, soon: false });
});

test("This computer closes the section, and moves Nouride back only when it runs elsewhere", () => {
  // Cancel by another route: the address was being typed, Nouride still runs here, nothing to switch.
  expect(pressPlace("here", "here", true)).toEqual({ asking: false, chooseHere: false, soon: false });
  expect(pressPlace("remote", "here", true)).toEqual({ asking: false, chooseHere: true, soon: false });
});

test("where Nouride does not run yet, This computer changes nothing and says it is coming", () => {
  expect(pressPlace("remote", "here", false)).toEqual({ asking: false, chooseHere: false, soon: true });
  // Another computer is as anywhere else, and takes the sentence away.
  expect(pressPlace("remote", "remote", false)).toEqual({ asking: true, chooseHere: false, soon: false });
});
