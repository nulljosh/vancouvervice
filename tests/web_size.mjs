// What the browser game costs to download, against a budget: the build fails if it gets big again.
// Usage: node tests/web_size.mjs BUILD_DIR   (also writes index.wasm.br, the compressed engine that worker.js serves)
import { readFileSync, writeFileSync, existsSync } from 'node:fs';
import { brotliCompressSync, constants as Z } from 'node:zlib';
import { join } from 'node:path';

const dir = process.argv[2], MB = 1e6, br = (b, q) => brotliCompressSync(b, { params: { [Z.BROTLI_PARAM_QUALITY]: q, [Z.BROTLI_PARAM_SIZE_HINT]: b.length, [Z.BROTLI_PARAM_LGWIN]: 24 } });
const file = (f) => readFileSync(join(dir, f));
if (!existsSync(join(dir, 'index.wasm.br'))) writeFileSync(join(dir, 'index.wasm.br'), br(file('index.wasm'), 11));
const size = {
  engine: file('index.wasm.br').length, 'engine script': br(file('index.js'), 5).length, 'first pack': file('index.pck').length,
  'start map (desktop)': br(file('maps/downtown.start.json'), 5).length, 'start map (phone)': br(file('maps/lonsdale.json'), 5).length,
  'late: the rest of downtown': br(file('maps/downtown.json'), 5).length,
  'late: street': file('street.pck').length, 'late: heroes': file('heroes.pck').length, 'late: art': file('art.pck').length, 'late: music': file('music.pck').length };
console.table(Object.fromEntries(Object.entries(size).map(([k, v]) => [k, `${(v / MB).toFixed(2)} MB`])));
const shared = size.engine + size['engine script'] + size['first pack'], late = Object.keys(size).filter((k) => k.startsWith('late')).reduce((n, k) => n + size[k], 0);
let bad = false;
const check = (n, max, what) => { const ok = n <= max * MB; console.log(`${ok ? 'PASS' : 'FAIL'} ${what}: ${(n / MB).toFixed(1)} MB (budget ${max} MB)`); bad ||= !ok; };
check(shared + size['start map (desktop)'], 17, 'desktop, to be in the street');
check(shared + size['start map (phone)'], 17, 'phone, to be in the street');
check(late, 24, 'the rest, fetched while you play');
for (const f of ['index.pck', 'index.wasm.br', 'street.pck', 'heroes.pck', 'art.pck', 'music.pck']) if (file(f).length > 24 * MB) { console.log(`FAIL ${f} is over Cloudflare's 25 MB a file`); bad = true; }
process.exit(bad ? 1 : 0);
