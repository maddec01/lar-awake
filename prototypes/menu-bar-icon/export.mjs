// Writes svg/<variant>-{on,off}.svg (18 × 18 pt template images, black on transparent) from the geometry in
// index.html, so the page and the files can't drift. SVGs of variants no longer on the page are removed.
// Run: node prototypes/menu-bar-icon/export.mjs
import { readFileSync, writeFileSync, mkdirSync, readdirSync, rmSync } from 'node:fs';

const here = new URL('.', import.meta.url);
const html = readFileSync(new URL('index.html', here), 'utf8');
const GLYPHS = new Function(html.match(/<script id="glyphs">([\s\S]*?)<\/script>/)[1] + '\nreturn GLYPHS;')();
const dir = new URL('svg/', here);
mkdirSync(dir, { recursive: true });
const wanted = new Set(Object.keys(GLYPHS).flatMap((key) => [`${key}-off.svg`, `${key}-on.svg`]));
for (const f of readdirSync(dir)) if (f.endsWith('.svg') && !wanted.has(f)) rmSync(new URL(f, dir));
for (const [key, glyph] of Object.entries(GLYPHS)) for (const [state, t] of [['off', 0], ['on', 1]])
  writeFileSync(new URL(`svg/${key}-${state}.svg`, here),
    `<svg xmlns="http://www.w3.org/2000/svg" width="18" height="18" viewBox="0 0 18 18">${glyph.draw(t, '#000')}</svg>\n`);
console.log(`wrote ${wanted.size} SVGs`);
