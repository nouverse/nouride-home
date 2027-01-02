"""The pages of the run: one page for every host, which also asks another site for a picture, so that WebKit has something
to go through its records for."""
import http.server, itertools

count = itertools.count()
PAGE = """<!doctype html><title>Kept</title><style>html,body{height:100%%}</style><p>A page of %s</p>
<script>window.pressed = 0; addEventListener('click', (event) => { if (event.isTrusted) window.pressed += 1; });</script>
<img src="http://elsewhere.test:8899/picture.gif?%d" alt="">"""
GIF = bytes.fromhex("47494638396101000100800000000000ffffff21f90401000000002c00000000010001000002024401003b")


class Page(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        picture = self.path.startswith("/picture")
        body = GIF if picture else (PAGE % (self.headers.get("host"), next(count))).encode()
        self.send_response(200)
        self.send_header("content-type", "image/gif" if picture else "text/html; charset=utf-8")
        self.send_header("content-length", str(len(body)))
        self.send_header("cache-control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *_):
        pass


http.server.ThreadingHTTPServer(("127.0.0.1", 8899), Page).serve_forever()
