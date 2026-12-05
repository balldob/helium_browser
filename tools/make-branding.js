#!/usr/bin/env node
// Renders every image in branding/hydrogen from assets/hydrogen.svg.
// Usage: node tools/make-branding.js   (needs Playwright + Chromium, and ImageMagick for .ico/.bmp)
'use strict';

const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');
const { chromium } = require('playwright');

const ROOT = path.resolve(__dirname, '..');
const BRAND = path.join(ROOT, 'branding', 'hydrogen');
const LOGO = fs.readFileSync(path.join(ROOT, 'assets', 'hydrogen.svg'), 'utf8');
// Private-browsing variant: violet "plasma" glow instead of ice blue.
const PRIVATE_LOGO = LOGO
  .replace('#bff0ff', '#e7d6ff').replace('#5cc8ff', '#b28cff').replace('#3d6bff', '#ff5cd6')
  .replace('stop-color="#5cc8ff" stop-opacity=".28"', 'stop-color="#b28cff" stop-opacity=".28"');

const NAVY = '#070b14';
const FONT = "'Segoe UI', 'Helvetica Neue', Arial, sans-serif";

const sized = (svg, w, h) => svg.replace('<svg ', `<svg width="${w}" height="${h}" `);

// Square icon filling the whole canvas.
const icon = (svg) => (w, h) => `<body style="margin:0;background:transparent">${sized(svg, w, h)}</body>`;

// Logo centred on a navy canvas, optionally with the "Hydrogen" wordmark.
const banner = (svg, { scale = 0.6, wordmark = false, bg = NAVY } = {}) => (w, h) => {
  const s = Math.round(Math.min(w, h) * scale);
  const word = wordmark
    ? `<div style="font:700 ${Math.round(s * 0.42)}px ${FONT};color:#e6f1ff;letter-spacing:-.02em">Hydrogen</div>`
    : '';
  return `<body style="margin:0;width:${w}px;height:${h}px;background:${bg};display:flex;align-items:center;justify-content:center;gap:${Math.round(s * 0.2)}px;
    ${bg === 'transparent' ? '' : 'background-image:radial-gradient(circle at 30% 0%, rgba(92,200,255,.18), transparent 60%)'}">${sized(svg, s, s)}${word}</body>`;
};

// [file, width, height, renderer]
const PNGS = [
  ...[16, 22, 24, 32, 48, 64, 128, 256].map((n) => [`default${n}.png`, n, n, icon(LOGO)]),
  ['content/about-logo.png', 192, 192, icon(LOGO)],
  ['content/about-logo@2x.png', 384, 384, icon(LOGO)],
  ['content/about-logo-private.png', 192, 192, icon(PRIVATE_LOGO)],
  ['content/about-logo-private@2x.png', 384, 384, icon(PRIVATE_LOGO)],
  ['content/about.png', 300, 236, banner(LOGO, { scale: 0.7 })],
  ['VisualElements_70.png', 142, 142, banner(LOGO, { scale: 0.7, bg: 'transparent' })],
  ['VisualElements_150.png', 300, 300, banner(LOGO, { scale: 0.5, bg: 'transparent' })],
  ['PrivateBrowsing_70.png', 142, 142, banner(PRIVATE_LOGO, { scale: 0.7, bg: 'transparent' })],
  ['PrivateBrowsing_150.png', 300, 300, banner(PRIVATE_LOGO, { scale: 0.5, bg: 'transparent' })],
  ['background.png', 1440, 880, banner(LOGO, { scale: 0.3, wordmark: true })],
  ['msix/Assets/Document44x44.png', 44, 44, icon(LOGO)],
  ['msix/Assets/LargeTile.scale-200.png', 620, 620, banner(LOGO, { scale: 0.5, bg: 'transparent' })],
  ['msix/Assets/MedTile.scale-200.png', 300, 300, banner(LOGO, { scale: 0.5, bg: 'transparent' })],
  ['msix/Assets/SmallTile.scale-200.png', 142, 142, banner(LOGO, { scale: 0.7, bg: 'transparent' })],
  ['msix/Assets/Square150x150Logo.scale-200.png', 300, 300, banner(LOGO, { scale: 0.5, bg: 'transparent' })],
  ['msix/Assets/Square44x44Logo.altform-lightunplated_targetsize-256.png', 256, 256, icon(LOGO)],
  ['msix/Assets/Square44x44Logo.altform-unplated_targetsize-256.png', 256, 256, icon(LOGO)],
  ['msix/Assets/Square44x44Logo.scale-200.png', 88, 88, icon(LOGO)],
  ['msix/Assets/Square44x44Logo.targetsize-256.png', 256, 256, icon(LOGO)],
  ['msix/Assets/StoreLogo.scale-200.png', 100, 100, icon(LOGO)],
  ['msix/Assets/Wide310x150Logo.scale-200.png', 620, 300, banner(LOGO, { scale: 0.5, wordmark: true, bg: 'transparent' })],
  // Rendered to PNG, then converted below.
  ['stubinstaller/bgstub.png', 1344, 822, banner(LOGO, { scale: 0.3, wordmark: true })],
  ['wizHeader.png', 150, 57, banner(LOGO, { scale: 0.8 })],
  ['wizWatermark.png', 164, 314, banner(LOGO, { scale: 0.6 })],
];

const WORDMARK = (fill) => `<!-- Hydrogen wordmark -->
<svg xmlns="http://www.w3.org/2000/svg" ${fill} viewBox="0 0 372 99">
  <text x="186" y="74" text-anchor="middle" font-family="${FONT.replace(/'/g, '&apos;')}" font-size="80" font-weight="700" letter-spacing="-2">Hydrogen</text>
</svg>
`;

function magick(...args) {
  execFileSync('convert', args, { stdio: 'inherit' });
}

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage();
  for (const [file, w, h, render] of PNGS) {
    await page.setViewportSize({ width: w, height: h });
    await page.setContent(render(w, h));
    const out = path.join(BRAND, file);
    fs.mkdirSync(path.dirname(out), { recursive: true });
    await page.screenshot({ path: out, omitBackground: true });
  }
  // Extra sizes for .ico files.
  const tmp = fs.mkdtempSync(path.join(require('os').tmpdir(), 'hydrogen-ico-'));
  for (const [name, svg] of [['logo', LOGO], ['private', PRIVATE_LOGO]]) {
    for (const n of [16, 32, 48, 64, 256]) {
      await page.setViewportSize({ width: n, height: n });
      await page.setContent(icon(svg)(n, n));
      await page.screenshot({ path: path.join(tmp, `${name}-${n}.png`), omitBackground: true });
    }
  }
  await browser.close();

  const ico = (name, sizes, out) => magick(...sizes.map((n) => path.join(tmp, `${name}-${n}.png`)), path.join(BRAND, out));
  ico('logo', [16, 32, 48, 256], 'firefox.ico');
  ico('logo', [16, 32, 48, 64], 'firefox64.ico');
  ico('logo', [16, 32, 48, 256], 'document.ico');
  ico('private', [256], 'pbmode.ico');

  // Windows installer artwork must be 24-bit BMP / JPEG.
  const bmp = (src, out, flop) =>
    magick(path.join(BRAND, src), ...(flop ? ['-flop'] : []), '-background', NAVY, '-flatten', '-type', 'TrueColor', `BMP3:${path.join(BRAND, out)}`);
  bmp('wizHeader.png', 'wizHeader.bmp', false);
  bmp('wizHeader.png', 'wizHeaderRTL.bmp', true);
  bmp('wizWatermark.png', 'wizWatermark.bmp', false);
  magick(path.join(BRAND, 'stubinstaller/bgstub.png'), '-quality', '92', path.join(BRAND, 'stubinstaller/bgstub.jpg'));
  for (const f of ['wizHeader.png', 'wizWatermark.png', 'stubinstaller/bgstub.png']) fs.unlinkSync(path.join(BRAND, f));

  // Vector logos and wordmarks used by the About dialog and other pages.
  fs.writeFileSync(path.join(BRAND, 'content/about-logo.svg'), LOGO);
  fs.writeFileSync(path.join(BRAND, 'content/about-wordmark.svg'), WORDMARK('fill="context-fill #0d1a2b"'));
  fs.writeFileSync(path.join(BRAND, 'content/firefox-wordmark.svg'), WORDMARK('fill="context-fill #0d1a2b"'));

  fs.rmSync(tmp, { recursive: true, force: true });
  console.log(`rendered ${PNGS.length} images, 4 icons and installer art into ${path.relative(ROOT, BRAND)}`);
})();
