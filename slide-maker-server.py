#!/usr/bin/env python3
"""Serves slide-maker.html and keeps its saved settings in a JSON file.

The page saves its palettes and "Set as default" values here by itself, so they live in
slide-maker-settings.json next to this script (not in the browser) and survive reloads,
other browsers and clearing browser data.

Run:   python3 slide-maker-server.py [port]      (default port 8765)
Open:  http://127.0.0.1:8765

Only this machine can reach it (it listens on 127.0.0.1). It serves just the page and the
settings: GET /settings reads the JSON, PUT /settings replaces it, GET /mode says which.

Read-only unless you're the owner: saving only works on a machine that has a file called
.slide-maker-owner next to this script. That file is in .gitignore, so it never goes into the
repo; anyone who clones it and runs this server gets the saved palettes and defaults to use, but
the page can't change the JSON and the server refuses every PUT. To be the owner on a machine:
    touch .slide-maker-owner
"""
import json
import os
import sys
import tempfile
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

HERE = os.path.dirname(os.path.abspath(__file__))
PAGE = os.path.join(HERE, "slide-maker.html")
SETTINGS = os.path.join(HERE, "slide-maker-settings.json")
OWNER_FILE = os.path.join(HERE, ".slide-maker-owner")
PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 8765
MAX_BYTES = 5 * 1024 * 1024
LOCAL_HOSTS = {f"127.0.0.1:{PORT}", f"localhost:{PORT}"}


def is_owner():
    # Checked on every request, so creating or deleting the file takes effect without a restart.
    return os.path.isfile(OWNER_FILE)


class Handler(BaseHTTPRequestHandler):
    def _send(self, code, body=b"", ctype="text/plain; charset=utf-8"):
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        if body:
            self.wfile.write(body)

    def _local(self):
        # Refuse requests that arrive under some other host name (DNS rebinding).
        return self.headers.get("Host", "") in LOCAL_HOSTS

    def do_GET(self):
        if not self._local():
            return self._send(403, b"forbidden")
        path = self.path.split("?", 1)[0]
        if path in ("/", "/slide-maker.html"):
            with open(PAGE, "rb") as f:
                return self._send(200, f.read(), "text/html; charset=utf-8")
        if path == "/settings":
            body = b"{}"
            if os.path.exists(SETTINGS):
                with open(SETTINGS, "rb") as f:
                    body = f.read() or b"{}"
            return self._send(200, body, "application/json")
        if path == "/mode":
            return self._send(200, json.dumps({"editable": is_owner()}).encode(), "application/json")
        self._send(404, b"not found")

    def do_PUT(self):
        if not self._local():
            return self._send(403, b"forbidden")
        if self.path.split("?", 1)[0] != "/settings":
            return self._send(404, b"not found")
        if not is_owner():
            return self._send(403, b"read-only: no .slide-maker-owner file on this machine")
        length = int(self.headers.get("Content-Length") or 0)
        if length <= 0 or length > MAX_BYTES:
            return self._send(413, b"too large or empty")
        try:
            data = json.loads(self.rfile.read(length))
            if not isinstance(data, dict):
                raise ValueError("not an object")
        except ValueError:
            return self._send(400, b"not JSON")
        # Write to a temporary file and swap it in, so the JSON is never left half-written.
        fd, tmp = tempfile.mkstemp(dir=HERE, prefix=".slide-maker-settings.", suffix=".tmp")
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            json.dump(data, f, indent=2, ensure_ascii=False)
            f.write("\n")
        os.replace(tmp, SETTINGS)
        self._send(204)

    def log_message(self, fmt, *args):
        if not (args and str(args[1]).startswith("2")):   # only report problems
            sys.stderr.write("%s\n" % (fmt % args))


if __name__ == "__main__":
    mode = "owner: saving on" if is_owner() else "read-only: no .slide-maker-owner here"
    print(f"Slide maker: http://127.0.0.1:{PORT}  (settings in {os.path.basename(SETTINGS)}, {mode})")
    ThreadingHTTPServer(("127.0.0.1", PORT), Handler).serve_forever()
