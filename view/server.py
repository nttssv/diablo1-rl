#!/usr/bin/env python3
"""Tiny status server for the training dashboard (standard library only).

Serves index.html and /api/status, which reports the training log of one model
and the latest lines from the game instance shown on the virtual screen.
"""
import csv, glob, json, os, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

AI_DIR = "/root/devel/DevilutionX-AI/ai"
HERE = os.path.dirname(os.path.abspath(__file__))
MODEL_FILE = "/tmp/dashboard-model"      # name of the model being trained
KEEP = ["update", "frames", "FPS", "duration", "rreturn0_mean", "success_rate",
        "num_episodes", "num_frames_mean", "entropy_lvl0", "value_loss_lvl0"]


def model_name():
    try:
        return open(MODEL_FILE).read().strip()
    except OSError:
        return ""


def training_rows(model):
    path = f"{AI_DIR}/models/active/{model}/log.csv"
    rows = []
    try:
        with open(path, newline="") as f:
            header = None
            for rec in csv.reader(f):
                if not rec:
                    continue
                if rec[0] == "update":      # header is repeated on every restart
                    header = rec
                    continue
                if header is None or len(rec) != len(header):
                    continue
                d = dict(zip(header, rec))
                row = {}
                for k in KEEP:
                    try:
                        row[k] = float(d[k])
                    except (KeyError, ValueError):
                        row[k] = None
                rows.append(row)
    except OSError:
        pass
    return rows


def viewer_events(n=14):
    try:
        pid = open("/tmp/viewer-pid").read().strip()
    except OSError:
        return [], None
    logs = glob.glob(f"/tmp/diablo-run-0-{pid}-*/env.log")
    if not logs:
        return [], None
    path = max(logs, key=os.path.getmtime)
    try:
        with open(path, "rb") as f:
            f.seek(0, 2)
            size = f.tell()
            f.seek(max(0, size - 6000))
            lines = f.read().decode("utf-8", "replace").splitlines()
    except OSError:
        return [], None
    return lines[-n:], os.path.getmtime(path)


def checkpoint_time(model):
    try:
        return os.path.getmtime(f"{AI_DIR}/models/active/{model}/status.pt")
    except OSError:
        return None


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def send(self, code, body, ctype):
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if self.path.startswith("/api/status"):
            model = model_name()
            events, ev_time = viewer_events()
            body = json.dumps({
                "model": model,
                "now": time.time(),
                "rows": training_rows(model),
                "checkpoint_time": checkpoint_time(model),
                "events": events,
                "events_time": ev_time,
            }).encode()
            self.send(200, body, "application/json")
        elif self.path in ("/", "/index.html"):
            with open(os.path.join(HERE, "index.html"), "rb") as f:
                self.send(200, f.read(), "text/html; charset=utf-8")
        else:
            self.send(404, b"not found", "text/plain")


if __name__ == "__main__":
    ThreadingHTTPServer(("0.0.0.0", 6006), Handler).serve_forever()
