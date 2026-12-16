// Rendert icon.svg zu den drei Vorlagen (je 1024 px):
//   master/icon.png        ganzes Icon, ohne Transparenz
//   master/background.png  nur der Hintergrund
//   master/foreground.png  nur Fisch und Maßstriche, transparent, auf 2/3
//                          verkleinert (sichtbarer Bereich adaptiver Android-Icons)
// Aufruf: node tool/app_icon/render.js   (braucht Playwright mit Chromium)
// Danach: python3 tool/app_icon/generate.py
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

(async () => {
  const dir = __dirname;
  const svg = fs.readFileSync(path.join(dir, 'icon.svg'), 'utf8');
  fs.mkdirSync(path.join(dir, 'master'), { recursive: true });
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1024, height: 1024 }, deviceScaleFactor: 1 });
  const shot = async (name, css, transparent) => {
    await page.setContent(`<html><head><style>html,body{margin:0;background:transparent}${css}</style></head><body>${svg}</body></html>`);
    await page.screenshot({
      path: path.join(dir, 'master', name),
      clip: { x: 0, y: 0, width: 1024, height: 1024 },
      omitBackground: transparent,
    });
  };
  await shot('icon.png', '', false);
  await shot('background.png', '#foreground{display:none}', false);
  await shot('foreground.png', '#background{display:none} #foreground{transform:translate(512px,512px) scale(0.6667) translate(-512px,-512px)}', true);
  await browser.close();
})();
