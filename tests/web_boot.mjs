// tools/web_boot.js on its own, in a pretend page: the canvas budget on each screen, and coming back lighter after a crash.
// Usage: node tests/web_boot.mjs
import { readFileSync } from 'node:fs';
import vm from 'node:vm';

const code = readFileSync(new URL('../tools/web_boot.js', import.meta.url), 'utf8');
let bad = 0;
const check = (ok, what) => { console.log(`${ok ? 'PASS' : 'FAIL'} ${what}`); if (!ok) bad++; };

function open({ w, h, dpr, ua = 'Mac', local = {}, session = {} }) {
  const on = {}, box = (o) => ({ getItem: (k) => o[k] ?? null, setItem: (k, v) => { o[k] = v; }, removeItem: (k) => { delete o[k]; } });
  const els = {}, el = (q) => (els[q] ??= { textContent: '' });
  const win = { innerWidth: w, innerHeight: h, localStorage: box(local), sessionStorage: box(session), addEventListener: (n, f) => { on[n] = f; }, stop() {} };
  Object.defineProperty(win, 'devicePixelRatio', { configurable: true, get: () => dpr });
  const doc = { hidden: false, body: {}, documentElement: {}, addEventListener() {}, querySelector: el };
  vm.runInNewContext(code, { window: win, document: doc, navigator: { userAgent: ua, platform: 'MacIntel', maxTouchPoints: 0 }, location: { pathname: '/native/', search: '' }, performance, requestAnimationFrame() {}, setTimeout() {}, console: { log() {} } });
  return { win, on, els, local, session, px: () => Math.floor(w * win.devicePixelRatio) * Math.floor(h * win.devicePixelRatio) };
}

const imac = open({ w: 2560, h: 1440, dpr: 2 });
check(imac.px() <= 2560 * 1440 && imac.px() > 3.6e6, `5K iMac: canvas ${imac.px()} pixels, not ${5120 * 2880}`);
check(open({ w: 1440, h: 900, dpr: 1 }).win.devicePixelRatio === 1, '1440x900: untouched');
check(open({ w: 1100, h: 619, dpr: 2 }).win.devicePixelRatio === 2, 'the landing page frame on a Retina screen: full sharpness');
check(open({ w: 3840, h: 2160, dpr: 1 }).px() <= 2560 * 1440, 'a 4K screen with no scaling is capped too');
check(open({ w: 393, h: 760, dpr: 3, ua: 'iPhone' }).win.devicePixelRatio === 1, 'phone: one canvas pixel per CSS pixel');

imac.on.webglcontextlost({ target: { width: 2560, height: 1440 }, stopImmediatePropagation() {}, preventDefault() {} });
check(imac.local.vvLite === '1' && /lighter/.test(imac.els.span.textContent) && /Longest stall/.test(imac.els.small.textContent), `lost graphics: says so and how ("${imac.els.small.textContent}")`);
let drew = 0; imac.win.requestAnimationFrame?.(() => { drew++; });
check(typeof imac.win.requestAnimationFrame === 'function' && imac.win.requestAnimationFrame() === 0 && !drew, 'lost graphics: the engine stops asking for frames');
const again = open({ w: 2560, h: 1440, dpr: 2, local: imac.local, session: imac.session });
check(again.win.vv.lite && again.px() <= 1600 * 900, `Try again: lighter, canvas ${again.px()} pixels`);
const crashed = open({ w: 393, h: 760, dpr: 3, ua: 'iPhone', session: { vvLive: '1' } });
check(crashed.local.vvLite === '1' && /memory/.test(crashed.els.b.textContent), 'a page the browser reloaded by itself says why and comes back lighter');
process.exit(bad ? 1 : 0);
