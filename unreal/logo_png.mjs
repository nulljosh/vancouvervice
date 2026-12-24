// Run: node unreal/logo_png.mjs. Renders the hoodie's chest logo to a see-through PNG (Blender and Unreal can't read the SVG).
import { chromium } from 'playwright';
import { fileURLToPath } from 'node:url';
import { readFile } from 'node:fs/promises';

const svg = await readFile(new URL('./assets/gastown_polo.svg', import.meta.url), 'utf8');
const png = fileURLToPath(new URL('./assets/gastown_polo.png', import.meta.url));
const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 512, height: 512 }, deviceScaleFactor: 2 });
await page.setContent(`<style>body{margin:0}svg{display:block;width:512px;height:512px}</style>${svg}`);
await page.screenshot({ path: png, omitBackground: true });
await browser.close();
console.log(png);
