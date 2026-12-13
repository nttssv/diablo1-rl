#!/usr/bin/env python3
"""Tiny status server for the training dashboard (standard library only).

Serves index.html, /api/status (training logs of every model in the current
experiment plus the latest lines of the game shown on the virtual screen) and
/api/watch?model=NAME (choose which model plays on the virtual screen).
"""
import csv, glob, json, os, signal, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs

AI_DIR = "/root/devel/DevilutionX-AI/ai"
HERE = os.path.dirname(os.path.abspath(__file__))
MODELS_FILE = "/tmp/dashboard-models"    # one model per line: name|label|arch|embedding|game options
VIEWER_MODEL = "/tmp/viewer-model"       # model currently shown on the virtual screen
VIEWER_PID = "/tmp/viewer-pid"
KEEP = ["update", "frames", "FPS", "duration", "rreturn0_mean", "success_rate",
        "num_episodes", "num_frames_mean", "entropy_lvl0", "value_loss_lvl0",
        "policy_accuracy"]
# An imitation-learning log has other column names: show its validation results
# (the model playing on its own) in the same charts as a reinforcement-learning run.
GOAL_REWARD = 20.0
IL_ALIASES = {"rreturn0_mean": "validation_return", "success_rate": "validation_success_rate",
              "entropy_lvl0": "entropy", "policy_accuracy": "validation_policy_accuracy"}


def read(path):
    try:
        return open(path).read().strip()
    except OSError:
        return ""


def models():
    out = []
    for line in read(MODELS_FILE).splitlines():
        parts = line.split("|")
        if len(parts) >= 2:
            out.append({"name": parts[0], "label": parts[1],
                        "opts": parts[4] if len(parts) > 4 else ""})
    return out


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
                il = "validation_success_rate" in d
                for k in KEEP:
                    try:
                        row[k] = float(d[IL_ALIASES.get(k, k) if il else k])
                    except (KeyError, ValueError):
                        row[k] = None
                rows.append(row)
    except OSError:
        pass
    return rows


def imitation_rows(model):
    """Rows for an imitation-learning run, read from its text log (the upstream code
    writes that run's log.csv without a header and without flushing it).

    U 7 | F 016524 | FPS 0145 | D 109 | H 2.029 | pL .. | vL .. | pA 0.397 | vA .. | ...
    Validation: D 3 | pA 0.372 | vA -0.048 | R 0.000 | S 0.000 | bS 0.000
    """
    def fields(line):
        out = {}
        for part in line.split("|"):
            kv = part.split()
            if len(kv) == 2:
                try:
                    out[kv[0]] = float(kv[1])
                except ValueError:
                    pass
        return out

    rows = []
    try:
        with open(f"/logs/train-{model}.log", errors="replace") as f:
            for line in f:
                if line.startswith("U "):
                    d = fields(line[2:].replace(" | F", "| F", 1))
                    row = dict.fromkeys(KEEP)
                    row.update(frames=d.get("F"), FPS=d.get("FPS"), duration=d.get("D"),
                               entropy_lvl0=d.get("H"))
                    try:
                        row["update"] = float(line.split("|")[0].split()[1])
                    except (IndexError, ValueError):
                        pass
                    rows.append(row)
                elif line.startswith("Validation:") and rows:
                    d = fields(line.split(":", 1)[1])
                    rows[-1].update(rreturn0_mean=d.get("R"), success_rate=d.get("S"),
                                    policy_accuracy=d.get("pA"))
    except OSError:
        pass
    return rows


def eval_results(model, n=5):
    """Last evaluation results from the training log: (reward, success rate)."""
    out = []
    try:
        with open(f"/logs/train-{model}.log", errors="replace") as f:
            for line in f:
                if line.startswith(("Evaluation:", "Validation:")):
                    try:
                        r = float(line.split("| R")[1].split("|")[0])
                        s = float(line.split("| S")[1].split("|")[0])
                        out.append({"reward": r, "success": s})
                    except (IndexError, ValueError):
                        pass
    except OSError:
        pass
    return out[-n:]


def viewer_events(n=14):
    pid = read(VIEWER_PID)
    logs = glob.glob(f"/tmp/diablo-run-0-{pid}-*/env.log") if pid else []
    if not logs:
        return []
    path = max(logs, key=os.path.getmtime)
    try:
        with open(path, "rb") as f:
            f.seek(0, 2)
            size = f.tell()
            f.seek(max(0, size - 6000))
            return f.read().decode("utf-8", "replace").splitlines()[-n:]
    except OSError:
        return []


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
        url = urlparse(self.path)
        if url.path == "/api/status":
            ms = models()
            for m in ms:
                m["rows"] = training_rows(m["name"]) or imitation_rows(m["name"])
                m["evals"] = eval_results(m["name"])
                m["checkpoint_time"] = checkpoint_time(m["name"])
                # The FindRandomGoal task never reports "success"; its only reward is
                # +20 for reaching the goal, so the success rate is the mean reward / 20.
                if "FindRandomGoal" in m.pop("opts"):
                    for r in m["rows"]:
                        if r.get("rreturn0_mean") is not None:
                            r["success_rate"] = r["rreturn0_mean"] / GOAL_REWARD
                    for e in m["evals"]:
                        e["success"] = e["reward"] / GOAL_REWARD
            body = json.dumps({"now": time.time(), "models": ms,
                               "viewer_model": read(VIEWER_MODEL),
                               "events": viewer_events()}).encode()
            self.send(200, body, "application/json")
        elif url.path == "/api/watch":
            name = parse_qs(url.query).get("model", [""])[0]
            if name not in [m["name"] for m in models()]:
                self.send(400, b"unknown model", "text/plain")
                return
            with open(VIEWER_MODEL, "w") as f:
                f.write(name)
            try:        # stop the current on-screen game; watch-ai.sh starts the new one
                os.killpg(int(read(VIEWER_PID)), signal.SIGKILL)
            except (ValueError, OSError):
                pass
            self.send(200, b"ok", "text/plain")
        elif url.path in ("/", "/index.html"):
            with open(os.path.join(HERE, "index.html"), "rb") as f:
                self.send(200, f.read(), "text/html; charset=utf-8")
        else:
            self.send(404, b"not found", "text/plain")


if __name__ == "__main__":
    ThreadingHTTPServer(("0.0.0.0", 6006), Handler).serve_forever()
