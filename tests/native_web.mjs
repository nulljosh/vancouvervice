// Plays the native (Godot) web build at /native/ in headless Chromium: waits for the engine to boot the city,
// screenshots every 20 s, and fails if it never gets past loading. Usage: node tests/native_web.mjs [outdir] [url]
import { chromium, webkit, devices } from 'playwright';
import { mkdirSync, writeFileSync } from 'node:fs';

const out = process.argv[2] || 'out-web';
const url = process.argv[3] || 'https://vancouvervice.jaybulb.com/native/';
mkdirSync(out, { recursive: true });
// WEB_ENGINE=webkit plays it as an iPhone (Safari's engine); the default is desktop Chromium.
const wk = process.env.WEB_ENGINE === 'webkit';
const browser = wk ? await webkit.launch() : await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
const page = wk ? await (await browser.newContext({ ...devices['iPhone 15 Pro'] })).newPage() : await browser.newPage({ viewport: { width: 1280, height: 720 } });
const log = [];
page.on('console', (m) => log.push(`[${m.type()}] ${m.text()}`));
page.on('pageerror', (e) => log.push(`[pageerror] ${e.message}`));
const t0 = Date.now();
await page.goto(url, { waitUntil: 'load', timeout: 120000 });
let booted = false, shot = 0;
while (Date.now() - t0 < 14 * 60 * 1000) {
  await page.waitForTimeout(20000);
  await page.screenshot({ path: `${out}/web_${String(shot++).padStart(2, '0')}.png` });
  if (log.some((l) => /boot intro/.test(l))) { booted = true; await page.waitForTimeout(20000); await page.screenshot({ path: `${out}/web_title.png` }); break; }
  if (log.some((l) => /pageerror|Aborted|RuntimeError/.test(l))) break;
}
writeFileSync(`${out}/console.txt`, log.join('\n'));
const secs = Math.round((Date.now() - t0) / 1000);
console.log(log.filter((l) => /city built|boot |ERROR|error|Aborted/.test(l)).slice(0, 40).join('\n'));
console.log(booted ? `PASS the web build boots to the intro in ${secs} s` : `FAIL the web build never reached the intro (${secs} s)`);
await browser.close();
process.exit(booted ? 0 : 1);
