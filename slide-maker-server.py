#!/usr/bin/env python3
"""Serves slide-maker.html and keeps its saved settings in a JSON file.

The page saves its palettes and saved riso patterns here by itself, so they live in
slide-maker-settings.json next to this script (not in the browser) and survive reloads,
other browsers and clearing browser data.

Run:   python3 slide-maker-server.py [port]      (default port 8765)
Open:  http://127.0.0.1:8765 (production) or http://127.0.0.1:8765/slide-maker.html (dev)

Only this machine can reach it (it listens on 127.0.0.1). It serves just the page and the
settings: GET /settings reads the JSON, PUT /settings replaces it, GET /mode says which.
It also lists the fonts in Fonts/ (GET /fonts) and serves them, for the page's Font picker, and
keeps fonts.json (the same list) up to date for a copy of the page without a server, like GitHub Pages.

Read-only unless you're the owner: saving only works on a machine that has a file called
.slide-maker-owner next to this script. That file is in .gitignore, so it never goes into the
repo; anyone who clones it and runs this server gets the saved palettes and riso patterns to use, but
the page can't change the JSON and the server refuses every PUT. To be the owner on a machine:
    touch .slide-maker-owner.js
(It's an empty script the page also loads, so the page can tell it's on the owner's computer even
when the server isn't running, and only there shows the server status and start command.)
"""
import json
import os
import sys
import tempfile
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

HERE = os.path.dirname(os.path.abspath(__file__))
PAGE = os.path.join(HERE, "slide-maker.html")
SETTINGS = os.path.join(HERE, "slide-maker-settings.json")
OWNER_FILE = os.path.join(HERE, ".slide-maker-owner.js")
PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 8765
MAX_BYTES = 5 * 1024 * 1024
LOCAL_HOSTS = {f"127.0.0.1:{PORT}", f"localhost:{PORT}"}
FONTS_DIR = os.path.join(HERE, "Fonts")
FONT_TYPES = {".otf": "font/otf", ".ttf": "font/ttf", ".woff": "font/woff", ".woff2": "font/woff2"}


def font_files():
    """Every font under Fonts/ (subfolders too), as paths relative to it, sorted."""
    found = []
    for root, _dirs, files in os.walk(FONTS_DIR):
        for name in files:
            if os.path.splitext(name)[1].lower() in FONT_TYPES:
                found.append(os.path.relpath(os.path.join(root, name), FONTS_DIR).replace(os.sep, "/"))
    return sorted(found, key=str.lower)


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
        # "/" is the production page (index.html forwards to it); /slide-maker.html is the dev page.
        if path in ("/", "/index.html", "/slide-maker.html"):
            with open(PAGE if path == "/slide-maker.html" else os.path.join(HERE, "index.html"), "rb") as f:
                return self._send(200, f.read(), "text/html; charset=utf-8")
        if path == "/settings":
            body = b"{}"
            if os.path.exists(SETTINGS):
                with open(SETTINGS, "rb") as f:
                    body = f.read() or b"{}"
            return self._send(200, body, "application/json")
        if path == "/fonts":
            return self._send(200, json.dumps(font_files()).encode(), "application/json")
        if path.startswith("/fonts/") or path.startswith("/Fonts/"):
            from urllib.parse import unquote
            rel = unquote(path[len("/fonts/"):])
            if rel not in font_files():          # only fonts that are listed: no other files
                return self._send(404, b"not found")
            with open(os.path.join(FONTS_DIR, rel), "rb") as f:
                return self._send(200, f.read(), FONT_TYPES[os.path.splitext(rel)[1].lower()])
        if path == "/mode":
            mode = {"editable": is_owner()}
            if mode["editable"]:
                mode["folder"] = HERE   # the owner's page shows the start command for this folder
            return self._send(200, json.dumps(mode).encode(), "application/json")
        if path == "/.slide-maker-owner.js":
            if not is_owner():
                return self._send(404, b"not found")
            with open(OWNER_FILE, "rb") as f:
                return self._send(200, f.read(), "text/javascript; charset=utf-8")
        self._send(404, b"not found")

    def do_PUT(self):
        if not self._local():
            return self._send(403, b"forbidden")
        if self.path.split("?", 1)[0] != "/settings":
            return self._send(404, b"not found")
        if not is_owner():
            return self._send(403, b"read-only: no .slide-maker-owner.js file on this machine")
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


def write_fonts_list():
    """fonts.json: the same list as GET /fonts, for a copy of the page with no server (GitHub Pages).
    Rewritten every time the server starts, so commit it after adding fonts."""
    path = os.path.join(HERE, "fonts.json")
    text = json.dumps(font_files(), indent=2) + "\n"
    if not os.path.exists(path) or open(path, encoding="utf-8").read() != text:
        with open(path, "w", encoding="utf-8") as f:
            f.write(text)


if __name__ == "__main__":
    write_fonts_list()
    mode = "owner: saving on" if is_owner() else "read-only: no .slide-maker-owner.js here"
    print(f"Production page: http://127.0.0.1:{PORT}")
    print(f"Dev page: http://127.0.0.1:{PORT}/slide-maker.html  (settings in {os.path.basename(SETTINGS)}, {mode})")
    ThreadingHTTPServer(("127.0.0.1", PORT), Handler).serve_forever()
