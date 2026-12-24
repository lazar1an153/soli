// Renders the picture tile sets and the scenery behind them.
//   node build_styles.js <noto-emoji/3D/png/512> <riichi-mahjong-tiles/Black>
// Tile pictures: Noto Emoji (SIL OFL 1.1). Midnight faces: FluffyStuff (CC0).
// The backgrounds are drawn here from scratch.
const { chromium } = require('playwright');
const fs = require('fs'), path = require('path');
const [noto, black] = process.argv.slice(2);
const out = path.join(__dirname, '..', 'assets', 'styles');
const W = 320, H = 420;
// 34 kinds, then the picture used for every flower and for every season tile.
const SETS = {
  garden: ['#fbf8ea', '1f34e 1f350 1f34a 1f34b 1f34c 1f349 1f347 1f353 1f352 1f351 1f34d 1f965 1f95d 1f346 1f951 1f955 1f33d 1f336 1f966 1f344 1f330 1f33b 1f337 1f339 1f33c 1fab7 1f341 1f340 1f335 1f334 1f98b 1f41d 1f41e 1f40c 1f338 1f33a'],
  ocean: ['#f1fafc', '1f420 1f421 1f988 1f419 1f980 1f99e 1f990 1f991 1f40b 1f42c 1f422 1f9ad 1f427 1f41a 1fab8 1f30a 2693 26f5 1f6df 1f3dd 1f3d6 1f9a2 1f9a9 1f986 1f40a 1f9dc 1f531 1f48e 1f9ed 1f31e 1f308 2b50 1f319 1f965 1f379 1f6a2'],
  bakery: ['#fff8ec', '1f370 1f382 1f9c1 1f36a 1f369 1f36b 1f36c 1f36d 1f36e 1f36f 1f368 1f366 1f367 1f361 1f960 1f96e 1f95e 1f9c7 1f950 1f968 1f35e 1f9c0 1f355 1f354 1f363 1f364 1f371 1f35c 1f957 1f375 2615 1f9cb 1f9c3 1f353 1f352 1fad6'],
};
const img = (file, type) => `data:image/${type};base64,` + fs.readFileSync(file).toString('base64');
const cell = (inner, bg) => `<div style="position:relative;display:inline-block;width:${W}px;height:${H}px;overflow:hidden;background:${bg}">${inner}</div>`;

function scene(name) {
  // A small seeded generator keeps the pictures the same from run to run.
  let s = name.length * 7919 + name.charCodeAt(0);
  const r = (a = 0, b = 1) => { s = (s * 16807) % 2147483647; return a + (b - a) * s / 2147483647; };
  const X = 2048, Y = 1280;
  const many = (n, f) => Array.from({ length: n }, (_, i) => f(i)).join('');
  const wash = (n, colors, lo, hi, op) => `<g filter="url(#wash)">` + many(n, () =>
    `<ellipse cx="${r(-100, X + 100)}" cy="${r(-100, Y + 100)}" rx="${r(lo, hi)}" ry="${r(lo, hi) * .7}" fill="${colors[Math.floor(r(0, colors.length))]}" opacity="${r(op * .4, op)}"/>`) + '</g>';
  const edge = () => { const t = r(); return t < .25 ? [r(0, X), r(-20, 170)] : t < .5 ? [r(0, X), r(Y - 170, Y + 20)] : t < .75 ? [r(-20, 260), r(0, Y)] : [r(X - 260, X + 20), r(0, Y)]; };
  const leaf = (x, y, k, a, c, o) => `<path transform="translate(${x} ${y}) rotate(${a}) scale(${k})" d="M0 0C20 -26 62 -28 96 0C62 28 20 26 0 0Z" fill="${c}" opacity="${o}"/>`;
  const petal = (x, y, k, a, c, o) => `<path transform="translate(${x} ${y}) rotate(${a}) scale(${k})" d="M0 0C-16 -14 -15 -38 -5 -44L0 -38L5 -44C15 -38 16 -14 0 0Z" fill="${c}" opacity="${o}"/>`;
  const bloom = (x, y, k, a, c, o) => many(5, i => petal(x, y, k, a + i * 72, c, o)) + `<circle cx="${x}" cy="${y}" r="${5 * k}" fill="#f7d774" opacity="${o}"/>`;
  const parts = {
    garden: () => ['#6fa66b', '#38744f', wash(60, ['#a9d08e', '#4c8d5c', '#d7e6a0', '#2f6b4c'], 90, 330, .5)
      + many(110, () => { const [x, y] = edge(); return leaf(x, y, r(.8, 2.3), r(0, 360), ['#2f7a4c', '#8cc06e', '#bfdc85', '#1f5f41'][Math.floor(r(0, 4))], r(.45, .9)); })
      + many(16, () => { const [x, y] = edge(); return bloom(x, y, r(.6, 1.1), r(0, 72), ['#fff4f6', '#ffd9a8'][Math.floor(r(0, 2))], .95); })],
    ocean: () => ['#4fc0cf', '#0c4a78', wash(60, ['#8fe3df', '#1b7fa6', '#0f5d8c', '#c6f2e6'], 100, 340, .42)
      + many(26, i => { const y = i * 52 + r(-14, 14); return `<path d="M-20 ${y}` + many(12, k => ` q 90 ${r(-34, -12)} 180 0`) + `" fill="none" stroke="#e6fffb" stroke-width="${r(2, 7)}" opacity="${r(.06, .2)}" filter="url(#soft)"/>`; })
      + many(70, () => { const [x, y] = edge(), k = r(5, 30); return `<circle cx="${x}" cy="${y}" r="${k}" fill="#ffffff" fill-opacity=".1" stroke="#f2ffff" stroke-width="2" opacity="${r(.3, .75)}"/>`; })],
    blossom: () => ['#e9b7c6', '#9a6d95', wash(60, ['#f8dbe2', '#c98fb0', '#fbeee6', '#a57aa8'], 100, 320, .5)
      + `<g stroke="#5b3a45" fill="none" stroke-linecap="round" opacity=".75"><path d="M-20 190C260 120 420 170 640 40" stroke-width="20"/><path d="M250 138C330 210 420 220 500 290" stroke-width="10"/><path d="M2070 1050C1840 1130 1660 1080 1430 1250" stroke-width="20"/><path d="M1800 1108C1740 1010 1660 980 1590 920" stroke-width="10"/></g>`
      + many(46, i => { const t = r(), b = i % 2; return bloom((b ? 2050 - t * 620 : t * 640) + r(-60, 60), (b ? 1060 + t * 170 : 180 - t * 140) + r(-75, 75), r(.6, 1.35), r(0, 72), ['#fff1f4', '#ffd3df', '#f7a9c0'][Math.floor(r(0, 3))], .97); })
      + many(60, () => petal(r(0, X), r(0, Y), r(.3, .65), r(0, 360), '#fff0f4', r(.4, .85)))],
    midnight: () => ['#2b2a63', '#0a0e2a', wash(50, ['#4a3f8f', '#16225a', '#6b3f86', '#0d1740'], 110, 360, .45)
      + many(210, () => `<circle cx="${r(0, X)}" cy="${r(0, Y)}" r="${r(.8, 3.2)}" fill="#fff6d8" opacity="${r(.25, .95)}"/>`)
      + many(18, () => { const [x, y] = edge(), k = r(.6, 1.25); return `<g transform="translate(${x} ${y}) scale(${k})"><circle r="120" fill="url(#lamp)"/><rect x="-26" y="-34" width="52" height="68" rx="20" fill="#ff9d45"/><rect x="-14" y="-34" width="28" height="68" rx="12" fill="#ffd27a"/><rect x="-16" y="-41" width="32" height="9" rx="3" fill="#7c2f22"/><rect x="-16" y="32" width="32" height="9" rx="3" fill="#7c2f22"/></g>`; })],
    bakery: () => ['#d9a06a', '#8a5233', many(9, i => `<rect x="0" y="${i * 146}" width="${X}" height="142" fill="${['#c98d58', '#bd8050', '#d49a64', '#b67848'][i % 4]}"/>` + many(16, () => `<path d="M${r(-200, X)} ${i * 146 + r(12, 130)}q ${r(150, 400)} ${r(-9, 9)} ${r(400, 900)} 0" stroke="#7d4a2a" stroke-width="${r(1, 3.5)}" fill="none" opacity="${r(.12, .4)}"/>`))
      + wash(26, ['#f3c78d', '#7a452a'], 140, 380, .22)
      + many(120, () => { const [x, y] = edge(); return `<rect transform="translate(${x} ${y}) rotate(${r(0, 180)})" width="${r(16, 26)}" height="7" rx="3.5" fill="${['#ff8fab', '#ffe08a', '#8fd3c8', '#ffffff', '#b79cf0'][Math.floor(r(0, 5))]}" opacity=".9"/>`; })],
  };
  const [a, b, body] = parts[name]();
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${X}" height="${Y}"><defs>
    <radialGradient id="g" cx=".45" cy=".4" r=".8"><stop stop-color="${a}"/><stop offset="1" stop-color="${b}"/></radialGradient>
    <radialGradient id="lamp"><stop stop-color="#ffb860" stop-opacity=".55"/><stop offset="1" stop-color="#ffb860" stop-opacity="0"/></radialGradient>
    <radialGradient id="v" r=".78"><stop offset=".5" stop-opacity="0"/><stop offset="1" stop-opacity=".38"/></radialGradient>
    <filter id="soft"><feGaussianBlur stdDeviation="3"/></filter>
    <filter id="wash" x="-10%" y="-10%" width="120%" height="120%"><feTurbulence type="fractalNoise" baseFrequency=".006" numOctaves="4" seed="3"/><feDisplacementMap in="SourceGraphic" scale="190"/><feGaussianBlur stdDeviation="9"/></filter></defs>
    <rect width="100%" height="100%" fill="url(#g)"/>${body}<rect width="100%" height="100%" fill="url(#v)"/></svg>`;
}

(async () => {
  fs.mkdirSync(out, { recursive: true });
  const b = await chromium.launch();
  const p = await b.newPage({ viewport: { width: W * 8, height: H * 6 } });
  const sheet = async (name, bg, cells) => {
    await p.setViewportSize({ width: W * 8, height: H * 6 });
    await p.setContent(`<body style="margin:0;font-size:0;width:${W * 8}px;background:${bg}">${cells.join('')}`);
    await p.waitForFunction(() => [...document.images].every(i => i.complete));
    await p.screenshot({ path: path.join(out, name + '.png') });
  };
  for (const [name, [bg, list]] of Object.entries(SETS)) {
    const ids = list.split(' ');
    const at = i => i < 34 ? ids[i] : i < 38 ? ids[34] : ids[35];
    await sheet(name, bg, Array.from({ length: 42 }, (_, i) => cell(
      `<img src="${img(path.join(noto, `emoji_u${at(i)}.png`), 'png')}" style="position:absolute;left:17px;top:67px;width:286px;height:286px;filter:drop-shadow(0 5px 4px rgba(60,40,20,.28))">`, bg)));
  }
  const suits = ['Man', 'Sou', 'Pin'].flatMap(x => Array.from({ length: 9 }, (_, i) => x + (i + 1)));
  const kinds = [...suits, 'Ton', 'Nan', 'Shaa', 'Pei', 'Chun', 'Hatsu', 'Haku'];
  await sheet('midnight', '#171a24', Array.from({ length: 42 }, (_, i) => cell(i === 33
    ? '<div style="position:absolute;left:52px;top:62px;width:190px;height:270px;border:13px double #8fb7ff;border-radius:22px"></div>'
    : i < 34 ? `<img src="${img(path.join(black, kinds[i] + '.svg'), 'svg+xml')}" style="position:absolute;left:18px;top:21px;width:284px;height:378px">`
      : `<img src="${img(path.join(noto, `emoji_u${i < 38 ? '1f338' : '1f3ee'}.png`), 'png')}" style="position:absolute;left:30px;top:80px;width:260px;height:260px">`, '#171a24')));
  await p.setViewportSize({ width: 2048, height: 1280 });
  for (const name of ['garden', 'ocean', 'blossom', 'midnight', 'bakery']) {
    await p.setContent(`<body style="margin:0">${scene(name)}`);
    await p.screenshot({ path: path.join(out, name + '_table.jpg'), type: 'jpeg', quality: 84 });
  }
  await b.close();
})();
