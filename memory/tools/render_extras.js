// Renders the SVGs from build_extras.py:  node render_extras.js <svg folder>
const path = require('path');
const { chromium } = require('playwright');
(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1100, height: 1100 } });
  for (const [name, out] of [['emblem', 'assets/emblem.png'], ['bush', 'assets/bush.png'], ['icon', 'icon.png']]) {
    const svg = require('fs').readFileSync(path.join(process.argv[2], name + '.svg'), 'utf8');
    await page.setContent('<style>*{margin:0}svg{display:block}</style>' + svg);
    await page.locator('svg').first().screenshot({ path: path.join(__dirname, '..', out), omitBackground: true });
  }
  await browser.close();
})();
