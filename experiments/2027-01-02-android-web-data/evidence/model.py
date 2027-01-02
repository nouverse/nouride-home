"""A stand-in model on OpenAI's wire, with one answer for everything: model.py <port>"""
import json
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

SAID = "Done. It is on the shopping list now."
USAGE = {"prompt_tokens": 900, "completion_tokens": 12, "total_tokens": 912}


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *_) -> None:
        pass

    def whole(self, body: dict) -> None:
        data = json.dumps(body).encode()
        self.send_response(200)
        self.send_header("content-type", "application/json")
        self.send_header("content-length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self) -> None:
        self.whole({"object": "list", "data": [{"id": "mock-model", "object": "model"}]})

    def do_POST(self) -> None:
        asked = json.loads(self.rfile.read(int(self.headers.get("content-length", 0))) or b"{}")
        base = {"id": "x", "model": "mock-model"}
        if not asked.get("stream"):
            message = {"role": "assistant", "content": SAID}
            return self.whole({**base, "object": "chat.completion", "usage": USAGE, "choices": [{"index": 0, "message": message, "finish_reason": "stop"}]})
        self.send_response(200)
        self.send_header("content-type", "text/event-stream")
        self.end_headers()
        parts = [
            {"choices": [{"index": 0, "delta": {"role": "assistant", "content": SAID}, "finish_reason": None}]},
            {"choices": [{"index": 0, "delta": {}, "finish_reason": "stop"}]},
            {"choices": [], "usage": USAGE},
        ]
        for part in parts:
            self.wfile.write(b"data: " + json.dumps({**base, "object": "chat.completion.chunk", **part}).encode() + b"\n\n")
        self.wfile.write(b"data: [DONE]\n\n")


ThreadingHTTPServer(("127.0.0.1", int(sys.argv[1])), Handler).serve_forever()
