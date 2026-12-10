/**
 * What "Run it on this computer" does when pressed. Where Nouride runs on this system, the press is the person asking
 * for it: the first setup starts at once. Where it does not yet (Windows), the answer is still offered, marked as
 * coming, never hidden and never dead: pressed, it says so in a sentence, and the other answer is offered under it.
 */
export function pressHere(runsHere: boolean): "setup" | "soon" {
  return runsHere ? "setup" : "soon";
}
