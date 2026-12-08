#!/usr/bin/env python3
import json
import os
import subprocess
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

BASE = Path(__file__).resolve().parent.parent
SITE = BASE / "src" / "index.html"
LOG_DIR = BASE / "src" / "logs"
LOG_DIR.mkdir(exist_ok=True)

def run(cmd):
    try:
        return subprocess.check_output(cmd, text=True, stderr=subprocess.DEVNULL, timeout=3).strip()
    except Exception:
        return "N/A"

def metrics():
    mem = run(["free", "-m"])
    disk = run(["df", "-h", str(BASE)])
    ps = run(["ps", "-eo", "pid,comm,%cpu,%mem", "--sort=-%cpu"])
    ss = run(["ss", "-lnt"])
    uptime = run(["uptime"])
    return {
        "time": time.strftime("%Y-%m-%d %H:%M:%S"),
        "hostname": os.uname().nodename,
        "uptime": uptime,
        "memory": mem,
        "disk": disk,
        "processes": "\n".join(ps.splitlines()[:6]),
        "ports": "\n".join(ss.splitlines()[:12]),
    }

class Handler(BaseHTTPRequestHandler):
    def send_json(self, data, code=200):
        raw = json.dumps(data).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)

    def do_GET(self):
        if self.path == "/api/status":
            self.send_json(metrics())
        elif self.path == "/health":
            self.send_json({"status": "OK", "time": time.strftime("%Y-%m-%d %H:%M:%S")})
        elif self.path == "/" or self.path == "/index.html":
            try:
                raw = SITE.read_bytes()
                self.send_response(200)
                self.send_header("Content-Type", "text/html; charset=utf-8")
                self.send_header("Content-Length", str(len(raw)))
                self.end_headers()
                self.wfile.write(raw)
            except Exception:
                self.send_error(500, "index.html not found")
        else:
            self.send_error(404)

    def log_message(self, fmt, *args):
        return

if __name__ == "__main__":
    host, port = "127.0.0.1", 8080
    print(f"Linux System Monitor running at http://{host}:{port}")
    ThreadingHTTPServer((host, port), Handler).serve_forever()
