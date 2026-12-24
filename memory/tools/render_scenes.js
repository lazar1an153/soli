// Renders the SVG landscapes from build_scenes.py with Chromium (Playwright).
//   node render_scenes.js <svg folder>
// Writes the middle square to assets/scenes for cards, and the full width to
// assets/wide for the places used as a backdrop.
const fs = require('fs'), path = require('path');
const { chromium } = require('playwright');

const WIDE = ['savanna', 'meadow', 'mountains', 'gum_forest', 'outback'];
const root = path.join(__dirname, '..', 'assets');

(async () => {
  const from = process.argv[2];
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1600, height: 1000 } });
  for (const file of fs.readdirSync(from).filter((f) => f.endsWith('.svg'))) {
    const name = path.basename(file, '.svg');
    const svg = fs.readFileSync(path.join(from, file), 'utf8');
    for (const wide of WIDE.includes(name) ? [false, true] : [false]) {
      const [w, h, box] = wide ? [1600, 1000, '0 0 1600 1000'] : [420, 420, '300 0 1000 1000'];
      await page.setContent(`<style>*{margin:0}svg{display:block;width:${w}px;height:${h}px}</style>` + svg.replace(/viewBox="[^"]*"/, `viewBox="${box}"`));
      const out = path.join(root, wide ? 'wide' : 'scenes', name + (wide ? '.jpg' : '.png'));
      await page.screenshot({ path: out, clip: { x: 0, y: 0, width: w, height: h }, ...(wide ? { type: 'jpeg', quality: 90 } : {}) });
    }
  }
  await browser.close();
})();
