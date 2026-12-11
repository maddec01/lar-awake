// Writes svg/<variant>-{on,off}.svg (18 × 18 pt template images, black on transparent) from the geometry in
// index.html, so the page and the files can't drift. Run: node prototypes/menu-bar-icon/export.mjs
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';

const here = new URL('.', import.meta.url);
const html = readFileSync(new URL('index.html', here), 'utf8');
const GLYPHS = new Function(html.match(/<script id="glyphs">([\s\S]*?)<\/script>/)[1] + '\nreturn GLYPHS;')();
mkdirSync(new URL('svg/', here), { recursive: true });
for (const [key, glyph] of Object.entries(GLYPHS)) for (const [state, t] of [['off', 0], ['on', 1]])
  writeFileSync(new URL(`svg/${key}-${state}.svg`, here),
    `<svg xmlns="http://www.w3.org/2000/svg" width="18" height="18" viewBox="0 0 18 18">${glyph.draw(t, '#000')}</svg>\n`);
console.log(`wrote ${Object.keys(GLYPHS).length * 2} SVGs`);
