// Between the link and a Nouride of the sandbox: between.ts <host> <port> <nouride's port> <file> [marks.js]. It puts the marks into
// the page, and while <file> is there it holds every answer of Nouride's for as many seconds as the file says.
import { createHash } from "node:crypto";
import { existsSync, readFileSync } from "node:fs";

const [hostname, port, behind, held, which] = process.argv.slice(2);
const MARKS = readFileSync(`${import.meta.dir}/${which ?? "marks.js"}`, "utf8");
// Named after what is in it: a phone that reopens a page takes page and script from its cache, and would go on with the last one.
const AT = `/dashboard/assets/marks-${createHash("sha256").update(MARKS).digest("hex").slice(0, 12)}.js`;
Bun.serve({
  hostname,
  port: Number(port),
  idleTimeout: 0,
  async fetch(request) {
    const url = new URL(request.url);
    if (url.pathname === AT) return new Response(MARKS, { headers: { "content-type": "text/javascript", "cache-control": "public, max-age=31536000, immutable" } });
    if (url.pathname.startsWith("/api/") && existsSync(held!)) await Bun.sleep(1000 * Number(readFileSync(held!, "utf8")));
    const headers = new Headers(request.headers);
    const page = request.method === "GET" && url.pathname.startsWith("/dashboard") && !/\.(js|css|svg|png|webp|ico|woff2?|webmanifest|json|txt|map)$/.test(url.pathname);
    // The page itself whole each time, never "unchanged": an unchanged one is the phone's own copy, with the marks it had.
    if (page) for (const name of ["if-none-match", "if-modified-since"]) headers.delete(name);
    if (page) headers.set("accept-encoding", "identity");
    const answer = await fetch(`http://127.0.0.1:${behind}${url.pathname}${url.search}`, { method: request.method, headers, body: request.body, redirect: "manual", decompress: false, signal: request.signal } as RequestInit);
    if (!page || !answer.headers.get("content-type")?.includes("text/html")) return answer;
    const html = (await answer.text()).replace("<head>", `<head><script src="${AT}"></script>`);
    const out = new Headers(answer.headers);
    out.delete("content-length");
    return new Response(html, { status: answer.status, headers: out });
  },
});
console.log(`between ${hostname}:${port} and ${behind}`);
