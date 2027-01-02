// Home Dev on the test phone, driven from the box over adb: aimed at a sandbox, ended, opened again by its icon, and asked what
// its page saw (marks.js, which between.ts puts into the page). Nothing is attached to the page before it has been drawn.
//   phone.ts aim <base>                      the app stopped and pointed at that Nouride, as its More tab does
//   phone.ts sign-in <base> <chat> [chat..]  signs in (PASSWORD) and opens each chat once, until the phone keeps it
//   phone.ts again <base> <label> <how> [n]  ended as <how> says with the last chat open, opened again by its icon, n times
//   phone.ts switch <base> <label> <chat> [n] from the list of chats to a chat, in the open app
//   phone.ts kept <base> | shot <file> | wake | sleep
import { $ } from "bun";
import { appendFileSync } from "node:fs";

const SERIAL = process.env.SERIAL;
if (!SERIAL) throw new Error("SERIAL: the phone, as `adb devices` names it");
const APP = process.env.APP ?? "tech.nouverse.nouride.home.dev";
const PORT = 9377;
const OUT = process.env.OUT ?? `${import.meta.dir}/out.jsonl`;
const sleep = (ms: number) => Bun.sleep(ms);
const adb = async (...args: string[]) => (await $`adb -s ${SERIAL} ${args}`.nothrow().quiet()).stdout.toString().replaceAll("\r", "");
const shell = (line: string) => adb("shell", line);
const pid = async () => (await shell(`pidof ${APP}`)).trim();

export async function wake() {
  await shell("input keyevent KEYCODE_WAKEUP; wm dismiss-keyguard");
  await sleep(700);
  if (/isStatusBarKeyguard=true|mDreamingLockscreen=true/.test(await shell("dumpsys window | grep -E 'isStatusBarKeyguard|mDreamingLockscreen'"))) await shell("input swipe 540 2000 540 600 200");
}

interface Page {
  eval(expression: string): Promise<any>;
  send(method: string, params?: object): Promise<any>;
  close(): void;
}

async function page(base: string, seconds = 40): Promise<Page> {
  for (let n = 0; n < seconds * 2; n += 1) {
    const now = await pid();
    if (now) {
      await adb("forward", `tcp:${PORT}`, `localabstract:webview_devtools_remote_${now.split(" ")[0]}`);
      const all = (await fetch(`http://127.0.0.1:${PORT}/json`, { signal: AbortSignal.timeout(3000) }).then((answer) => answer.json()).catch(() => [])) as any[];
      const one = all.find((each) => each.type === "page" && each.url.startsWith(base));
      if (one) return await attach(one.webSocketDebuggerUrl);
    }
    await sleep(500);
  }
  throw new Error(`no page of ${base} in the app`);
}

async function attach(address: string): Promise<Page> {
  const socket = new WebSocket(address);
  await new Promise((resolve, reject) => {
    socket.onopen = resolve;
    socket.onerror = reject;
  });
  let last = 0;
  const waiting = new Map<number, (message: any) => void>();
  socket.onmessage = ({ data }) => {
    const message = JSON.parse(String(data));
    waiting.get(message.id)?.(message);
  };
  const send = (method: string, params: object = {}): Promise<any> =>
    new Promise((resolve, reject) => {
      last += 1;
      const timer = setTimeout(() => reject(new Error(`${method}: no answer`)), 60_000);
      waiting.set(last, (message) => {
        clearTimeout(timer);
        message.error ? reject(new Error(`${method}: ${message.error.message}`)) : resolve(message.result);
      });
      socket.send(JSON.stringify({ id: last, method, params }));
    });
  return {
    send,
    close: () => socket.close(),
    async eval(expression) {
      const { result, exceptionDetails } = await send("Runtime.evaluate", { expression, awaitPromise: true, returnByValue: true });
      if (exceptionDetails) throw new Error(exceptionDetails.exception?.description ?? exceptionDetails.text);
      return result.value;
    },
  };
}

async function until(what: Page, expression: string, seconds: number): Promise<any> {
  for (let n = 0; n < seconds * 10; n += 1) {
    const value = await what.eval(expression).catch(() => null);
    if (value) return value;
    await sleep(100);
  }
  throw new Error(`not within ${seconds} s: ${expression.slice(0, 120)}`);
}

/** What the phone holds under the dashboard's name, read past the dashboard. */
const KEPT = `(async () => {
  const names = (await indexedDB.databases()).map((one) => one.name);
  const around = { persisted: (await navigator.storage?.persisted?.()) ?? "no navigator.storage here", secure: isSecureContext, worker: Boolean(navigator.serviceWorker?.controller) };
  if (!names.includes("nouride")) return { conversations: 0, bytes: 0, ...around };
  const db = await new Promise((done, no) => { const asked = indexedDB.open("nouride"); asked.onsuccess = () => done(asked.result); asked.onerror = () => no(asked.error); });
  const all = (name) => new Promise((done, no) => { const asked = db.transaction(name).objectStore(name).getAll(); asked.onsuccess = () => done(asked.result); asked.onerror = () => no(asked.error); });
  const chats = db.objectStoreNames.contains("chats") ? await all("chats") : [];
  const rows = db.objectStoreNames.contains("page") ? await all("page") : [];
  db.close();
  return { conversations: chats.length, bytes: JSON.stringify(chats).length + JSON.stringify(rows).length, ...around };
})()`;
const chat = (base: string, session: string) => `${base}/dashboard/chat/${encodeURIComponent(session)}`;
const ICON = `am start -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -f 0x10200000 -n ${APP}/tech.nouverse.nouride.android.ui.StatusActivity`;

/** Opened by its icon. Says when the phone was asked for the app, on the phone's own clock, as the page's is. */
async function open(): Promise<number> {
  await shell("logcat -c");
  await shell(ICON);
  const line = (await shell("logcat -d -v epoch -s ActivityTaskManager:I")).split("\n").find((each) => each.includes("START u0") && each.includes(APP));
  if (!line) throw new Error("no start of the app in the phone's log");
  return Number(line.trim().split(/\s+/)[0]) * 1000;
}

/** After a fresh start the app shows its own first page: its button opens the dashboard, pressed as a person does. */
async function enter(): Promise<boolean> {
  await sleep(1800);
  if (!/topResumedActivity.*StatusActivity/.test(await shell("dumpsys activity activities | grep topResumedActivity"))) return false;
  await shell("input tap 540 1495");
  return true;
}

const ENDS: Record<string, () => Promise<void>> = {
  // As Android ends an app it needs the room of: in the background, with its screens remembered.
  async killed() {
    await shell("input keyevent KEYCODE_HOME");
    await sleep(2500);
    await shell(`am kill ${APP}`);
    await sleep(700);
    const left = await pid();
    if (left) await shell(`run-as ${APP} kill -9 ${left}`);
  },
  async stopped() {
    await shell(`am force-stop ${APP}`);
  },
  // Its card pushed off the phone's own list of open apps, by a finger.
  async swiped() {
    await shell("input keyevent KEYCODE_APP_SWITCH");
    await sleep(1500);
    const list = await shell("uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; cat /sdcard/ui.xml; rm /sdcard/ui.xml");
    const card = /content-desc="Nouride Home Dev,[^"]*"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"/.exec(list);
    if (!card) throw new Error("no card of the app in the phone's list");
    const [x, y] = [(Number(card[1]) + Number(card[3])) / 2, (Number(card[2]) + Number(card[4])) / 2];
    await shell(`input swipe ${x} ${y} ${x < 540 ? 5 : 1075} ${y} 120`);
    await sleep(1500);
    await shell("input keyevent KEYCODE_HOME");
  },
};

const load = async () => (await Bun.file("/proc/loadavg").text()).split(" ")[0];
const warmth = async () => Number(/temperature: (\d+)/.exec(await shell("dumpsys battery"))?.[1]) / 10;
const say = (row: object) => {
  const line = JSON.stringify(row);
  console.log(line);
  appendFileSync(OUT, `${line}\n`);
};

const [what, ...given] = process.argv.slice(2);
if (what === "wake") await wake();
if (what === "sleep") await shell("input keyevent KEYCODE_SLEEP");
if (what === "shot") await Bun.write(given[0]!, (await $`adb -s ${SERIAL} exec-out screencap -p`.quiet()).stdout);
if (what === "aim") {
  await shell(`am force-stop ${APP}`);
  const place = `<?xml version='1.0' encoding='utf-8' standalone='yes' ?>\n<map>\n    <string name="where">REMOTE</string>\n    <string name="address">${given[0]}</string>\n</map>\n`;
  await $`adb -s ${SERIAL} shell run-as ${APP} sh -c ${"'cat > shared_prefs/place.xml'"} < ${Buffer.from(place)}`.quiet();
  console.log((await shell(`run-as ${APP} cat shared_prefs/place.xml`)).trim());
}
if (what === "sign-in") {
  const [base, ...chats] = given;
  await wake();
  await shell(ICON);
  await enter();
  const one = await page(base!, 12);
  const status = await one.eval(`fetch("/api/control/auth/login", { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify({ username: "e2e", password: ${JSON.stringify(process.env.PASSWORD)} }) }).then((answer) => answer.status)`);
  if (status !== 200) throw new Error(`the sign-in was answered with ${status}`);
  const from = Date.now();
  console.log("signed in");
  for (const session of chats) {
    console.log("to a chat", Date.now() - from);
    await one.send("Page.navigate", { url: chat(base!, session) });
    await until(one, `location.pathname.includes(${JSON.stringify(encodeURIComponent(session))}) && !!document.querySelector("[data-person], [data-agent]")`, 90);
    await sleep(4000);
  }
  console.log(JSON.stringify(await one.eval(KEPT)));
  one.close();
}
if (what === "again") {
  const [base, label, how, times] = given;
  for (let run = 1; run <= Number(times ?? 1); run += 1) {
    await wake();
    if (ENDS[how!]) await ENDS[how!]!();
    await sleep(2500);
    const gone = !(await pid());
    const asked = await open();
    const fresh = await enter();
    await sleep(Number(process.env.WAIT ?? 5000));
    const one = await page(base!, 20);
    // Opened from its first page, the app shows the dashboard's own first page: the chat is gone to from there.
    if (fresh && process.env.CHAT) {
      await one.send("Page.navigate", { url: chat(base!, process.env.CHAT) });
      await sleep(500);
    }
    await until(one, `window.__marks?.seen.message !== undefined && window.__marks?.seen.current !== undefined`, 60).catch(() => null);
    const marks = await one.eval(`({ ...window.__marks.seen, origin: window.__marks.origin, path: location.pathname.slice(0, 40), messages: document.querySelectorAll("[data-message]").length, worker: Boolean(navigator.serviceWorker?.controller) })`);
    const since = (mark: number | undefined) => (mark === undefined ? null : Math.round(marks.origin + mark - asked));
    const kept = await one.eval(KEPT).catch(() => null);
    const signedIn = (await one.eval(`fetch("/api/control/auth/me").then((answer) => answer.status)`)) === 200;
    say({
      label, how, run, gone, fresh, pageAfter: Math.round(marks.origin - asked), fcp: since(marks.fcp), skeleton: since(marks.skeleton), message: since(marks.message), painted: since(marks.painted), current: since(marks.current),
      onPage: { message: Math.round(marks.message), current: Math.round(marks.current), skeleton: marks.skeleton === undefined ? null : Math.round(marks.skeleton) },
      answersBefore: marks.answersBefore, line: marks.line ?? null, ...(marks.store ? { store: marks.store } : {}), messages: marks.messages, worker: marks.worker, path: marks.path, signedIn, kept, load: await load(), warmth: await warmth(),
    });
    one.close();
  }
}
if (what === "switch") {
  const [base, label, session, times] = given;
  await wake();
  const one = await page(base!);
  for (let run = 1; run <= Number(times ?? 1); run += 1) {
    await one.send("Page.navigate", { url: `${base}/dashboard/chat` });
    const link = `[...document.querySelectorAll("a[href]")].find((each) => each.getAttribute("href").includes(${JSON.stringify(encodeURIComponent(session!))}) || each.getAttribute("href").includes(${JSON.stringify(session)}))`;
    await until(one, `location.pathname.endsWith("/dashboard/chat") && !!(${link})`, 60);
    await sleep(3000);
    const clicked = await one.eval(`(() => { for (const key of ["skeleton", "message", "copy", "current", "painted", "line"]) delete window.__marks.seen[key]; const at = performance.now(); (${link}).click(); return at; })()`);
    await until(one, `window.__marks.seen.message !== undefined && window.__marks.seen.current !== undefined`, 60).catch(() => null);
    await sleep(1500);
    const marks = await one.eval(`({ ...window.__marks.seen, path: location.pathname.slice(0, 40), messages: document.querySelectorAll("[data-message]").length })`);
    const since = (mark: number | undefined) => (mark === undefined ? null : Math.round(mark - clicked));
    say({ label, how: "switch", run, skeleton: since(marks.skeleton), message: since(marks.message), painted: since(marks.painted), current: since(marks.current), messages: marks.messages, path: marks.path, load: await load(), warmth: await warmth() });
  }
  one.close();
}
if (what === "kept") {
  const one = await page(given[0]!);
  console.log(JSON.stringify(await one.eval(KEPT)));
  one.close();
}
process.exit(0);
