#!/usr/bin/env python3
import json
import logging
import os
import signal
import subprocess
import sys
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

BASE = Path(__file__).resolve().parent.parent
SITE = BASE / "src" / "index.html"
LOG_DIR = BASE / "src" / "logs"
LOG_DIR.mkdir(parents=True, exist_ok=True)
LOG_FILE = LOG_DIR / "server.log"

# Konfigurasi logging thread-safe ke satu file yang sama
logging.basicConfig(
    filename=LOG_FILE,
    level=logging.INFO,
    format="%(asctime)s - %(message)s",
    datefmt="%Y-%m-%d %H:%M:%S",
)

# fungsi untuk menjalankan command di sistem, jika command tidak tersedia maka akan menampilkan N/A
def run(cmd):
    try:
        return subprocess.check_output(cmd, text=True, stderr=subprocess.DEVNULL, timeout=3).strip()
    except Exception:
        return "N/A"

# mengambil data dari sistem, menggunakan command free, df, ps, ss, uptime (jika command tidak tersedia maka akan menampilkan N/A)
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
    # fungsi untuk mengirim data dalam format JSON
    def send_json(self, data, code=200):
        raw = json.dumps(data).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)

    # mengirim data lewat endpoint /api/status, /health, dan index.html (jika tidak ditemukan maka akan menampilkan error 500)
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

    # mencatat setiap request HTTP masuk ke file log yang sama
    def log_message(self, fmt, *args):
        logging.info("%s - %s", self.address_string(), fmt % args)

def handle_shutdown(signum, frame):
    sys.exit(0)

# menjalankan server HTTP di localhost pada port 8080
if __name__ == "__main__":
    signal.signal(signal.SIGINT, handle_shutdown)
    signal.signal(signal.SIGTERM, handle_shutdown)

    host, port = "127.0.0.1", 8080
    server = ThreadingHTTPServer((host, port), Handler)
    server.daemon_threads = True

    logging.info("server UP")
    print(f"Linux System Monitor running at http://{host}:{port}")

    try:
        server.serve_forever()
    finally:
        logging.info("server DOWN")
        server.server_close()
        logging.shutdown()