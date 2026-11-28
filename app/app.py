"""From Code to Cloud - workshop demo app.

A tiny, stateless web app designed to make Kubernetes behaviour *visible*:
  * every response says which pod and node served it  -> load balancing
  * version + colour are baked into the image          -> rolling updates
  * /load burns CPU on demand                          -> autoscaling (HPA)
  * /healthz and /readyz                               -> probes & self-healing
"""

import os
import socket
import threading
import time

from flask import Flask, jsonify, render_template_string, request

APP_VERSION = os.getenv("APP_VERSION", "v1")
APP_COLOR = os.getenv("APP_COLOR", "#ff9900")
APP_MESSAGE = os.getenv("APP_MESSAGE", "Hello, AWS Student Community Day!")
POD_NAME = os.getenv("POD_NAME", socket.gethostname())
NODE_NAME = os.getenv("NODE_NAME", "local-machine")
STARTED_AT = time.time()

app = Flask(__name__)

_lock = threading.Lock()
_requests_served = 0


def _count() -> int:
    global _requests_served
    with _lock:
        _requests_served += 1
        return _requests_served


def info() -> dict:
    return {
        "message": APP_MESSAGE,
        "version": APP_VERSION,
        "color": APP_COLOR,
        "pod": POD_NAME,
        "node": NODE_NAME,
        "uptime_seconds": round(time.time() - STARTED_AT, 1),
        "requests_served_by_this_pod": _count(),
    }


PAGE = """<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>From Code to Cloud</title>
<style>
  :root { --accent: {{ color }}; }
  * { box-sizing: border-box; }
  body { margin:0; font-family: system-ui, -apple-system, Segoe UI, Roboto, sans-serif;
         background:#0f1720; color:#e8edf2; min-height:100vh; display:grid; place-items:center; }
  main { width:min(760px, 92vw); }
  .card { background:#17212b; border-top:8px solid var(--accent); border-radius:14px; padding:28px 32px; }
  h1 { margin:0 0 4px; font-size:1.7rem; }
  .sub { color:#9fb0c0; margin:0 0 22px; }
  .grid { display:grid; grid-template-columns: repeat(auto-fit, minmax(160px,1fr)); gap:12px; }
  .tile { background:#0f1720; border-radius:10px; padding:12px 14px; }
  .tile b { display:block; font-size:.72rem; letter-spacing:.06em; text-transform:uppercase; color:#9fb0c0; }
  .tile span { font-family: ui-monospace, Menlo, Consolas, monospace; font-size:1rem; word-break:break-all; }
  .ver { color: var(--accent); font-weight:700; }
  h2 { font-size:1rem; margin:26px 0 8px; color:#9fb0c0; font-weight:600; }
  #pods { display:flex; flex-direction:column; gap:6px; }
  .row { display:grid; grid-template-columns: 1fr 3fr 48px; gap:10px; align-items:center;
         font-family: ui-monospace, Menlo, Consolas, monospace; font-size:.85rem; }
  .bar { height:12px; border-radius:6px; background: var(--accent); }
  footer { color:#6b7d8f; font-size:.8rem; margin-top:14px; text-align:center; }
</style></head>
<body><main>
  <div class="card">
    <h1>{{ message }}</h1>
    <p class="sub">From Code to Cloud: Building, Deploying and Scaling Modern Applications</p>
    <div class="grid">
      <div class="tile"><b>Version</b><span class="ver" id="ver">{{ version }}</span></div>
      <div class="tile"><b>Served by pod</b><span id="pod">{{ pod }}</span></div>
      <div class="tile"><b>Running on node</b><span id="node">{{ node }}</span></div>
      <div class="tile"><b>Pod uptime</b><span id="up">-</span></div>
    </div>
    <h2>Which pods answered the last <span id="n">0</span> requests?</h2>
    <div id="pods"></div>
  </div>
  <footer>AWS Student Community Day &middot; Strathmore University &middot; refreshes every second</footer>
</main>
<script>
  const seen = []; const MAX = 30;
  async function tick() {
    try {
      const r = await fetch('/api/info', {cache: 'no-store'});
      const d = await r.json();
      document.getElementById('ver').textContent = d.version;
      document.getElementById('pod').textContent = d.pod;
      document.getElementById('node').textContent = d.node;
      document.getElementById('up').textContent = d.uptime_seconds + 's';
      document.documentElement.style.setProperty('--accent', d.color);
      seen.push(d.pod + ' (' + d.version + ')'); if (seen.length > MAX) seen.shift();
      const counts = {}; seen.forEach(p => counts[p] = (counts[p] || 0) + 1);
      document.getElementById('n').textContent = seen.length;
      document.getElementById('pods').innerHTML = Object.entries(counts)
        .sort((a, b) => b[1] - a[1])
        .map(([p, c]) => `<div class="row"><span>${p.split('-').slice(-2).join('-')}</span>` +
             `<div class="bar" style="width:${100 * c / seen.length}%"></div><span>${c}</span></div>`)
        .join('');
    } catch (e) { /* pod restarting or rolling out - keep polling */ }
  }
  tick(); setInterval(tick, 1000);
</script>
</body></html>"""


@app.get("/")
def index():
    return render_template_string(PAGE, **info())


@app.get("/api/info")
def api_info():
    return jsonify(info())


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
    return jsonify(pod=POD_NAME, burned_ms=ms, iterations=x)


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=int(os.getenv("PORT", "8080")))
