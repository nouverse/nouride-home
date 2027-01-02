// The page in the app's web view, over adb's forward to its debugging socket (an emulator opens it for every app).
//   page.ts sign-in <password> <session>    signs in on the page and opens the conversation, until the phone keeps it
//   page.ts again <session> <picture>       opens the conversation again: what is kept, when its messages are there and how
//                                           many of Nouride's answers had come by then, and once Nouride has answered, whether
//                                           its person is signed in still and what is kept then
//   page.ts kept                            what is kept
const [what, ...given] = process.argv.slice(2);
const SOCKET = "http://127.0.0.1:9333";
const BASE = "http://10.0.2.2:18491";

interface Listed {
  type: string;
  url: string;
  webSocketDebuggerUrl: string;
}

async function listed(): Promise<Listed> {
  for (let n = 0; n < 120; n += 1) {
    const all = (await fetch(`${SOCKET}/json`).then((answer) => answer.json()).catch(() => [])) as Listed[];
    const one = all.find((each) => each.type === "page" && each.url.startsWith(BASE));
    if (one) return one;
    await Bun.sleep(500);
  }
  throw new Error("no page of Nouride's in the web view");
}

const socket = new WebSocket((await listed()).webSocketDebuggerUrl);
await new Promise((resolve, reject) => {
  socket.onopen = resolve;
  socket.onerror = reject;
});
let last = 0;
const waiting = new Map<number, (message: { result?: any; error?: { message: string } }) => void>();
socket.onmessage = ({ data }) => {
  const message = JSON.parse(String(data));
  waiting.get(message.id)?.(message);
};
const send = (method: string, params: object = {}): Promise<any> =>
  new Promise((resolve, reject) => {
    last += 1;
    waiting.set(last, (message) => (message.error ? reject(new Error(`${method}: ${message.error.message}`)) : resolve(message.result)));
    socket.send(JSON.stringify({ id: last, method, params }));
  });
async function inPage(expression: string): Promise<any> {
  const { result, exceptionDetails } = await send("Runtime.evaluate", { expression, awaitPromise: true, returnByValue: true });
  if (exceptionDetails) throw new Error(exceptionDetails.exception?.description ?? exceptionDetails.text);
  return result.value;
}
async function until(expression: string, seconds: number): Promise<any> {
  for (let n = 0; n < seconds * 10; n += 1) {
    const value = await inPage(expression).catch(() => null);
    if (value) return value;
    await Bun.sleep(100);
  }
  throw new Error(`not within ${seconds} s: ${expression.slice(0, 120)}`);
}

/** What the browser holds under the dashboard's name, read past the dashboard. */
const KEPT = `(async () => {
  const names = (await indexedDB.databases()).map((one) => one.name);
  const storage = { persisted: await navigator.storage?.persisted?.() ?? "no navigator.storage here", secure: isSecureContext };
  if (!names.includes("nouride")) return { conversations: 0, bytes: 0, local: localStorage.length, ...storage };
  const db = await new Promise((done, no) => { const asked = indexedDB.open("nouride"); asked.onsuccess = () => done(asked.result); asked.onerror = () => no(asked.error); });
  const all = (name) => new Promise((done, no) => { const asked = db.transaction(name).objectStore(name).getAll(); asked.onsuccess = () => done(asked.result); asked.onerror = () => no(asked.error); });
  const chats = await all("chats");
  const page = await all("page");
  db.close();
  return { conversations: chats.length, bytes: JSON.stringify(chats).length + JSON.stringify(page).length, turn: page.find((row) => row.id === "whose")?.turn, local: localStorage.length, ...storage };
})()`;
/** When the first message is there, on the page's own clock, and the line that says whose word it is. */
const WATCH = `(() => {
  const seen = (window.__seen = {});
  const note = (name) => { seen[name] ??= Math.round(performance.now()); };
  new MutationObserver(() => {
    if (document.querySelector('[aria-busy="true"][aria-label="loading"]')) note("skeleton");
    if (document.querySelector("[data-person], [data-agent]")) note("message");
    const line = document.querySelector("[data-from-device]")?.textContent;
    if (line) seen.line = line;
  }).observe(document, { childList: true, subtree: true, characterData: true });
})()`;
const chat = (session: string) => `${BASE}/dashboard/chat/${encodeURIComponent(session)}`;

if (what === "sign-in") {
  const [password, session] = given;
  const status = await inPage(`fetch("/api/control/auth/login", { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify({ username: "e2e", password: ${JSON.stringify(password)} }) }).then((answer) => answer.status)`);
  if (status !== 200) throw new Error(`the sign-in was answered with ${status}`);
  await send("Page.enable");
  await send("Page.navigate", { url: chat(session!) });
  await until(`!!document.querySelector("[data-person], [data-agent]")`, 60);
  await until(`${KEPT}.then((kept) => kept.conversations > 0)`, 30);
  console.log(JSON.stringify(await inPage(KEPT)));
}
if (what === "again") {
  const [session, picture] = given;
  const kept = await inPage(KEPT);
  await send("Page.enable");
  await send("Page.addScriptToEvaluateOnNewDocument", { source: WATCH });
  await send("Page.navigate", { url: chat(session!) });
  await until(`window.__seen?.message && window.__seen?.line`, 40).catch(() => null);
  // An emulator without a graphics card paints a while after the page has it.
  await Bun.sleep(1_500);
  const seen = await inPage(`({ ...window.__seen, messages: document.querySelectorAll("[data-message]").length,
    answersBefore: performance.getEntriesByType("resource").filter((one) => one.name.includes("/api/") && one.responseEnd > 0 && one.responseEnd < (window.__seen.message ?? Infinity)).length })`);
  await Bun.$`adb exec-out screencap -p > ${picture}`.quiet();
  const signedIn = (await inPage(`fetch("/api/control/auth/me").then((answer) => answer.status)`)) === 200;
  await Bun.sleep(3_000);
  const { conversations } = await inPage(KEPT);
  console.log(JSON.stringify({ kept, seen, signedIn, keptThen: conversations }));
}
if (what === "kept") console.log(JSON.stringify(await inPage(KEPT)));
process.exit(0);
