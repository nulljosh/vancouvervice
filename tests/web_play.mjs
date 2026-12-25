// Plays the browser game like a player: open the page, title, New game, stand in the street, walk; then /native/?play=1,
// straight into the street; then the same inside a page, as the landing page has it. A screenshot at every step and PASS
// or FAIL lines. Usage: WEB_ENGINE=chromium|webkit node tests/web_play.mjs OUT (BUILD_DIR | https://site) [screens...]
// BUILD_DIR is the web build (index.html, index.wasm, ...); the pictures come from site/. The game reports itself
// through /native/?probe (web.gd _report) and tools/web_boot.js (window.vv).
import { chromium, webkit, devices } from 'playwright';
import { createServer } from 'node:http';
import { createReadStream, existsSync, mkdirSync, statSync, writeFileSync } from 'node:fs';
import { join, extname, normalize } from 'node:path';

const [out = 'out', from = 'web', ...only] = process.argv.slice(2);
mkdirSync(out, { recursive: true });
const wk = process.env.WEB_ENGINE === 'webkit', mac = process.platform === 'darwin';
const phone = { userAgent: devices['iPhone 15 Pro'].userAgent, hasTouch: true, isMobile: true, deviceScaleFactor: 3 };
const SCREENS = {
  imac: { viewport: { width: 2560, height: 1440 }, deviceScaleFactor: 2 },  // a 5K iMac: 14.7 million pixels if nothing holds it back
  laptop: { viewport: { width: 1440, height: 900 }, deviceScaleFactor: 1 },
  upright: { viewport: { width: 393, height: 760 }, ...phone },
  sideways: { viewport: { width: 852, height: 393 }, ...phone },
};
SCREENS['imac+play'] = SCREENS.imac; SCREENS['laptop+play'] = SCREENS.laptop; SCREENS['upright+play'] = SCREENS.upright; SCREENS['sideways+play'] = SCREENS.sideways;
SCREENS['laptop+page'] = SCREENS.laptop; SCREENS['upright+page'] = SCREENS.upright;
// A stand-in for the landing page: the game in a frame, with something to scroll to.
const HOST = `<!doctype html><meta name=viewport content="width=device-width"><body style="margin:0;height:4000px;background:#223"><input id=box><iframe id=game src="/native/?play=1&probe" allow="fullscreen; gamepad; autoplay" style="display:block;border:0;width:100%;height:70vh"></iframe><script>window.got=[];addEventListener('message',e=>got.push([Math.round(performance.now()),e.data]));document.getElementById('box').focus({preventScroll:true})</script>`;
const PLAYABLE_S = Number(process.env.PLAYABLE_S || (mac ? 60 : 420));  // page open to walkable; Linux runners draw in software

let site = from, playing = false;
if (!/^https?:/.test(from)) {
  const TYPE = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.json': 'application/json', '.png': 'image/png', '.jpg': 'image/jpeg' };
  let stumbles = 2;  // the last pack fails until he is in the street and twice more, as on a bad connection
  const srv = createServer((req, res) => {
    const u = new URL(req.url, 'http://x'), p = normalize(decodeURIComponent(u.pathname));
    if (/music\.pck/.test(p) && stumbles > 0) { if (playing) stumbles--; res.writeHead(503).end(); return; }
    if (p === '/host') { res.writeHead(200, { 'content-type': 'text/html' }).end(HOST); return; }
    let f = p.startsWith('/native/') ? join(from, p.slice(8) || 'index.html') : join('site', p);
    if (!existsSync(f) || !statSync(f).isFile()) { res.writeHead(404).end(); return; }
    res.writeHead(200, { 'content-type': TYPE[extname(f)] || 'application/octet-stream', 'content-length': statSync(f).size, 'cache-control': u.searchParams.has('v') ? 'public, max-age=31536000, immutable' : 'no-cache' });
    createReadStream(f).pipe(res);
  });
  await new Promise((ok) => srv.listen(0, '127.0.0.1', ok)); site = `http://127.0.0.1:${srv.address().port}`; srv.unref();
}

const browser = wk ? await webkit.launch() : await chromium.launch({ args: mac ? ['--ignore-gpu-blocklist'] : ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
let failed = false; const rows = [];

for (const name of only.length ? only : Object.keys(SCREENS)) {
  const tag = `${wk ? 'webkit' : 'chromium'} ${name}`, touch = !!SCREENS[name].hasTouch, vp = SCREENS[name].viewport;
  const check = (ok, what) => { console.log(`${ok ? 'PASS' : 'FAIL'} ${tag}: ${what}`); if (!ok) failed = true; return ok; };
  const [screen, how] = name.split('+'), file = name.replace('+', '_');
  const ctx = await browser.newContext(SCREENS[name]); const page = await ctx.newPage(); page.setDefaultTimeout(120000);
  const log = []; let opened = 0;
  page.on('console', (m) => log.push(`[${m.type()}] ${m.text()}`)); page.on('pageerror', (e) => log.push(`[pageerror] ${e.message}`));
  page.on('framenavigated', (f) => { if (f === page.mainFrame()) opened++; }); page.on('crash', () => log.push('[crash]'));
  const shot = (n) => page.screenshot({ path: join(out, `${wk ? 'webkit' : 'chromium'}_${file}_${n}.png`), scale: 'css', timeout: 180000 }).catch((e) => log.push(`[shot] ${n} ${e.message.split('\n')[0]}`));
  let inside = page;  // where the game is: the page, or its frame
  const look = () => inside.evaluate(() => { const c = document.querySelector('canvas'); return { p: window.vvProbe || {}, vv: window.vv ? { stages: vv.stages, gap: vv.gap, lost: vv.lost, lite: vv.lite } : {}, gl: c ? [c.width, c.height] : null }; }).catch(() => ({ p: {}, vv: {}, gl: null }));  // (the page may be between two loads)
  const until = async (ok, secs) => { const t = Date.now(); let s; do { s = await look(); if (s.vv.lost || log.some((l) => /^\[crash\]|Aborted|RuntimeError/.test(l))) return null; if (ok(s)) return s; await page.waitForTimeout(500); } while (Date.now() - t < secs * 1000); return null; };
  const tap = (x, y) => (touch ? page.touchscreen.tap(x, y) : page.mouse.click(x, y));
  const finger = (type, x, y) => inside.evaluate(([type, x, y]) => {
    const c = document.querySelector('canvas'), at = { identifier: 7, target: c, clientX: x, clientY: y, pageX: x, pageY: y }, how = { bubbles: true, cancelable: true };
    let t, e;
    try { t = new Touch(at); const l = type === 'touchend' ? [] : [t]; e = new TouchEvent(type, { ...how, touches: l, targetTouches: l, changedTouches: [t] }); }
    catch { t = at; const l = type === 'touchend' ? [] : [t]; e = Object.assign(new Event(type, how), { touches: l, targetTouches: l, changedTouches: [t] }); }  // WebKit on Linux will not make a Touch
    c.dispatchEvent(e);
  }, [type, x, y]);

  let s = null;
  play: {
    const straight = (s) => s.p.state === 'play' && Math.abs(s.p.y) < 1.5 && s.p.fps > 0;
    if (!how) {
      await page.goto(`${site}/native/?probe`, { waitUntil: 'commit' });
      await page.waitForTimeout(1500); await shot('1_loading');
      if (!check(s = await until((s) => ['intro', 'title'].includes(s.p.state), PLAYABLE_S), 'the city loads')) break play;
      if (s.p.state === 'intro') { await page.waitForTimeout(2500); await shot('1b_opening'); s = await look(); }
      for (let i = 0; i < 6 && s?.p.state === 'intro'; i++) { await tap(vp.width / 2, vp.height / 2); if (!touch) await page.keyboard.press('Enter'); s = await until((s) => s.p.state !== 'intro', 10) || await look(); }
      if (!check(s.p.state === 'title' && (s = await until((s) => s.p.buttons?.some((b) => b[0] === 'New game'), 30)), 'the title shows, with New game on it')) break play;
      await shot('2_title');
      for (let i = 0; i < 4 && s?.p.state === 'title'; i++) { const b = s.p.buttons.find((b) => b[0] === 'New game'); if (b) await tap(b[1] * vp.width, b[2] * vp.height); s = await until((s) => s.p.state === 'play', 60) || await look(); }
      if (!check(s?.p.state === 'play', 'New game starts')) break play;
      if (!check(s = await until(straight, 60), 'the hero stands in the street')) break play;
    } else {
      await page.goto(site + (how === 'page' ? '/host' : '/native/?play=1&probe'), { waitUntil: 'commit' });
      if (how === 'page') { await page.waitForSelector('#game'); inside = await (await page.$('#game')).contentFrame(); }
      await page.waitForTimeout(1500); await shot('1_loading');
      if (!check(s = await until(straight, PLAYABLE_S), 'straight into the street, no title')) break play;
      check(s.p.who === 'Joshua' && s.p.asleep && s.p.muted && s.p.mouse === 0 && s.p.cap === 30, `asleep until a click: no sound, no mouse, half the frames (${s.p.who}, ${s.p.cap})`);
      if (how === 'page') {
        await page.waitForTimeout(1000); const got = await page.evaluate(() => got.map((g) => g[1]));
        check(got.some((g) => g.vv === 'progress') && got.filter((g) => g.vv === 'progress').every((g, i, a) => !i || g.value >= a[i - 1].value) && got.at(-1).vv === 'ready' && !got.some((g) => g.vv === 'error'), `the page hears progress, then ready (${got.length} messages)`);
        check(await page.evaluate(() => document.activeElement.id === 'box'), 'the game leaves the keyboard where it was');
        if (!wk || !touch) { await page.mouse.move(vp.width / 2, 200); await page.mouse.wheel(0, 300); check(await page.waitForFunction(() => scrollY > 0, null, { timeout: 20000 }).catch(() => null), 'scrolling over the game scrolls the page'); }
        await page.evaluate(() => scrollTo(0, 3000)); check(await until((s) => s.p.paused, 30), 'scrolled out of view, it stops drawing');
        await page.evaluate(() => scrollTo(0, 0)); check(await until((s) => !s.p.paused, 30), 'back in view, it carries on');
      }
      await shot('2_street'); await tap(vp.width / 2, vp.height * 0.4);
      check(s = await until((s) => !s.p.asleep && !s.p.muted && s.p.cap === 0, 30), 'a click wakes it');
      s ||= await look();
    }
    playing = true;
    // Tab works off the jump, long before the whole city is up: round all four heroes and back to Joshua.
    if (name === 'laptop+play') {
      for (const next of ['Brian', 'Ben', 'Sarah', 'Joshua']) {
        const before = (await look()).p, t = Date.now(); let n = null;
        for (let i = 0; i < 3 && !n; i++) { await page.keyboard.press('Tab'); n = await until((s) => s.p.who === next, mac ? 12 : 90); }
        check(n, `Tab: ${next} after ${((Date.now() - t) / 1000).toFixed(1)} s, ${before.part ? 'on the start streets' : 'with the whole city up'}`);
        await page.waitForTimeout(mac ? 3500 : 30000); await shot(`2_tab_${next}`);
      }
    }
    await page.waitForTimeout(3000); await shot('3_street');
    const p0 = (await look()).p, sx = vp.width * 0.2, sy = vp.height * 0.62, far = (a) => Math.hypot(a.x - p0.x, a.z - p0.z);
    if (touch) { await finger('touchstart', sx, sy); await finger('touchmove', sx, sy - 70); } else await page.keyboard.down('w');
    let w = await until((s) => far(s.p) > 1.5, 40);
    if (!w) {  // facing a wall: turn round
      if (touch) await finger('touchmove', sx, sy + 70); else { await page.keyboard.up('w'); await page.keyboard.down('s'); }
      w = await until((s) => far(s.p) > 1.5, 40);
    }
    await shot('4_walking');
    if (touch) await finger('touchend', sx, sy); else { await page.keyboard.up('w'); await page.keyboard.up('s'); }
    check(w, `he walks (${w ? far(w.p).toFixed(1) : 0} m)`);
    // The rest arrives behind him: the whole city, the late packs, and his first job.
    const rate = [];  // frames a second while it is built
    s = await until((s) => { if (s.p.part) rate.push(s.p.fps); return !s.p.part && s.p.packs?.length === 4; }, 900);  // no graphics card on GitHub's machines, the Macs included: at 2560x1440 the city took 562 s there
    check(s, 'the whole city and the late packs arrive while he plays');
    rate.sort((a, b) => a - b); console.log(`fps while the city is built: middle ${rate[rate.length >> 1]}, lowest ${rate[0]}, ${rate.length} looks`);
    if (log.some((l) => /music\.pck failed/.test(l))) check(s && log.some((l) => /told the player/.test(l)), 'a pack that failed to download: the game says so and fetches it again');
    if (s && !touch) check(await until((s) => s.p.job === 'genius_bar' || s.p.state !== 'play', 30), 'his first job starts');
    await page.waitForTimeout(2000); await shot('4b_whole_city');
    s = await look();
  }
  const e = await look(), at = (n) => e.vv.stages?.find((x) => x[0] === n)?.[1] / 1000;
  check(!e.vv.lost && !log.some((l) => /context lost|CONTEXT_LOST/i.test(l)), `the graphics hold (no lost context${e.vv.lost ? `: ${JSON.stringify(e.vv.lost)}` : ''})`);
  check(opened === 1, 'the page never reloads');
  check(!log.some((l) => /pageerror|Aborted|RuntimeError|SCRIPT ERROR/.test(l) && !/pointer lock/i.test(l)), 'no script errors');  // (headless browsers refuse the mouse capture)
  if (e.gl) {
    const px = e.gl[0] * e.gl[1], screen = px * (4 * 3 + 4 + 8) / 1048576;  // three swap images and depth, plus the engine's own back buffer (colour and depth)
    check(px <= 2560 * 1440, `canvas ${e.gl.join('x')}, within 2560x1440 pixels`);
    const row = { screen: tag, canvas: e.gl.join('x'), 'canvas MB (est)': Math.round(screen), 'textures MB': e.p.textures, 'buffers MB': e.p.buffers, 'graphics MB (est)': Math.round(screen + (e.p.total || 0)), step: e.p.lvl, 'longest stall s': (e.vv.gap?.ms || 0) / 1000, 'stall at': e.vv.gap?.stage, 'engine s': at('engine up'), 'streets s': at('streets built'), 'playable s': at('play') && +(how ? at('play') : at('intro')).toFixed(1), 'whole city s': at('whole city') };
    rows.push(row); console.log(JSON.stringify(e.vv.stages));
    const walkable = at('play') - (how ? 0 : at('play') - at('intro'));  // the opening and the title are his own time
    check(walkable < PLAYABLE_S, `playable ${walkable?.toFixed(1)} s after opening the page (limit ${PLAYABLE_S} s on this machine)`);
  }
  // Pause leads back to the title, and the next visit carries on from the save, from the browser's own cache.
  if (name === 'laptop+play' && s) {
    const spot = (await look()).p; let t = null;
    await page.keyboard.press('Escape'); check(await until((s) => s.p.state === 'pause', 30), 'Esc opens Pause');
    for (let i = 0; i < 4 && !t; i++) { const b = (await look()).p.buttons?.find((b) => b[0] === 'Quit to title'); if (b) await tap(b[1] * vp.width, b[2] * vp.height); t = await until((s) => s.p.state === 'title', 10); }
    check(t, 'Pause leads back to the title'); await shot('5_title'); await page.waitForTimeout(3000);  // (and the save reaches the browser's storage)
    await page.goto(`${site}/native/?play=1&probe`, { waitUntil: 'commit' }); s = await until((s) => s.p.state === 'play' && s.p.fps > 0, PLAYABLE_S);
    const off = s ? Math.hypot(s.p.x - spot.x, s.p.z - spot.z) : Infinity;
    check(off < 10, `a second visit carries on where he stood (${off.toFixed(1)} m off)`); await shot('6_second_visit');
    if (s) { rows.at(-1)['second visit s'] = +(s.vv.stages.find((x) => x[0] === 'play')[1] / 1000).toFixed(1); console.log(JSON.stringify(s.vv.stages)); }
  }
  // Losing the graphics on purpose: it must say so, and Try again must come back lighter.
  if (name === 'imac' && s) {
    await page.evaluate(() => { const g = document.querySelector('canvas').getContext('webgl2'); g.getExtension('WEBGL_lose_context').loseContext(); });
    await page.waitForSelector('text=Try again', { timeout: 60000 }).catch(() => {}); await shot('5_lost');
    if (check(await page.locator('text=Try again').count(), 'a lost context gets a clear message')) {
      const before = log.splice(0); await page.getByRole('link', { name: 'Try again', exact: true }).click(); await page.waitForFunction(() => window.vv && !vv.lost, null, { timeout: 60000 }).catch(() => {});  // the new page, not the one with the message on it
      s = await until((s) => s.vv.lite && ['intro', 'title'].includes(s.p.state), PLAYABLE_S);
      check(s && s.gl[0] * s.gl[1] <= 1600 * 900, `Try again comes back lighter (canvas ${s?.gl.join('x')})`); await shot('6_again'); log.unshift(...before);
    }
  }
  writeFileSync(join(out, `${wk ? 'webkit' : 'chromium'}_${file}.txt`), log.join('\n'));
  console.log(log.filter((l) => /\[vv\]|warm|city built|boot |rror/.test(l)).slice(0, 40).join('\n'));
  await ctx.close();
}
console.table(rows); writeFileSync(join(out, `${wk ? 'webkit' : 'chromium'}_table.json`), JSON.stringify(rows, null, 1));
await browser.close(); process.exit(failed ? 1 : 0);
