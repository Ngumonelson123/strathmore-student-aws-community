"""From Code to Cloud - workshop demo app.

A tiny, stateless web app designed to make Kubernetes behaviour *visible*:
  * every response says which pod and node served it  -> load balancing
  * version + colour are baked into the image          -> rolling updates
  * /load burns CPU on demand                          -> autoscaling (HPA)
  * /healthz and /readyz                               -> probes & self-healing
The browser page (templates/index.html + static/) turns those answers into a live
cluster map, so a whole room can watch pods appear, die, heal and roll out.
"""

import os
import socket
import threading
import time
from pathlib import Path

from flask import Flask, jsonify, render_template, request

APP_VERSION = os.getenv("APP_VERSION", "v1")
APP_COLOR = os.getenv("APP_COLOR", "#ff9900")
APP_MESSAGE = os.getenv("APP_MESSAGE", "Hello, AWS Student Community Day 2026!")
POD_NAME = os.getenv("POD_NAME", socket.gethostname())
NODE_NAME = os.getenv("NODE_NAME", "local-machine")
# Show the "stress test" button (set to "false" to hide it, e.g. on a public demo)
ENABLE_STRESS = os.getenv("ENABLE_STRESS", "true").lower() == "true"
STARTED_AT = time.time()

BASE_DIR = Path(__file__).resolve().parent
LOGO_CANDIDATES = ("logo.svg", "logo.png", "logo.webp", "logo.jpg")

app = Flask(__name__)

_lock = threading.Lock()
_requests_served = 0


def _count() -> int:
    global _requests_served
    with _lock:
        _requests_served += 1
        return _requests_served


def environment() -> dict:
    """Work out where we are running, from the node name, so the page can say it."""
    override = os.getenv("APP_ENV")
    if override:
        return {"key": "custom", "label": override}
    if NODE_NAME.endswith(".internal") or NODE_NAME.startswith("ip-"):
        return {"key": "eks", "label": "Amazon EKS · AWS Cloud"}
    if NODE_NAME == "local-machine":
        return {"key": "docker", "label": "Docker · single container"}
    return {"key": "kind", "label": "Kubernetes · kind on a laptop"}


def logo_file():
    """Return the logo filename in static/ if one has been added, else None."""
    for name in LOGO_CANDIDATES:
        if (BASE_DIR / "static" / name).is_file():
            return name
    return None


def info() -> dict:
    return {
        "message": APP_MESSAGE,
        "version": APP_VERSION,
        "color": APP_COLOR,
        "pod": POD_NAME,
        "node": NODE_NAME,
        "environment": environment(),
        "uptime_seconds": round(time.time() - STARTED_AT, 1),
        "requests_served_by_this_pod": _count(),
    }


@app.get("/")
def index():
    return render_template("index.html", logo=logo_file(), enable_stress=ENABLE_STRESS, **info())


@app.get("/api/info")
def api_info():
    resp = jsonify(info())
    resp.headers["Cache-Control"] = "no-store"
    return resp


@app.get("/healthz")
def healthz():
    """Liveness probe: is the process alive?"""
    return jsonify(status="ok")


@app.get("/readyz")
def readyz():
    """Readiness probe: should this pod receive traffic?"""
    return jsonify(status="ready")


@app.get("/load")
def load():
    """Burn CPU for ?ms=<milliseconds> (capped at 2000) to trigger the autoscaler."""
    ms = min(max(request.args.get("ms", default=200, type=int), 1), 2000)
    end = time.perf_counter() + ms / 1000
    x = 0
    while time.perf_counter() < end:
        x += 1
    return jsonify(pod=POD_NAME, node=NODE_NAME, version=APP_VERSION, burned_ms=ms, iterations=x)


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=int(os.getenv("PORT", "8081")))
