// clean.ts <address..>: everything the app's web view keeps of those addresses, cleared: what pages wrote, their sessions, and the
// cached files. Needs `adb forward tcp:9377 localabstract:webview_devtools_remote_<pid>`, which phone.ts sets.
const origins = process.argv.slice(2);
const one = ((await fetch("http://127.0.0.1:9377/json").then((a) => a.json())) as any[]).find((each) => each.type === "page");
const socket = new WebSocket(one.webSocketDebuggerUrl);
await new Promise((r) => (socket.onopen = r));
let n = 0; const waits = new Map<number, (v: any) => void>();
socket.onmessage = ({ data }) => { const m = JSON.parse(String(data)); if (m.id) waits.get(m.id)?.(m.result ?? m.error); };
const send = (method: string, params = {}) => new Promise<any>((r) => { const id = ++n; waits.set(id, r); socket.send(JSON.stringify({ id, method, params })); });
await send("Page.navigate", { url: "about:blank" });
await Bun.sleep(1200);
const usage = async (origin: string) => { const u = await send("Storage.getUsageAndQuota", { origin }); return `${Math.round(u.usage)} bytes ${(u.usageBreakdown ?? []).filter((x: any) => x.usage).map((x: any) => `${x.storageType} ${x.usage}`).join(", ")}`; };
for (const origin of origins) {
  const before = await usage(origin);
  await send("Storage.clearDataForOrigin", { origin, storageTypes: "file_systems,indexeddb,local_storage,shader_cache,websql,service_workers,cache_storage" });
  console.log(origin, "| before:", before, "| after:", await usage(origin));
}
for (const domain of new Set(origins.map((each) => new URL(each).hostname))) await send("Network.deleteCookies", { name: "nouride_session", domain, path: "/" });
await send("Network.clearBrowserCache");
await Bun.sleep(800);
const { cookies } = await send("Network.getAllCookies");
console.log("cookies left:", (cookies ?? []).map((c: any) => `${c.name} ${c.domain}`).join("; ") || "none");
process.exit(0);
