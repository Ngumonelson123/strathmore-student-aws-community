// From Code to Cloud - live cluster view.
// The browser has no access to the Kubernetes API. It *infers* the cluster purely from
// the answers it gets: every response names the pod + node that served it. Pods that
// stop answering fade out, new ones pop in. That's how we "see" scaling and healing.
(() => {
  const POLL_MS = 700;          // how often we ask "who are you?"
  // A pod that hasn't answered for a while is shown as gone. With N pods, each poll only
  // reaches one of them, so the timeout grows with N to avoid false "deaths":
  // 2 pods -> 8 s, 5 pods -> ~18 s  (chance of a false alarm < 0.5%).
  let STALE_MS = 8000;
  const forgetMs = () => STALE_MS + 12000;  // ...then removed from the map
  const HISTORY = 40;

  const $ = (id) => document.getElementById(id);
  const pods = new Map();       // podName -> {node, version, color, lastSeen, firstSeen, hits}
  const history = [];           // last N pod names that answered
  const latencies = [];
  let sent = 0, failed = 0, lastPod = null, started = Date.now();
  const versionsSeen = new Map([[window.INITIAL.version, window.INITIAL.color]]);  // in order of first sighting
  let rolloutFrom = null;  // set while two versions are live

  const short = (name) => name.split("-").slice(-1)[0].slice(0, 5);
  const shortNode = (n) => n.replace(".ec2.internal", "").replace("codetocloud-", "");
  const esc = (s) => String(s).replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));

  function toast(html, color, big = false) {
    const el = document.createElement("div");
    el.className = "toast" + (big ? " big" : "");
    if (color) el.style.setProperty("--tc", color);
    el.innerHTML = html;
    $("toasts").prepend(el);
    setTimeout(() => el.remove(), big ? 6000 : 3500);
    while ($("toasts").children.length > 4) $("toasts").lastChild.remove();
  }

  function setNum(id, value) {
    const el = $(id);
    if (el.textContent !== String(value)) {
      el.textContent = value;
      el.classList.remove("bump"); void el.offsetWidth; el.classList.add("bump");
    }
  }

  function fly() {
    const p = $("packet");
    p.classList.remove("go"); void p.offsetWidth; p.classList.add("go");
  }

  // ------------------------------------------------------------------ poll ---
  async function tick() {
    const t0 = performance.now();
    sent++;
    try {
      const r = await fetch("/api/info", { cache: "no-store" });
      if (!r.ok) throw new Error(r.status);
      const d = await r.json();
      const ms = Math.round(performance.now() - t0);
      latencies.push(ms); if (latencies.length > 20) latencies.shift();
      fly();
      onAnswer(d, ms);
    } catch (e) {
      // Ignore the first few seconds (page load); after that every failure is real downtime.
      if (Date.now() - started > 3000) { failed++; logRow(null, Math.round(performance.now() - t0)); }
    }
    render();
  }

  function onAnswer(d, ms) {
    const now = Date.now();
    const known = pods.get(d.pod);
    if (!known && pods.size > 0) toast(`🟢 New pod joined: <code>${esc(short(d.pod))}</code> on <code>${esc(shortNode(d.node))}</code>`, d.color);
    pods.set(d.pod, {
      node: d.node, version: d.version, color: d.color,
      lastSeen: now, firstSeen: known ? known.firstSeen : now, hits: (known ? known.hits : 0) + 1,
    });
    history.push(d.pod); if (history.length > HISTORY) history.shift();
    lastPod = d.pod;

    if (!versionsSeen.has(d.version)) {
      // A version we've never seen: a rollout (or rollback) has started.
      rolloutFrom = [...versionsSeen.keys()].pop();
      versionsSeen.delete(d.version); versionsSeen.set(d.version, d.color);
      toast(`🚀 Rolling out <b>${esc(d.version)}</b>…`, d.color, true);
    } else if (d.version !== [...versionsSeen.keys()].pop() && !rolloutFrom) {
      // An older version came back (e.g. rollout undo): treat it as the newest again.
      rolloutFrom = [...versionsSeen.keys()].pop();
      versionsSeen.delete(d.version); versionsSeen.set(d.version, d.color);
      toast(`⏪ Rolling back to <b>${esc(d.version)}</b>…`, d.color, true);
    }
    const newest = [...versionsSeen.entries()].pop();
    document.body.style.setProperty("--accent", newest[1]);
    $("message").textContent = d.message;
    $("version").textContent = d.version;
    $("version").style.background = d.color;   // colour of the pod that answered, not the newest version
    $("pod").textContent = d.pod;
    $("node").textContent = d.node;
    if (d.environment) {
      $("envLabel").textContent = d.environment.label;
      $("env").className = "env env-" + d.environment.key;
      $("lbLabel").textContent = d.environment.key === "eks" ? "AWS Network LB" : d.environment.key === "kind" ? "K8s Service" : "Docker port";
    }
    logRow(d, ms);
  }

  // ---------------------------------------------------------------- render ---
  function render() {
    const now = Date.now();
    const answering = [...pods.values()].filter((p) => now - p.lastSeen <= STALE_MS).length;
    STALE_MS = Math.max(8000, answering * POLL_MS * 5);
    for (const [name, p] of pods) {
      if (now - p.lastSeen > forgetMs()) pods.delete(name);
      else if (now - p.lastSeen > STALE_MS && !p.announcedGone) {
        p.announcedGone = true;
        toast(`💀 Pod stopped answering: <code>${esc(short(name))}</code>`, "#ff5c5c");
      } else if (now - p.lastSeen <= STALE_MS) p.announcedGone = false;
    }
    const live = [...pods.values()].filter((p) => now - p.lastSeen <= STALE_MS);
    if (rolloutFrom && live.length && live.every((p) => p.version !== rolloutFrom)) {
      const v = [...versionsSeen.entries()].pop();
      toast(`✅ Rollout complete: every pod is on <b>${esc(v[0])}</b>`, v[1], true);
      rolloutFrom = null;
    }
    setNum("sPods", live.length);
    setNum("sNodes", new Set(live.map((p) => p.node)).size);
    setNum("sReq", sent);
    setNum("sErr", failed);
    $("errBox").className = "stat " + (failed ? "bad" : "ok");
    $("sLat").textContent = latencies.length ? Math.round(latencies.reduce((a, b) => a + b, 0) / latencies.length) + " ms" : "–";

    renderMap(now);
    renderBars();
  }

  function renderMap(now) {
    const byNode = new Map();
    for (const [name, p] of pods) {
      if (!byNode.has(p.node)) byNode.set(p.node, []);
      byNode.get(p.node).push([name, p]);
    }
    const box = $("nodes");
    if (!byNode.size) return;
    const html = [...byNode.entries()].sort().map(([node, list]) => `
      <div class="node">
        <div class="node-head">🖥️ <span>node</span> <code title="${esc(node)}">${esc(shortNode(node))}</code></div>
        <div class="pods">${list.sort((a, b) => a[1].firstSeen - b[1].firstSeen).map(([name, p]) => `
          <div class="pod ${now - p.firstSeen < POLL_MS ? "new" : ""} ${now - p.lastSeen > STALE_MS ? "stale" : ""} ${name === lastPod ? "hit me" : ""}"
               style="--pc:${esc(p.color)}" title="${esc(name)} · ${esc(p.version)} · ${p.hits} answers">
            <span class="pv">${esc(p.version)}</span><span class="pn">${esc(short(name))}</span>
          </div>`).join("")}
        </div>
      </div>`).join("");
    box.innerHTML = html;

    const versions = new Map();
    for (const p of pods.values()) if (now - p.lastSeen <= STALE_MS) versions.set(p.version, p.color);
    $("legend").innerHTML = [...versions].map(([v, c]) => `<span><i style="background:${esc(c)}"></i>${esc(v)}</span>`).join("")
      + `<span><i style="background:#555"></i>stopped answering</span>`;
  }

  function renderBars() {
    const counts = new Map();
    history.forEach((n) => counts.set(n, (counts.get(n) || 0) + 1));
    $("bars").innerHTML = [...counts.entries()].sort((a, b) => b[1] - a[1]).map(([name, c]) => {
      const p = pods.get(name) || { color: "#888", version: "?" };
      return `<div class="bar-row"><span>${esc(p.version)} · ${esc(short(name))}</span>
        <div class="bar-track"><div class="bar-fill" style="width:${(100 * c) / history.length}%;background:${esc(p.color)}"></div></div>
        <span>${c}</span></div>`;
    }).join("");
  }

  function logRow(d, ms) {
    const li = document.createElement("li");
    const t = new Date().toLocaleTimeString([], { hour12: false });
    if (d) {
      li.innerHTML = `<span class="t">${t}</span><span>${esc(short(d.pod))} @ ${esc(shortNode(d.node))}</span>
        <span class="v" style="color:${esc(d.color)}">${esc(d.version)}</span><span class="ms">${ms} ms</span>`;
    } else {
      li.className = "err";
      li.innerHTML = `<span class="t">${t}</span><span>request failed</span><span class="v">✕</span><span class="ms">${ms} ms</span>`;
    }
    $("log").prepend(li);
    while ($("log").children.length > 10) $("log").lastChild.remove();
  }

  // ---------------------------------------------------------------- stress ---
  const btn = $("stressBtn");
  if (btn) {
    const DURATION = 20000, WORKERS = 2;   // per phone; a full room still triggers autoscaling
    let until = 0;
    async function worker() {
      while (Date.now() < until) {
        try { await fetch("/load?ms=150", { cache: "no-store" }); } catch (e) { await new Promise((r) => setTimeout(r, 300)); }
      }
    }
    function progress() {
      const left = until - Date.now();
      if (left <= 0) {
        btn.classList.remove("running"); $("stressText").textContent = "Start stress test"; $("stressProgress").style.width = "0";
        return;
      }
      $("stressProgress").style.width = (100 * (1 - left / DURATION)) + "%";
      $("stressText").textContent = `Stressing… ${Math.ceil(left / 1000)}s (tap to stop)`;
      requestAnimationFrame(progress);
    }
    btn.addEventListener("click", () => {
      if (Date.now() < until) { until = 0; return; }      // second tap = stop
      until = Date.now() + DURATION;
      btn.classList.add("running");
      for (let i = 0; i < WORKERS; i++) worker();
      progress();
      toast("🔥 Your phone is now sending load. Watch the map for new pods!", "#ff5f3c");
    });
  }

  tick();
  setInterval(tick, POLL_MS);
})();
