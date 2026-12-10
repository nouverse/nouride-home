#!/usr/bin/env python3
"""A stand-in Nouride for the iOS app's walk in the simulator (UITests/WalkTests.swift): a `/health` that answers as
Nouride's does, and a dashboard of two pages with one of each link the app has a rule for. Nothing of Nouride runs.

    python3 apps/ios/e2e/stand-in.py [port]     # every address of this machine, port 18254
    python3 apps/ios/e2e/stand-in.py 18255 off  # a tunnel whose computer is off: 502 to everything, after a pause

The pause is what lets the walk see the card that says it is reconnecting: an address nothing listens at fails at
once, and the card is then on screen for its one second, between two looks of a test that looks once a second.
"""
import json
import sys
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

PAGE = """<!doctype html>
<html lang="en">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title}</title>
<style>
  body {{ font: 17px/1.5 system-ui; margin: 24px; background: #faf7f2; color: #221e2e; }}
  a {{ display: block; padding: 12px 0; color: #5e48b0; }}
</style>
<h1>{title}</h1>
<p id="inside"></p>
{links}
<script>
  // The app marks its web view's user agent; the dashboard draws its ways out only inside it.
  document.getElementById("inside").textContent =
    /NourideHome\\/2/.test(navigator.userAgent) ? "Inside Nouride Home" : "In a browser";
</script>
</html>
"""

FIRST = """
<a href="/dashboard/agents">Agents</a>
<a href="nouridehome://back">Back</a>
<a href="nouridehome://home">Back to Nouride Home</a>
<a href="/files/report.pdf" target="_blank">Open report.pdf</a>
<a href="/files/notes.txt">Download notes.txt</a>
<a href="https://example.com/">Another site</a>
"""

SECOND = """
<a href="nouridehome://back">Back</a>
"""


def pdf() -> bytes:
    """One page that says what it is, written out by hand: the objects, then where each starts."""
    text = b"BT /F1 28 Tf 72 700 Td (Stand-in report) Tj ET"
    objects = [
        b"<< /Type /Catalog /Pages 2 0 R >>",
        b"<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
        b"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >>",
        b"<< /Length %d >>\nstream\n%s\nendstream" % (len(text), text),
        b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>",
    ]
    out = b"%PDF-1.4\n"
    starts = []
    for number, body in enumerate(objects, 1):
        starts.append(len(out))
        out += b"%d 0 obj\n%s\nendobj\n" % (number, body)
    xref = len(out)
    out += b"xref\n0 %d\n0000000000 65535 f \n" % (len(objects) + 1)
    for start in starts:
        out += b"%010d 00000 n \n" % start
    out += b"trailer\n<< /Size %d /Root 1 0 R >>\nstartxref\n%d\n%%%%EOF\n" % (len(objects) + 1, xref)
    return out


OFF_PAUSE_SECONDS = 4


class StandIn(BaseHTTPRequestHandler):
    off = False

    def do_GET(self) -> None:
        path = self.path.split("?", 1)[0]
        if self.off:
            time.sleep(OFF_PAUSE_SECONDS)
            self.answer("text/html; charset=utf-8", b"<h1>502 Bad Gateway</h1>", code=502)
        elif path == "/health":
            self.answer("application/json", json.dumps({"status": "ok", "version": "0.0.0", "uptime": 1}).encode())
        elif path == "/dashboard/":
            self.answer("text/html; charset=utf-8", PAGE.format(title="Stand-in dashboard", links=FIRST).encode())
        elif path == "/dashboard/agents":
            self.answer("text/html; charset=utf-8", PAGE.format(title="Agents page", links=SECOND).encode())
        elif path == "/files/report.pdf":
            self.answer("application/pdf", pdf())
        elif path == "/files/notes.txt":
            self.answer("text/plain; charset=utf-8", b"Notes from the stand-in.\n", {"Content-Disposition": 'attachment; filename="notes.txt"'})
        else:
            self.send_error(404)

    def answer(self, kind: str, body: bytes, headers: dict[str, str] | None = None, code: int = 200) -> None:
        self.send_response(code)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        for name, value in (headers or {}).items():
            self.send_header(name, value)
        self.end_headers()
        self.wfile.write(body)


if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 18254
    StandIn.off = sys.argv[2:] == ["off"]
    ThreadingHTTPServer(("0.0.0.0", port), StandIn).serve_forever()
