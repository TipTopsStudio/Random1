"""A small stand-in for GitHub releases: redirects, ranges, a limited speed. hub.py port releases-folder file-with-the-latest-tag"""
import http.server, os, re, socketserver, sys, time
root, latest = sys.argv[2], sys.argv[3]
class H(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    def log_message(self, *a): pass
    def do_GET(self):
        p = self.path.split("?")[0]
        tag = open(latest).read().strip() if os.path.exists(latest) else "v1.0.0"
        to = p.replace("/releases/latest/download/", f"/releases/download/{tag}/") if "/latest/" in p else p.replace("/o/r/releases/download/", "/cdn/") if p.startswith("/o/r/") else None
        if to:
            self.send_response(302); self.send_header("Location", to); self.send_header("Content-Length", "0"); self.end_headers(); return
        path = os.path.join(root, *p.split("/")[2:])
        if not os.path.isfile(path): self.send_error(404); return
        size = os.path.getsize(path); r = re.match(r"bytes=(\d+)-(\d+)", self.headers.get("Range", "")); a, b = (int(r[1]), int(r[2])) if r else (0, size - 1)
        self.send_response(206 if r else 200); self.send_header("Content-Length", str(b - a + 1))
        if r: self.send_header("Content-Range", f"bytes {a}-{b}/{size}")
        self.end_headers()
        with open(path, "rb") as f:
            f.seek(a); left = b - a + 1
            while left > 0:
                d = f.read(min(65536, left)); self.wfile.write(d); left -= len(d)
                if r: time.sleep(0.02)
class S(socketserver.ThreadingMixIn, http.server.HTTPServer): 
    daemon_threads = True
    def handle_error(self, *a): pass
S(("127.0.0.1", int(sys.argv[1])), H).serve_forever()
