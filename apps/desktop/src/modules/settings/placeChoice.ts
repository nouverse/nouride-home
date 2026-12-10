import type { Place } from "../../commons/lib/ipc";

/** Which answer Settings' choice shows: the place in use, or Another computer while its address section is open. */
export function shownPlace(place: Place | null, asking: boolean): Place {
  return asking ? "remote" : (place ?? "here");
}

export interface Press {
  /** The address section is open after the press. */
  asking: boolean;
  /** Nouride moves back to this computer. */
  chooseHere: boolean;
  /** The sentence that says Nouride will run on this system in a later version is shown under the choice. */
  soon: boolean;
}

/**
 * A press on the choice. Another computer opens the address section under it (nothing changes until Connect works);
 * This computer closes the section, and moves Nouride back here only when it runs elsewhere. On a system Nouride does
 * not run on yet (`runsHere` false), This computer changes nothing and says it is coming.
 */
export function pressPlace(place: Place | null, picked: Place, runsHere: boolean): Press {
  if (picked === "remote") return { asking: true, chooseHere: false, soon: false };
  if (!runsHere) return { asking: false, chooseHere: false, soon: true };
  return { asking: false, chooseHere: place !== "here", soon: false };
}
