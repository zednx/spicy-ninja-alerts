// tools/preview/render.js: draws a scene from tools/preview/scene.lua in Chromium and saves a
// screenshot (needs Playwright). shot.js runs both steps; serve.js shows scenes in your browser.
//   node tools/preview/render.js <scene.json> <out.png> [--crop=x,y,w,h]
const fs = require('fs'), path = require('path'), { pathToFileURL } = require('url');
const C = require('./common');

// Every image under Media as PNG, for file:// pages
function convertAll(dir = path.join(C.addon, 'Media'), rel = '') {
  for (const d of fs.readdirSync(dir, { withFileTypes: true })) {
    const name = d.name.toLowerCase();
    if (d.isDirectory()) convertAll(path.join(dir, d.name), rel + name + '/');
    else if (name.endsWith('.tga')) C.mediaPng(rel + name.slice(0, -4));
  }
}

function fileUrl(kind, name) {
  if (kind === 'media') return pathToFileURL(path.join(C.cache, 'media')).href + '/%s.png';
  if (kind === 'font') return pathToFileURL(path.join(C.addon, 'Media', 'Fonts', name)).href;
  if (kind === 'wowfont') return pathToFileURL(C.wowFonts()[name].file).href;
}

async function render(scene, outFile, crop) {
  convertAll();
  fs.mkdirSync(C.cache, { recursive: true });
  const html = path.join(C.cache, 'page.html');
  fs.writeFileSync(html, C.pageHtml(scene, fileUrl));
  // Playwright if you have it; else puppeteer-core with @sparticuz/chromium (what the cloud box uses)
  let browser, tab;
  try {
    const { chromium } = require('playwright');
    browser = await chromium.launch({ args: ['--allow-file-access-from-files'] });
    tab = await browser.newPage({ viewport: { width: scene.width, height: scene.height }, deviceScaleFactor: 2 });
  } catch (e) {
    const puppeteer = require('puppeteer-core'); let Chromium = require('@sparticuz/chromium'); Chromium = Chromium.default || Chromium;
    browser = await puppeteer.launch({ args: [...Chromium.args, '--allow-file-access-from-files'], executablePath: await Chromium.executablePath(), headless: true });
    tab = await browser.newPage();
    await tab.setViewport({ width: scene.width, height: scene.height, deviceScaleFactor: 2 });
  }
  tab.on('pageerror', e => console.error('page error:', e.message));
  await tab.goto(pathToFileURL(html).href);
  await tab.waitForFunction(() => document.body.dataset.done === '1');
  await new Promise(r => setTimeout(r, 900)); // (the images and masks load after the layout)
  await tab.screenshot({ path: outFile, clip: crop || { x: 0, y: 0, width: scene.width, height: scene.height } });
  await browser.close();
  console.log('saved', outFile);
}
module.exports = { render };

if (require.main === module) {
  const [sceneFile, outFile] = process.argv.slice(2);
  const cropArg = (process.argv.find(a => a.startsWith('--crop=')) || '').slice(7);
  if (!sceneFile || !outFile) { console.error('usage: render.js scene.json out.png [--crop=x,y,w,h]'); process.exit(1); }
  const crop = cropArg ? (([x, y, width, height]) => ({ x, y, width, height }))(cropArg.split(',').map(Number)) : undefined;
  render(JSON.parse(fs.readFileSync(sceneFile, 'utf8')), outFile, crop);
}
