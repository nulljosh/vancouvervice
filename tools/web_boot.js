// Runs in the browser game's page before the engine (CI copies it next to index.html as boot.js).
// Three jobs: keep the canvas to a pixel budget, come back lighter after a crash, and time the boot.
(function () {
  var ua = navigator.userAgent, phone = /iPhone|iPad|iPod|Android/.test(ua) || navigator.maxTouchPoints > 1 && /Mac/.test(navigator.platform);
  var store = {
    get: function (s, k) { try { return window[s].getItem(k); } catch (e) { return null; } },
    set: function (s, k, v) { try { v === null ? window[s].removeItem(k) : window[s].setItem(k, v); } catch (e) {} }
  };
  var lite = store.get("localStorage", "vvLite") === "1";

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

  // --- timings ---
  // vv.stages: [name, ms since the page opened, graphics memory in MB]. vv.gap: the longest the page has been stuck, and where.
  var vv = window.vv = { lite: lite, phone: phone, ratio: ratio, real: real, stages: [], gap: { ms: 0, stage: "open" }, lost: null };
  var last = performance.now(), stage = "open";
  function stuck() { var g = performance.now() - last; if (g > vv.gap.ms) vv.gap = { ms: Math.round(g), stage: stage }; }
  window.vvStage = function (name, mb) {
    if (!document.hidden) stuck();
    var t = Math.round(performance.now()); stage = name; vv.stages.push([name, t, mb || 0]);
    console.log("[vv] " + name + " " + t + " ms" + (mb ? " gpu " + mb + " MB" : ""));
  };
  (function beat() { if (!document.hidden) stuck(); last = performance.now(); requestAnimationFrame(beat); })();

  // --- when it goes wrong ---
  function card(title, text, note) {
    document.body.innerHTML = '<div style="font:17px -apple-system,sans-serif;color:#eee;background:#0b0d12;position:fixed;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:16px;padding:24px;text-align:center"><b style="font-size:22px"></b><span></span><a href="' + location.pathname + location.search + '" style="background:#e0352b;color:#fff;padding:14px 28px;border-radius:999px;text-decoration:none">Try again</a><a href="/play" style="color:#9aa3ad">Play the lighter version</a><small style="color:#6d7681"></small></div>';
    document.querySelector("b").textContent = title; document.querySelector("span").textContent = text; document.querySelector("small").textContent = note || "";
  }
  // Safari can drop the page and load it again when memory runs out. The flag is still up only if the page never said goodbye.
  var LIVE = "vvLive";
  if (store.get("sessionStorage", LIVE) === "1") {
    store.set("sessionStorage", LIVE, null); store.set("localStorage", "vvLite", "1");
    window.stop(); document.documentElement.innerHTML = '<body style="margin:0"></body>'; vv.lost = { stage: "reload" };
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
    store.set("localStorage", "vvLite", "1"); store.set("sessionStorage", LIVE, null);
    console.log("[vv] lost " + JSON.stringify(vv.lost));
    card("Your browser stopped the graphics", lite ? "The full game needs more than this browser gave it. The lighter version runs anywhere." : "Try again starts the game with lighter graphics.",
      "Stopped at " + stage + " after " + Math.round(vv.lost.at / 1000) + " s. Longest stall " + (vv.gap.ms / 1000).toFixed(1) + " s (" + vv.gap.stage + "). Canvas " + c.width + "x" + c.height + (mb ? ", " + mb + " MB graphics" : "") + (lite ? ", light" : "") + ".");
  }, true);

  // Ten minutes with no crash on the light settings: the next visit gets the normal ones.
  if (lite) setTimeout(function () { if (!vv.lost && stage !== "open") store.set("localStorage", "vvLite", null); }, 600000);
})();
