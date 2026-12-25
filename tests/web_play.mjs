// Plays the browser game like a player: open the page, title, New game, stand in the street, walk. A screenshot at every
// step and PASS or FAIL lines. Usage: WEB_ENGINE=chromium|webkit node tests/web_play.mjs OUT (BUILD_DIR | https://site) [screens...]
// BUILD_DIR is the web build (index.html, index.wasm, ...); the town maps come from site/data. The game reports itself
// through /native/?probe (main.gd _web_probe) and tools/web_boot.js (window.vv).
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
const PLAYABLE_S = Number(process.env.PLAYABLE_S || (mac ? 60 : 420));  // page open to walkable; Linux runners draw in software

let site = from;
if (!/^https?:/.test(from)) {
  const TYPE = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.json': 'application/json', '.png': 'image/png' };
  const srv = createServer((req, res) => {
    const p = normalize(decodeURIComponent(new URL(req.url, 'http://x').pathname));
    let f = p.startsWith('/native/') ? join(from, p.slice(8) || 'index.html') : join('site', p);
    if (!existsSync(f) || !statSync(f).isFile()) { res.writeHead(404).end(); return; }
    res.writeHead(200, { 'content-type': TYPE[extname(f)] || 'application/octet-stream', 'content-length': statSync(f).size });
    createReadStream(f).pipe(res);
  });
  await new Promise((ok) => srv.listen(0, '127.0.0.1', ok)); site = `http://127.0.0.1:${srv.address().port}`; srv.unref();
}

const browser = wk ? await webkit.launch() : await chromium.launch({ args: mac ? ['--ignore-gpu-blocklist'] : ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
let failed = false; const rows = [];

for (const name of only.length ? only : Object.keys(SCREENS)) {
  const tag = `${wk ? 'webkit' : 'chromium'} ${name}`, touch = !!SCREENS[name].hasTouch, vp = SCREENS[name].viewport;
  const check = (ok, what) => { console.log(`${ok ? 'PASS' : 'FAIL'} ${tag}: ${what}`); if (!ok) failed = true; return ok; };
  const ctx = await browser.newContext(SCREENS[name]); const page = await ctx.newPage(); page.setDefaultTimeout(120000);
  const log = []; let opened = 0;
  page.on('console', (m) => log.push(`[${m.type()}] ${m.text()}`)); page.on('pageerror', (e) => log.push(`[pageerror] ${e.message}`));
  page.on('framenavigated', (f) => { if (f === page.mainFrame()) opened++; }); page.on('crash', () => log.push('[crash]'));
  const shot = (n) => page.screenshot({ path: join(out, `${wk ? 'webkit' : 'chromium'}_${name}_${n}.png`), scale: 'css', timeout: 180000 }).catch((e) => log.push(`[shot] ${n} ${e.message.split('\n')[0]}`));
  const look = () => page.evaluate(() => { const c = document.querySelector('canvas'); return { p: window.vvProbe || {}, vv: window.vv ? { stages: vv.stages, gap: vv.gap, lost: vv.lost, lite: vv.lite } : {}, gl: c ? [c.width, c.height] : null }; }).catch(() => ({ p: {}, vv: {}, gl: null }));  // (the page may be between two loads)
  const until = async (ok, secs) => { const t = Date.now(); let s; do { s = await look(); if (s.vv.lost || log.some((l) => /^\[crash\]|Aborted|RuntimeError/.test(l))) return null; if (ok(s)) return s; await page.waitForTimeout(500); } while (Date.now() - t < secs * 1000); return null; };
  const tap = (x, y) => (touch ? page.touchscreen.tap(x, y) : page.mouse.click(x, y));
  const finger = (type, x, y) => page.evaluate(([type, x, y]) => {
    const c = document.querySelector('canvas'), at = { identifier: 7, target: c, clientX: x, clientY: y, pageX: x, pageY: y }, how = { bubbles: true, cancelable: true };
    let t, e;
    try { t = new Touch(at); const l = type === 'touchend' ? [] : [t]; e = new TouchEvent(type, { ...how, touches: l, targetTouches: l, changedTouches: [t] }); }
    catch { t = at; const l = type === 'touchend' ? [] : [t]; e = Object.assign(new Event(type, how), { touches: l, targetTouches: l, changedTouches: [t] }); }  // WebKit on Linux will not make a Touch
    c.dispatchEvent(e);
  }, [type, x, y]);

  let s = null;
  play: {
    await page.goto(`${site}/native/?probe`, { waitUntil: 'commit' });
    await page.waitForTimeout(3000); await shot('1_loading');
    if (!check(s = await until((s) => ['intro', 'title'].includes(s.p.state), PLAYABLE_S), 'the city loads')) break play;
    for (let i = 0; i < 6 && s?.p.state === 'intro'; i++) { await tap(vp.width / 2, vp.height / 2); if (!touch) await page.keyboard.press('Enter'); s = await until((s) => s.p.state !== 'intro', 10) || await look(); }
    if (!check(s.p.state === 'title' && (s = await until((s) => s.p.buttons?.some((b) => b[0] === 'New game'), 30)), 'the title shows, with New game on it')) break play;
    await shot('2_title');
    for (let i = 0; i < 4 && s?.p.state === 'title'; i++) { const b = s.p.buttons.find((b) => b[0] === 'New game'); if (b) await tap(b[1] * vp.width, b[2] * vp.height); s = await until((s) => s.p.state === 'play', 60) || await look(); }
    if (!check(s.p.state === 'play', 'New game starts')) break play;
    s = await until((s) => s.p.state === 'play' && Math.abs(s.p.y) < 1.5 && s.p.fps > 0, 60);
    if (!check(s, 'the hero stands in the street')) break play;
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
    s = await look();
  }
  const e = await look(), at = (n) => e.vv.stages?.find((x) => x[0] === n)?.[1] / 1000;
  check(!e.vv.lost && !log.some((l) => /context lost|CONTEXT_LOST/i.test(l)), `the graphics hold (no lost context${e.vv.lost ? `: ${JSON.stringify(e.vv.lost)}` : ''})`);
  check(opened === 1, 'the page never reloads');
  check(!log.some((l) => /pageerror|Aborted|RuntimeError|SCRIPT ERROR/.test(l) && !/pointer lock/i.test(l)), 'no script errors');  // (headless browsers refuse the mouse capture)
  if (e.gl) {
    const px = e.gl[0] * e.gl[1], screen = px * (4 * 3 + 4 + 8) / 1048576;  // three swap images and depth, plus the engine's own back buffer (colour and depth)
    check(px <= 2560 * 1440, `canvas ${e.gl.join('x')}, within 2560x1440 pixels`);
    const row = { screen: tag, canvas: e.gl.join('x'), 'canvas MB (est)': Math.round(screen), 'textures MB': e.p.textures, 'buffers MB': e.p.buffers, 'graphics MB (est)': Math.round(screen + (e.p.total || 0)), step: e.p.lvl, 'longest stall s': (e.vv.gap?.ms || 0) / 1000, 'stall at': e.vv.gap?.stage, 'title s': at('title'), 'playable s': at('play') };
    rows.push(row); console.log(JSON.stringify(e.vv.stages));
    check(at('play') - (at('title') - at('intro')) < PLAYABLE_S, `walkable ${at('play')?.toFixed(1)} s after opening the page`);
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
  writeFileSync(join(out, `${wk ? 'webkit' : 'chromium'}_${name}.txt`), log.join('\n'));
  console.log(log.filter((l) => /\[vv\]|warm|city built|boot |rror/.test(l)).slice(0, 40).join('\n'));
  await ctx.close();
}
console.table(rows); writeFileSync(join(out, `${wk ? 'webkit' : 'chromium'}_table.json`), JSON.stringify(rows, null, 1));
await browser.close(); process.exit(failed ? 1 : 0);
