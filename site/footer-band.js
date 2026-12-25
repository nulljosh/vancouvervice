// The footer's city: downtown Vancouver across the water at dusk, in chunky dithered pixels. Harbour Centre, Canada Place
// and BC Place stand in the skyline, the North Shore sits behind, it rains, and a getaway car runs the bridge with two
// cruisers behind it. Drawn at about a quarter of the screen's pixels, 20 frames a second, only while it is on screen;
// reduced motion gets one still frame. Plain 2D canvas, no libraries.
(function () {
  var box = document.querySelector('.foot-city'), canvas = box && box.querySelector('canvas'); if (!canvas) return;
  var ctx = canvas.getContext('2d'); if (!ctx) return;
  var still = matchMedia('(prefers-reduced-motion: reduce)').matches;
  var W, H, back, lit, drops, water, road;
  var BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];
  function hash(n) { var x = Math.sin(n * 127.1 + 311.7) * 43758.5453; return x - Math.floor(x); }
  function layer() { var c = document.createElement('canvas'); c.width = W; c.height = H; return c; }

  function build() {
    var px = innerWidth < 700 ? 2.5 : 4; W = Math.max(120, Math.round(box.clientWidth / px)); H = Math.max(80, Math.round(box.clientHeight / px));
    canvas.width = W; canvas.height = H; back = layer(); lit = [];
    var c = back.getContext('2d'), x, y, i; water = Math.round(H * 0.8); road = Math.round(H * 0.72);
    // sky: the page's own black at the top, down to a red dusk behind the towers, dithered between the steps
    var sky = ['#0c0d10', '#17121a', '#2a151d', '#4a1a20', '#7a2422', '#b03226', '#e0362c'];
    for (y = 0; y < water; y++) for (x = 0; x < W; x++) {
      var v = Math.pow(y / water, 1.7) * (sky.length - 1), k = Math.floor(v); if (v - k > (BAYER[(y % 4) * 4 + x % 4] + 0.5) / 16) k++;
      c.fillStyle = sky[Math.min(k, sky.length - 1)]; c.fillRect(x, y, 1, 1);
    }
    // the North Shore
    for (x = 0; x < W; x++) {
      var m = Math.sin(x / W * 7 + 1) * 0.05 + Math.sin(x / W * 17) * 0.025 + hash(Math.floor(x / 3)) * 0.008, top = Math.round(H * (0.42 - m));
      c.fillStyle = '#35161d'; c.fillRect(x, top, 1, water - top);
      if (H * 0.42 - top > H * 0.035) { c.fillStyle = '#8b5a5c'; c.fillRect(x, top, 1, 1 + Math.round((H * 0.42 - top) * 0.12)); }
    }
    // towers: short at the edges, tall downtown; windows go in a list so some can switch on and off
    function tower(tx, w, h, col, n) {
      c.fillStyle = col; c.fillRect(tx, road - h, w, h);
      for (var wy = road - h + 2; wy < road - 3; wy += 3) for (var wx = tx + 1; wx < tx + w - 1; wx += 2) {
        var r = hash(wx * 13 + wy * 7 + n); if (r > 0.62) lit.push([wx, wy, r > 0.93 ? '#fff1c9' : r > 0.78 ? '#e8b21a' : '#8a5a22', r]); }
    }
    var n = 0;
    for (var row = 0; row < 2; row++) for (x = -3; x < W;) {
      var w = 6 + Math.floor(hash(++n) * 9), mid = 1 - Math.pow(Math.abs(x / W - 0.5) * 2, 1.6);
      tower(x, w, Math.round(H * ((row ? 0.07 : 0.13) + mid * (row ? 0.17 : 0.27) * (0.45 + hash(n + 50) * 0.55))), row ? '#101117' : '#1b1620', n); x += w + (hash(n + 9) > 0.7 ? 2 : 0);
    }
    // Harbour Centre: the shaft, the lookout, the mast
    var hx = Math.round(W * 0.56), ht = Math.round(H * 0.24); c.fillStyle = '#08090c'; c.fillRect(hx - 3, ht, 7, road - ht);
    c.beginPath(); c.ellipse(hx + 0.5, ht, 12, 4, 0, 0, 7); c.fill(); c.fillRect(hx - 5, ht - 6, 11, 4); c.fillRect(hx, ht - 20, 1, 15);
    for (i = -10; i <= 10; i += 2) lit.push([hx + i, ht, '#fff1c9', 0.99]);
    // Canada Place: five sails
    var cx = Math.round(W * 0.66); c.fillStyle = '#f3f1ec'; for (i = 0; i < 5; i++) { c.beginPath(); c.moveTo(cx + i * 11, road); c.lineTo(cx + i * 11 + 5, road - 17); c.lineTo(cx + i * 11 + 11, road); c.fill(); }
    // BC Place: the ring of masts
    var bx = Math.round(W * 0.3); c.fillStyle = '#c9ccd3'; c.beginPath(); c.ellipse(bx, road, 27, 12, 0, Math.PI, 0); c.fill();
    c.fillStyle = '#f3f1ec'; for (i = -24; i <= 24; i += 8) c.fillRect(bx + i, road - 18 + Math.round(Math.abs(i) / 5), 1, 11);
    // the bridge deck, its rail and its piers
    c.fillStyle = '#060709'; c.fillRect(0, road, W, 6); for (x = 10; x < W; x += 46) c.fillRect(x, road, 5, water - road + 6); c.fillStyle = '#3a3d45'; c.fillRect(0, road, W, 1);
    drops = []; for (i = 0; i < W * 0.45; i++) drops.push([hash(i) * W, hash(i + 900) * H, 0.7 + hash(i + 70) * 0.6]);
  }

  function car(x, col, roof, t, cop) {
    x = Math.round(x); var y = road - 6; ctx.fillStyle = col; ctx.fillRect(x, y + 2, 18, 3); ctx.fillStyle = roof; ctx.fillRect(x + 4, y, 9, 2);
    ctx.fillStyle = '#000'; ctx.fillRect(x + 3, y + 4, 3, 2); ctx.fillRect(x + 12, y + 4, 3, 2);
    ctx.fillStyle = '#fff1c9'; ctx.fillRect(x + 18, y + 3, 1, 1); ctx.globalAlpha = 0.28; ctx.fillRect(x + 19, y + 2, 12, 3); ctx.globalAlpha = 1; ctx.fillStyle = '#e0362c'; ctx.fillRect(x, y + 3, 1, 1);
    if (cop) { var a = Math.floor(t * 6 + x) % 2; ctx.fillStyle = a ? '#ff4136' : '#5b8cff'; ctx.fillRect(x + (a ? 6 : 9), y - 1, 3, 1); ctx.globalAlpha = 0.22; ctx.fillRect(x - 6, y - 8, 30, 14); ctx.globalAlpha = 1; }
  }

  function frame(t) {
    ctx.drawImage(back, 0, 0); var i, y;
    for (i = 0; i < lit.length; i++) { var l = lit[i]; if (!still && l[3] < 0.68 && Math.sin(t * 0.25 + l[3] * 900) > 0.3) continue; ctx.fillStyle = l[2]; ctx.fillRect(l[0], l[1], 1, 1); }
    ctx.fillStyle = '#08090c'; ctx.fillRect(0, road + 1, W, 5);
    var span = W + 220, x = still ? W * 0.55 : (t * W * 0.14) % span - 40; // the getaway, two cruisers behind
    car(x - 42 + Math.sin(t * 2) * 3, '#f3f1ec', '#15171c', t, true); car(x - 78 + Math.sin(t * 1.6 + 1) * 4, '#f3f1ec', '#15171c', t + 0.4, true); car(x, '#e8b21a', '#15171c', t, false);
    // False Creek: the city upside down, broken up by the swell
    for (y = water; y < H; y++) { var d = y - water, src = water - 1 - Math.round(d * 1.9), off = Math.round(Math.sin(y * 0.9 + t * 1.8) * (1 + d * 0.09)); if (src > 0) ctx.drawImage(canvas, 0, src, W, 1, off, y, W, 1); }
    ctx.fillStyle = 'rgba(8,9,12,.5)'; ctx.fillRect(0, water, W, H - water);
    ctx.fillStyle = 'rgba(200,205,215,.3)';
    for (i = 0; i < drops.length; i++) { var p = drops[i], ry = (p[1] + t * 95 * p[2]) % H, rx = (p[0] + ry * 0.25) % W; ctx.fillRect(Math.round(rx), Math.round(ry), 1, 4); }
  }

  build(); frame(0);
  var on = false, raf = 0, last = 0;
  function loop(ms) { if (!on) { raf = 0; return; } if (ms - last > 48) { last = ms; frame(ms / 1000); } raf = requestAnimationFrame(loop); }
  if (!still) new IntersectionObserver(function (e) { on = e[0].isIntersecting; if (on && !raf) raf = requestAnimationFrame(loop); }).observe(box);
  var w0 = box.clientWidth; // iOS fires resize as the toolbar slides; only a width change needs a rebuild
  addEventListener('resize', function () { if (box.clientWidth !== w0) { w0 = box.clientWidth; build(); frame(performance.now() / 1000); } });
})();
