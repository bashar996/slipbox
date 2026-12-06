// Renders source/*.svg into the app's icon set (Slipbox/Resources/Assets.xcassets/AppIcon.appiconset) at 1024 px. The light icon is flattened afterwards
// (App Store icons must have no alpha channel): see README.md.
// Usage: node render.cjs   (needs playwright-core; set CHROMIUM_PATH if it can't find a browser)
const { chromium } = require(process.env.PLAYWRIGHT_CORE || 'playwright-core');
const fs = require('fs'), path = require('path');
(async () => {
  const b = await chromium.launch(process.env.CHROMIUM_PATH ? { executablePath: process.env.CHROMIUM_PATH } : {});
  const page = await b.newPage({ viewport: { width: 1024, height: 1024 } });
  for (const name of ['AppIcon', 'AppIcon-Dark', 'AppIcon-Tinted']) {
    const svg = fs.readFileSync(path.join(__dirname, 'source', name + '.svg'), 'utf8');
    await page.setContent(`<html><body style="margin:0;background:transparent">${svg}</body></html>`);
    await page.locator('svg').screenshot({ path: path.join(__dirname, '..', 'Slipbox', 'Slipbox', 'Resources', 'Assets.xcassets', 'AppIcon.appiconset', name + '.png'), omitBackground: true });
  }
  await b.close();
})();
