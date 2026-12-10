// Plays the native (Godot) web build at /native/ in headless Chromium: waits for the engine to boot the city,
// screenshots every 20 s, and fails if it never gets past loading. Usage: node tests/native_web.mjs [outdir] [url]
import { chromium, webkit, devices } from 'playwright';
import { mkdirSync, writeFileSync } from 'node:fs';

const out = process.argv[2] || 'out-web';
const url = process.argv[3] || 'https://vancouvervice.jaybulb.com/native/';
mkdirSync(out, { recursive: true });
// WEB_ENGINE=webkit plays it as an iPhone (Safari's engine); the default is desktop Chromium.
const wk = process.env.WEB_ENGINE === 'webkit';
const browser = wk ? await webkit.launch() : await chromium.launch({ args: process.platform === 'darwin' ? ['--ignore-gpu-blocklist'] : ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });  // Mac runners have a GPU
// Every run records a video of the page (boot, title, a minute of play) next to the screenshots.
const ctx = wk ? await browser.newContext({ ...devices['iPhone 15 Pro'], recordVideo: { dir: out, size: { width: 393, height: 852 } } })
  : await browser.newContext({ viewport: { width: 1280, height: 720 }, recordVideo: { dir: out, size: { width: 1280, height: 720 } } });
const page = await ctx.newPage();
const log = [];
page.on('console', (m) => log.push(`[${m.type()}] ${m.text()}`));
page.on('pageerror', (e) => log.push(`[pageerror] ${e.message}`));
page.on('requestfinished', async (r) => { if (/\/data\/|\.pck/.test(r.url())) log.push(`[net] ${r.url()} ${(await r.response())?.status()}`); });  // which town map it loads
const t0 = Date.now();
await page.goto(url, { waitUntil: 'load', timeout: 120000 });
let booted = false, shot = 0;
while (Date.now() - t0 < 14 * 60 * 1000) {
  await page.waitForTimeout(20000);
  await page.screenshot({ path: `${out}/web_${String(shot++).padStart(2, '0')}.png`, timeout: 120000 }).catch((e) => log.push(`[shot] ${e.message.split('\n')[0]}`));
  if (log.some((l) => /boot intro/.test(l))) { booted = true; await page.waitForTimeout(20000); await page.screenshot({ path: `${out}/web_title.png`, timeout: 120000 }).catch((e) => log.push(`[shot] ${e.message.split('\n')[0]}`)); break; }
  if (log.some((l) => /pageerror|Aborted|RuntimeError/.test(l))) break;
}
if (booted) {  // play: skip the intro, then walk, sprint and look around for a minute
  const vp = page.viewportSize(); const tap = (x, y) => (wk ? page.touchscreen.tap(x, y) : page.mouse.click(x, y));
  for (let i = 0; i < 3; i++) { await tap(vp.width / 2, vp.height / 2); await page.keyboard.press('Enter'); await page.waitForTimeout(3000); }
  const hold = async (k, ms) => { await page.keyboard.down(k); await page.waitForTimeout(ms); await page.keyboard.up(k); };
  for (const [k, ms] of [['w', 6000], ['d', 1500], ['w', 6000], ['a', 1500], ['Shift', 0], ['w', 8000], ['f', 0], ['w', 10000], ['s', 3000]]) { if (ms) await hold(k, ms); else await page.keyboard.press(k); await page.waitForTimeout(500); }
  await page.screenshot({ path: `${out}/web_play.png`, timeout: 120000 }).catch((e) => log.push(`[shot] ${e.message.split('\n')[0]}`));
}
writeFileSync(`${out}/console.txt`, log.join('\n'));
const secs = Math.round((Date.now() - t0) / 1000);
console.log(log.filter((l) => /\[net\]|city built|boot |ERROR|error|Aborted/.test(l)).slice(0, 40).join('\n'));
console.log(booted ? `PASS the web build boots to the intro in ${secs} s` : `FAIL the web build never reached the intro (${secs} s)`);
const vid = page.video(); await ctx.close(); if (vid) console.log('video', await vid.path());
await browser.close();
process.exit(booted ? 0 : 1);
