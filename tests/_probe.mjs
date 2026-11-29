import { chromium } from 'playwright';
const b = await chromium.launch({ channel: 'chrome' }); const p = await b.newPage({ viewport: { width: 1280, height: 720 } });
await p.goto(`http://localhost:8766/city.html?area=brookswood&at=${process.env.AT || '0,0'}`); await p.waitForFunction(() => !document.getElementById('load'), null, { timeout: 60000 }); await p.waitForTimeout(6000);
console.log(await p.evaluate(() => JSON.stringify({ cars: traffic.length, walkers: walkers.length, w0: walkers.slice(0, 4).map(w => [Math.round(w.g.position.x), Math.round(w.g.position.z)]), c0: traffic.slice(0, 4).map(c => [Math.round(c.g.position.x), Math.round(c.g.position.z), c.l.r.n]), me: [S.p.x, S.p.y] })));
await b.close();
