// Runs in the browser game's page before the engine (CI copies it next to index.html as boot.js). Its partner in the game is
// godot/scripts/web.gd. It keeps the canvas to a pixel budget, shows a picture and an honest progress line while the game
// loads, downloads the maps and the late packs, comes back lighter after a crash, and tells the page around it how it's going.
(function () {
  var V = "dev"; // CI writes the build's commit here: every big file is asked for by version, so browsers can keep it for good
  var ua = navigator.userAgent, phone = /iPhone|iPad|iPod|Android/.test(ua) || navigator.maxTouchPoints > 1 && /Mac/.test(navigator.platform);
  var store = {
    get: function (s, k) { try { return window[s].getItem(k); } catch (e) { return null; } },
    set: function (s, k, v) { try { v === null ? window[s].removeItem(k) : window[s].setItem(k, v); } catch (e) {} }
  };
  var lite = store.get("localStorage", "vvLite") === "1";
  var play = /[?&]play=1/.test(location.search); // straight into the street, for the landing page's frame

  // --- canvas size ---
  // Every full-window buffer (the canvas and its copies, depth, the 3D view) grows with the screen's pixels: 14.7 million
  // on a 5K iMac. The canvas gets a budget instead, whatever the screen: 2560x1440, or 1600x900 after a crash.
  var PIXELS = lite ? 1600 * 900 : 2560 * 1440;
  var PHONE_RATIO = 1; // phones draw one canvas pixel per CSS pixel
  var own = Object.getOwnPropertyDescriptor(window, "devicePixelRatio"), fixed = window.devicePixelRatio || 1;
  function real() { return own && own.get ? own.get.call(window) || 1 : fixed; }
  function ratio() {
    var css = Math.max(1, window.innerWidth * window.innerHeight);
    return Math.min(real(), phone ? PHONE_RATIO : 9, Math.sqrt(PIXELS / css));
  }
  try { Object.defineProperty(window, "devicePixelRatio", { configurable: true, get: ratio }); } catch (e) {}

  // --- telling the page around us ---
  function tell(msg) { if (window.parent !== window) try { window.parent.postMessage(msg, location.origin); } catch (e) {} }

  // --- timings ---
  // vv.stages: [name, ms since the page opened, graphics memory in MB]. vv.gap: the longest the page has been stuck, and where.
  var vv = window.vv = { version: V, lite: lite, phone: phone, play: play, awake: !play, ratio: ratio, real: real, stages: [], gap: { ms: 0, stage: "open" }, lost: null };
  var last = performance.now(), stage = "open";
  function stuck() { var g = performance.now() - last; if (g > vv.gap.ms) vv.gap = { ms: Math.round(g), stage: stage }; }
  // How far along each stage is on the progress line, and what the line says while the next one runs.
  var STAGES = { "engine up": [0.72, "Reading the map"], "map read": [0.76, "Building the streets"], "streets built": [0.88, "Warming up the graphics"], "warm": [0.98, "Ready"] };
  window.vvStage = function (name, mb) {
    if (!document.hidden) stuck();
    var t = Math.round(performance.now()); stage = name; vv.stages.push([name, t, mb || 0]);
    held.splice(0).forEach(function (f) { f(); }); Object.keys(maps).forEach(function (a) { maps[a].whole(); }); // the engine is in: the line is free
    console.log("[vv] " + name + " " + t + " ms" + (mb ? " gpu " + mb + " MB" : ""));
    if (STAGES[name]) progress(STAGES[name][0], STAGES[name][1]);
    if (/^(intro|title|play)$/.test(name) && cover) { cover.remove(); cover = null; progress(1); tell({ vv: "ready" }); sleepy(); }
  };
  window.vvSay = function (text) { progress(shown, text); };
  (function beat() { if (!document.hidden) stuck(); last = performance.now(); watch(); requestAnimationFrame(beat); })();

  // --- the picture while it loads ---
  var css = document.createElement("style");
  css.textContent = "html{background:#0b0d12 url(/img/web-joshua.jpg) center/cover}html,body{overflow:hidden}body{background:none!important}#status{display:none!important}" +
    "#vvCover{position:fixed;inset:0;z-index:5;background:linear-gradient(#0b0d1200 55%,#0b0d12e6),#0b0d12 url(/img/web-joshua.jpg) center/cover;color:#fff;font:600 15px -apple-system,system-ui,sans-serif}" +
    "#vvCover p{position:absolute;left:0;right:0;bottom:22px;margin:0;text-align:center}#vvCover i{position:absolute;left:0;bottom:0;height:4px;background:#e0352b;width:0;transition:width .3s}" +
    "#vvWake{position:fixed;inset:0;z-index:4;cursor:pointer;touch-action:pan-y}#vvWake b{position:absolute;left:50%;bottom:28px;transform:translateX(-50%);padding:12px 22px;border-radius:999px;background:#0b0d12cc;color:#fff;font:600 15px -apple-system,system-ui,sans-serif;white-space:nowrap}";
  document.documentElement.appendChild(css);
  var cover = document.createElement("div"); cover.id = "vvCover"; cover.innerHTML = "<p>Downloading the game</p><i></i>"; document.documentElement.appendChild(cover);
  var shown = 0;
  function progress(v, text) {
    if (v > shown) { shown = v; tell({ vv: "progress", value: Math.round(v * 1000) / 1000 }); }
    if (!cover) return;
    cover.lastChild.style.width = (shown * 100).toFixed(1) + "%"; if (text) cover.firstChild.textContent = text;
  }
  // The engine's own page reports the download on its (hidden) progress bar and failures in its notice.
  function watch() {
    if (!cover || vv.lost || stage !== "open") return;
    var bar = document.getElementById("status-progress"), note = document.getElementById("status-notice");
    if (bar && bar.max > 1 && bar.value) progress(0.68 * bar.value / bar.max, bar.value >= bar.max ? "Starting the engine" : "Downloading the game  " + Math.round(100 * bar.value / bar.max) + "%");
    if (note && note.textContent.trim()) { vv.lost = { stage: "download" }; tell({ vv: "error", why: "network" }); card("The game could not load", "Check your connection and try again.", note.textContent.trim().slice(0, 200)); }
  }

  // --- downloads ---
  // The engine and its data start downloading here, before the engine's own script has even arrived; its fetch then gets these.
  var fetched = {}, plain = window.fetch;
  function early(name) { fetched[name] = plain(name + "?v=" + V, { credentials: "same-origin" }); fetched[name].catch(function () {}); }
  window.fetch = function (what, opts) {
    var m = String(what && what.url || what).match(/(?:^|\/)(index\.(?:wasm|pck))(?:\?.*)?$/);
    if (!m) return plain(what, opts);
    var p = fetched[m[1]]; delete fetched[m[1]];
    return p ? p.then(function (r) { return r.ok ? r : plain(m[1] + "?v=" + V, opts); }, function () { return plain(m[1] + "?v=" + V, opts); }) : plain(m[1] + "?v=" + V, opts);
  };
  // Gets a file for good: again after 1, 2, 4... up to 15 seconds, saying so on the way.
  var trouble = false;
  function get(url, how, then, tries) {
    tries = tries || 0;
    plain(url + "?v=" + V, tries ? { cache: "reload" } : undefined).then(function (r) { if (!r.ok) throw new Error(r.status); return r[how](); }).then(then).catch(function (e) {
      console.log("[vv] " + url + " failed (" + e.message + "), try " + (tries + 1)); trouble = true;
      if (tries === 2) tell({ vv: "error", why: "network" });
      if (tries >= 1 && cover) progress(shown, "Can't reach the server. Trying again.");
      setTimeout(function () { get(url, how, then, tries + 1); }, Math.min(15000, 1000 * Math.pow(2, tries)));
    });
  }

  // The town maps: downloaded and read here, off the engine's hands, and given to it as the streets round a spot (cut) and
  // then the whole thing in pieces (piece). Reading 7 MB of text inside the engine froze it for seconds. Downtown has a
  // small start file too (tools/web_maps.gd): a new game waits for that one only, and the whole map comes after the engine.
  var maps = {}, areas = "";
  function load(area) {
    if (maps[area]) return maps[area];
    var m = maps[area] = { data: null, near: null, text: "", pieces: null, asked: false };
    m.whole = function () { if (m.asked) return; m.asked = true; get("maps/" + area + ".json", "text", function (t) { m.data = JSON.parse(t); m.text = t; }); };
    if (area === "downtown") get("maps/downtown.start.json", "text", function (t) { m.near = JSON.parse(t); }); else m.whole();
    return m;
  }
  function round(data, x, z, r) {
    var out = { part: true, reach: r };
    Object.keys(data).forEach(function (k) {
      var v = data[k]; if (!Array.isArray(v) || k === "origin") { out[k] = v; return; }
      out[k] = v.filter(function (it) {
        var ring = it.p || (Array.isArray(it[0]) ? it : [it]), x0 = 1e9, z0 = 1e9, x1 = -1e9, z1 = -1e9;
        for (var i = 0; i < ring.length; i++) { var q = ring[i]; if (q[0] < x0) x0 = q[0]; if (q[0] > x1) x1 = q[0]; if (q[1] < z0) z0 = q[1]; if (q[1] > z1) z1 = q[1]; }
        return x0 < x + r && x1 > x - r && z0 < z + r && z1 > z - r;
      });
    });
    return JSON.stringify(out);
  }
  function points(it) { return it.p ? it.p.length : Array.isArray(it[0]) ? it.length : 1; }
  window.vvMaps = {
    areas: function () { return areas; },
    cut: function (area, x, z, r, room, small) {
      if (maps[area] && maps[area].pieces) delete maps[area]; // half handed over when the game left town: start again
      var m = load(area), n = m.near, most = m.data ? 4000 : n ? n.reach - Math.max(Math.abs(x - n.x), Math.abs(z - n.z)) : 0;
      if (!m.data && !(n && most >= r)) { if (n || m.asked) m.whole(); return ""; } // he stands somewhere else: the whole map, then
      store.set("localStorage", "vvArea", area);
      if (m.text && m.text.length <= small) { var all = m.text; delete maps[area]; return all; }
      m.text = "";
      // As far as `room` characters go, and at least r metres: thin suburbs get a longer view than downtown for the same work.
      for (var from = m.data || n, best = round(from, x, z, r); r * 1.1 <= most; r *= 1.1) { var more = round(from, x, z, r * 1.1); if (more.length > room) break; best = more; }
      return best;
    },
    piece: function (area, i) {
      var m = load(area); m.whole(); if (!m.data) return "";
      if (!m.pieces) {
        m.pieces = []; var one = {}, n = 0;
        Object.keys(m.data).forEach(function (k) {
          var v = m.data[k]; if (!Array.isArray(v) || k === "origin") { one[k] = v; return; }
          one[k] = [];
          v.forEach(function (it) { if (n > 9000) { m.pieces.push(one); one = {}; one[k] = []; n = 0; } one[k].push(it); n += points(it); });
        });
        m.pieces.push(one); m.data = {};
      }
      if (i >= m.pieces.length) { delete maps[area]; return "{}"; }
      var s = JSON.stringify(m.pieces[i]); m.pieces[i] = null; return s;
    }
  };

  // The late packs (other heroes, walkers, cars, art, music): one after another, straight into the engine's files once it's up.
  // The title shows the art, so that one comes along with the first download when there is a title.
  var packs = {}, going = false, queue = ["street", "heroes", "art", "music"], held = [];
  function pack(name, done) {
    get(name + ".pck", "arrayBuffer", function put(b) {
      if (stage === "open") { held.push(function () { put(b); }); return; }
      engine.copyToFS("/" + name + ".pck", b); packs[name] = true; trouble = false; if (done) done();
    });
  }
  function next() { if (queue.length) pack(queue.shift(), next); }
  window.vvPacks = {
    start: function () { if (!going) { going = true; next(); } },
    first: function (name) { var i = queue.indexOf(name); if (i > 0) queue.unshift(queue.splice(i, 1)[0]); },
    in: function (name) { return !!packs[name]; },
    bad: function (name) { packs[name] = false; trouble = true; setTimeout(function () { pack(name); }, 3000); },
    trouble: function () { var t = trouble; trouble = false; return t; }
  };

  // --- when it goes wrong ---
  function card(title, text, note) {
    if (cover) { cover.remove(); cover = null; } css.remove();
    document.body.innerHTML = '<div style="font:17px -apple-system,sans-serif;color:#eee;background:#0b0d12;position:fixed;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:16px;padding:24px;text-align:center"><b style="font-size:22px"></b><span></span><a href="' + location.pathname + location.search + '" style="background:#e0352b;color:#fff;padding:14px 28px;border-radius:999px;text-decoration:none">Try again</a><a href="/play" target="_top" style="color:#9aa3ad">Play the lighter version</a><small style="color:#6d7681"></small></div>';
    document.querySelector("b").textContent = title; document.querySelector("span").textContent = text; document.querySelector("small").textContent = note || "";
  }
  // Safari can drop the page and load it again when memory runs out. The flag is still up only if the page never said goodbye.
  var LIVE = "vvLive";
  if (store.get("sessionStorage", LIVE) === "1") {
    store.set("sessionStorage", LIVE, null); store.set("localStorage", "vvLite", "1");
    window.stop(); document.documentElement.innerHTML = '<body style="margin:0"></body>'; vv.lost = { stage: "reload" }; cover = null; tell({ vv: "error", why: "memory" });
    card("Your browser ran out of memory", "It closed the game and loaded the page again. Try again starts with lighter graphics. Closing other tabs can help.");
    return;
  }
  store.set("sessionStorage", LIVE, "1");
  window.addEventListener("pagehide", function () { store.set("sessionStorage", LIVE, null); });
  document.addEventListener("visibilitychange", function () { store.set("sessionStorage", LIVE, document.hidden ? null : "1"); });

  // A lost WebGL context has two causes: not enough graphics memory, or the browser giving up on a graphics card that was
  // busy too long (Safari waits 15 seconds). The small print says how long it was stuck, so a screenshot tells them apart.
  window.addEventListener("webglcontextlost", function (ev) {
    if (vv.lost) return;
    ev.stopImmediatePropagation(); ev.preventDefault(); stuck();
    window.requestAnimationFrame = function () { return 0; }; // stop the engine: drawing with no graphics jams the page, and Try again with it
    var c = ev.target, mb = 0; vv.stages.forEach(function (s) { mb = s[2] || mb; });
    vv.lost = { at: Math.round(performance.now()), stage: stage, gap: vv.gap, canvas: [c.width, c.height], mb: mb };
    store.set("localStorage", "vvLite", "1"); store.set("sessionStorage", LIVE, null); tell({ vv: "error", why: "memory" });
    console.log("[vv] lost " + JSON.stringify(vv.lost));
    card("Your browser stopped the graphics", lite ? "The full game needs more than this browser gave it. The lighter version runs anywhere." : "Try again starts the game with lighter graphics.",
      "Stopped at " + stage + " after " + Math.round(vv.lost.at / 1000) + " s. Longest stall " + (vv.gap.ms / 1000).toFixed(1) + " s (" + vv.gap.stage + "). Canvas " + c.width + "x" + c.height + (mb ? ", " + mb + " MB graphics" : "") + (lite ? ", light" : "") + ".");
  }, true);

  // The engine itself can stop (it asked for more memory than the browser allows): a frozen picture and no word otherwise.
  function died(why) {
    if (vv.lost || !/RuntimeError|Aborted|out of memory|memory access|unreachable/i.test(String(why))) return;
    stuck(); vv.lost = { at: Math.round(performance.now()), stage: stage, why: String(why).slice(0, 120) };
    store.set("localStorage", "vvLite", "1"); store.set("sessionStorage", LIVE, null); tell({ vv: "error", why: "memory" });
    card("The game stopped", "Try again starts it with lighter graphics.", "Stopped at " + stage + " after " + Math.round(vv.lost.at / 1000) + " s. " + vv.lost.why);
  }
  window.addEventListener("error", function (e) { died(e.error && e.error.name + ": " + e.error.message || e.message); });
  window.addEventListener("unhandledrejection", function (e) { died(e.reason && e.reason.name + ": " + e.reason.message); });

  // Ten minutes with no crash on the light settings: the next visit gets the normal ones.
  if (lite) setTimeout(function () { if (!vv.lost && stage !== "open") store.set("localStorage", "vvLite", null); }, 600000);

  // --- in the landing page's frame ---
  function game(what) { if (window.vvGame) window.vvGame(what); }
  // Until the first click the game takes nothing: this sheet lies over it, so scrolling still moves the page around it.
  function sleepy() {
    if (vv.awake || vv.lost) return;
    var s = document.createElement("div"); s.id = "vvWake"; s.innerHTML = "<b>" + (phone ? "Tap to play" : "Click to play") + "</b>"; document.documentElement.appendChild(s);
    s.addEventListener("click", function () { vv.awake = true; s.remove(); document.getElementById("canvas").focus(); game("wake"); });
  }
  var focus = HTMLElement.prototype.focus; // the engine focuses its canvas as it starts
  HTMLCanvasElement.prototype.focus = function () { if (vv.awake) focus.apply(this, arguments); };
  // Esc gives the mouse back without telling the game, so the page does; when the game lets go itself it knows already.
  var asked = false, letGo = document.exitPointerLock;
  if (letGo) document.exitPointerLock = function () { asked = true; return letGo.call(document); };
  document.addEventListener("pointerlockchange", function () { if (document.pointerLockElement) { asked = false; return; } if (!asked) game("unlock"); asked = false; });
  // Out of sight: the game stops drawing.
  var gone = false;
  function sight(v) { if (v === gone) return; gone = v; game(v ? "hide" : "show"); }
  var inView = true;
  document.addEventListener("visibilitychange", function () { sight(document.hidden || !inView); });
  vv.sight = function () { game(gone ? "hide" : "show"); };
  document.addEventListener("DOMContentLoaded", function () {
    if (window.IntersectionObserver && play) new IntersectionObserver(function (e) { inView = e[e.length - 1].intersectionRatio > 0.05; sight(document.hidden || !inView); }, { threshold: [0, 0.05, 0.1] }).observe(document.getElementById("canvas"));
  });

  early("index.wasm"); early("index.pck"); if (!play) { queue.splice(2, 1); pack("art"); }
  get("maps/areas.json", "text", function (t) { areas = t; });
  load(store.get("localStorage", "vvArea") || (phone ? "lonsdale" : "downtown"));
})();
