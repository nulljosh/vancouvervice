// tools/web_boot.js on its own, in a pretend page: the canvas budget on each screen, coming back lighter after a crash,
// downloads that fail and are tried again, and the map handed over in pieces. Usage: node tests/web_boot.mjs
import { readFileSync } from 'node:fs';
import vm from 'node:vm';

const code = readFileSync(new URL('../tools/web_boot.js', import.meta.url), 'utf8');
let bad = 0;
const check = (ok, what) => { console.log(`${ok ? 'PASS' : 'FAIL'} ${what}`); if (!ok) bad++; };
const town = { origin: [49, -123], footprints: 'x', buildings: Array.from({ length: 4000 }, (_, i) => ({ p: [[i, 0], [i + 5, 0], [i + 5, 9], [i, 9]], h: 9 })), water: [[[-9000, -50], [9000, -50], [9000, -40]]], pois: [[10, 5, 'cafe', 'A'], [3000, 5, 'cafe', 'B']] };

const near = { ...town, buildings: town.buildings.slice(0, 900), x: 0, z: 0, reach: 900 };

function open({ w, h, dpr, ua = 'Mac', local = {}, session = {}, search = '', failures = 0 }) {
  const on = {}, says = [], asked = [], box = (o) => ({ getItem: (k) => o[k] ?? null, setItem: (k, v) => { o[k] = v; }, removeItem: (k) => { delete o[k]; } });
  const node = () => ({ style: {}, textContent: '', appendChild() {}, remove() {}, addEventListener() {}, firstChild: { style: {} }, lastChild: { style: {} } });
  const els = {}, el = (q) => (els[q] ??= node());
  class El { focus() {} } class Canvas extends El {}
  const fetch = async (url) => {
    asked.push(url); if (failures-- > 0) throw new Error('offline');
    const body = /areas/.test(url) ? '{"downtown":{}}' : /start/.test(url) ? JSON.stringify(near) : /maps\//.test(url) ? JSON.stringify(town) : 'x';
    return { ok: true, text: async () => body, arrayBuffer: async () => new ArrayBuffer(3) };
  };
  const win = { innerWidth: w, innerHeight: h, localStorage: box(local), sessionStorage: box(session), addEventListener: (n, f) => { on[n] = f; }, stop() {}, fetch, parent: { postMessage: (m) => says.push(m) } };
  Object.defineProperty(win, 'devicePixelRatio', { configurable: true, get: () => dpr });
  const doc = { hidden: false, body: node(), documentElement: node(), addEventListener() {}, querySelector: el, createElement: node, getElementById: () => null };
  vm.runInNewContext(code, { window: win, document: doc, navigator: { userAgent: ua, platform: 'MacIntel', maxTouchPoints: 0 }, location: { pathname: '/native/', search, origin: 'https://x' }, performance, requestAnimationFrame() {}, setTimeout: (f, ms) => { if (ms < 60000) setTimeout(f, 1); }, console: { log() {} }, HTMLElement: El, HTMLCanvasElement: Canvas, engine: { copyToFS() {} } });
  return { win, on, els, local, session, says, asked, px: () => Math.floor(w * win.devicePixelRatio) * Math.floor(h * win.devicePixelRatio) };
}
const settle = () => new Promise((ok) => setTimeout(ok, 60));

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
check(imac.says.some((m) => m.vv === 'error' && m.why === 'memory'), 'lost graphics: the page around it hears');
const again = open({ w: 2560, h: 1440, dpr: 2, local: imac.local, session: imac.session });
check(again.win.vv.lite && again.px() <= 1600 * 900, `Try again: lighter, canvas ${again.px()} pixels`);
const crashed = open({ w: 393, h: 760, dpr: 3, ua: 'iPhone', session: { vvLive: '1' } });
check(crashed.local.vvLite === '1' && /memory/.test(crashed.els.b.textContent), 'a page the browser reloaded by itself says why and comes back lighter');

const p = open({ w: 1440, h: 900, dpr: 1, search: '?play=1' }); await settle();
check(p.asked.every((u) => !/pck/.test(u) || /^index/.test(u)) && p.win.vv.play && !p.win.vv.awake && p.asked.some((u) => /^index\.wasm\?v=/.test(u)) && p.asked.some((u) => /maps\/downtown\.start\.json\?v=/.test(u)) && !p.asked.some((u) => /downtown\.json/.test(u)), 'the engine, its data and the start map download at once, by version, and nothing else');
const soon = JSON.parse(p.win.vvMaps.cut('downtown', 0, 0, 500, 1000, 1000));
check(soon.part && soon.buildings.length === 500, 'a new game starts from the start map alone');
check(p.win.vvMaps.cut('downtown', 2000, 0, 500, 1000, 1000) === '', 'a hero somewhere else waits for the whole map'); await settle();
check(p.asked.some((u) => /downtown\.json\?v=/.test(u)) && JSON.parse(p.win.vvMaps.cut('downtown', 2000, 0, 500, 1000, 1000)).buildings.length > 900, 'and gets his own streets from it');
const start = JSON.parse(p.win.vvMaps.cut('downtown', 0, 0, 500, 1000, 1000)), further = JSON.parse(p.win.vvMaps.cut('downtown', 0, 0, 500, 60000, 1000));
check(start.part && start.reach === 500 && start.buildings.length === 500 && start.water.length === 1 && start.pois.length === 1, `the streets round a spot (${start.buildings.length} of ${town.buildings.length} buildings)`);
check(further.reach > 500 && further.buildings.length > 500 && further.buildings.length < 4000, `further out where there is room for it (${Math.round(further.reach)} m)`);
const whole = { }; let n = 0;
for (;;) { const piece = JSON.parse(p.win.vvMaps.piece('downtown', n)); if (!Object.keys(piece).length) break; n++; for (const k in piece) whole[k] = Array.isArray(whole[k]) && k !== 'origin' ? whole[k].concat(piece[k]) : piece[k]; }
check(n > 1 && JSON.stringify(whole) === JSON.stringify(town), `the rest arrives in ${n} pieces and is the same map`);
const off = open({ w: 1440, h: 900, dpr: 1, failures: 6 }); await settle(); await settle();
check(off.win.vvMaps.areas() !== '' && off.asked.length > 6, 'a download that fails is tried again until it comes');
process.exit(bad ? 1 : 0);
