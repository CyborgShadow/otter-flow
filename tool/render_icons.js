// Renders build/icons/*.svg to the PNG icons the web, Android and iOS builds use.
// node tool/render_icons.js   (needs Playwright with Chromium)
const { chromium } = require('playwright');
const fs = require('fs');
const out = [
  ['icon.svg', 'web/icons/Icon-192.png', 192], ['icon.svg', 'web/icons/Icon-512.png', 512],
  ['icon.svg', 'web/icons/Icon-180.png', 180], ['icon-round.svg', 'web/favicon.png', 64],
  ['maskable.svg', 'web/icons/Icon-maskable-192.png', 192], ['maskable.svg', 'web/icons/Icon-maskable-512.png', 512],
  ['icon.svg', 'assets/icon/icon.png', 1024], ['foreground.svg', 'assets/icon/foreground.png', 1024],
];
(async () => {
  const b = await chromium.launch();
  for (const [src, dst, px] of out) {
    const p = await b.newPage({ viewport: { width: px, height: px } });
    const svg = fs.readFileSync('build/icons/' + src, 'utf8');
    await p.setContent(`<html><body style="margin:0">${svg.replace('<svg ', `<svg width="${px}" height="${px}" `)}</body></html>`);
    fs.mkdirSync(require('path').dirname(dst), { recursive: true });
    await p.screenshot({ path: dst, omitBackground: true });
    await p.close();
  }
  await b.close();
})();
