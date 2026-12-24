// Renders the 42 tile faces (SVG by Cangjie6 and others, CC BY-SA 4.0) into
// the two atlases the game uses: plain, and with corner numbers and letters.
//   node build_faces.js <folder of 1F000.svg .. 1F029.svg>
const { chromium } = require('playwright');
const fs = require('fs'), path = require('path');
const src = process.argv[2], out = path.join(__dirname, '..', 'assets', 'tiles');
const W = 320, H = 420, COLS = 8, ROWS = 6;
// Game order: characters, bamboo, circles, winds, dragons, flowers, seasons.
const cps = [];
for (let i = 0; i < 27; i++) cps.push(0x1F007 + i);
for (let i = 0; i < 7; i++) cps.push(0x1F000 + i);
for (let i = 0; i < 8; i++) cps.push(0x1F022 + i);
const label = i => i < 27 ? String(i % 9 + 1) : i < 31 ? 'ESWN'[i - 27] : i < 34 ? ['R', 'G', ''][i - 31] : '';
// The originals draw a whole tile at an angle. Hide its body, crop to the face.
const BODY = ['rect4031', 'rect3767', 'rect3861', 'rect3765', 'rect3008', 'path3932', 'path3936', 'path3882'];
function face(cp) {
  let s = fs.readFileSync(path.join(src, cp.toString(16).toUpperCase() + '.svg'), 'utf8');
  s = s.replace(/viewBox="[^"]*"/, 'viewBox="-178.7 346.5 149.4 189.3"')
       .replace(/<\/style>/, BODY.map(b => '#' + b).join(',') + '{display:none}</style>')
       .replace(/ id="svg2985" x="0" y="0"/, ' width="149.4" height="189.3"');
  return 'data:image/svg+xml;base64,' + Buffer.from(s).toString('base64');
}
(async () => {
  const b = await chromium.launch();
  const p = await b.newPage({ viewport: { width: W * COLS, height: H * ROWS } });
  for (const big of [false, true]) {
    const cells = cps.map((cp, i) => {
      const L = big ? label(i) : '';
      const box = L ? 'left:64px;top:62px;width:244px;height:346px' : 'left:14px;top:14px;width:292px;height:392px';
      return `<div class=c><img src="${face(cp)}" style="${box}">${L ? `<b>${L}</b>` : ''}</div>`;
    }).join('');
    await p.setContent(`<style>body{margin:0;background:#f6f0de;width:${W * COLS}px;font-size:0}
      .c{position:relative;display:inline-block;width:${W}px;height:${H}px;overflow:hidden}
      img{position:absolute;object-fit:contain}
      b{position:absolute;left:20px;top:6px;font:700 84px Arial,sans-serif;color:#2b2b2b}</style>${cells}`);
    await p.waitForFunction(() => [...document.images].every(i => i.complete && i.naturalWidth));
    await p.screenshot({ path: path.join(out, big ? 'faces_labels.png' : 'faces.png') });
  }
  await b.close();
})();
