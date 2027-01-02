// Between the phone and Nouride: between.ts <port> <nouride's port> <file>. While <file> is there, every answer of Nouride's
// is held for as many seconds as it says, so what the page shows meanwhile is what the phone kept.
import { existsSync, readFileSync } from "node:fs";

const [port, behind, held] = process.argv.slice(2);
Bun.serve({
  hostname: "127.0.0.1",
  port: Number(port),
  idleTimeout: 0,
  async fetch(request) {
    const url = new URL(request.url);
    if (url.pathname.startsWith("/api/") && existsSync(held!)) await Bun.sleep(1000 * Number(readFileSync(held!, "utf8")));
    return fetch(`http://127.0.0.1:${behind}${url.pathname}${url.search}`, { method: request.method, headers: request.headers, body: request.body, redirect: "manual", decompress: false, signal: request.signal } as RequestInit);
  },
});
