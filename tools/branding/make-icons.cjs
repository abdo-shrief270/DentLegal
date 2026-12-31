// Generates the DentLegal and Dental Consent app icons, splash logos and web favicons from one drawing.
//
// Usage (from the repo root):  node tools/branding/make-icons.cjs
// Needs Playwright with Chromium (require('playwright')) to render the PNGs, and python3 with Pillow to drop the alpha
// channel from the opaque icons (App Store Connect rejects icons with transparency). Then regenerate the platform files
// from each app directory: dart run flutter_launcher_icons && dart run flutter_native_splash:create
const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');

const ROOT = path.resolve(__dirname, '..', '..');

// The tooth, drawn in a 1024 box, centred on (512, 505).
const TOOTH =
  'M512 300 C470 270 430 250 380 250 C300 250 250 310 250 395 C250 455 272 498 288 548 C306 606 312 760 365 760 ' +
  'C412 760 414 668 438 618 C452 590 470 576 512 576 C554 576 572 590 586 618 C610 668 612 760 659 760 ' +
  'C712 760 718 606 736 548 C752 498 774 455 774 395 C774 310 724 250 644 250 C594 250 554 270 512 300 Z';

// Scales of justice: post, base, beam, hangers, two pans and the knob on top.
function scales(color, { w = 24, cx = 512, top = 345, beam = 405, span = 112, panY = 478 } = {}) {
  const l = cx - span;
  const r = cx + span;
  return (
    `<g fill="none" stroke="${color}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round">` +
    `<path d="M${cx} ${top}V${panY + 30}M${cx - 60} ${panY + 30}H${cx + 60}M${l} ${beam}H${r}"/>` +
    `<path d="M${l} ${beam}L${l - 42} ${panY}M${l} ${beam}L${l + 42} ${panY}M${r} ${beam}L${r - 42} ${panY}M${r} ${beam}L${r + 42} ${panY}"/></g>` +
    `<path d="M${l - 56} ${panY}H${l + 56}A56 40 0 0 1 ${l - 56} ${panY}ZM${r - 56} ${panY}H${r + 56}A56 40 0 0 1 ${r - 56} ${panY}Z" fill="${color}"/>` +
    `<circle cx="${cx}" cy="${top - 4}" r="${w}" fill="${color}"/>`
  );
}

const tooth = (fill, transform = '') => `<path d="${TOOTH}" fill="${fill}"${transform ? ` transform="${transform}"` : ''}/>`;
const SIGNATURE = (color) =>
  `<path d="M372 668c26-44 50-50 62-14 10 30 30 34 52 4 20-28 40-30 54-6 14 22 36 24 92-6" fill="none" stroke="${color}" ` +
  'stroke-width="22" stroke-linecap="round" stroke-linejoin="round"/>';

// Each app: background gradient, the white base shape, and the emblem cut into it (painted in `ink` on the full icon,
// cut out as real transparency on the single-colour layers).
const APPS = {
  mobile: {
    gradient: ['#19A98F', '#0A5A4F'],
    ink: '#0E7466',
    base: () => tooth('#fff'),
    emblem: (c) => scales(c),
  },
  consent: {
    gradient: ['#5D69EA', '#29308C'],
    ink: '#3A43B5',
    base: () => '<rect x="292" y="208" width="440" height="584" rx="64" fill="#fff"/>',
    emblem: (c) => tooth(c, 'translate(0 -78) translate(512 505) scale(.55) translate(-512 -505)') + SIGNATURE(c),
  },
};

const svg = (size, defs, body) =>
  `<svg xmlns="http://www.w3.org/2000/svg" width="${size}" height="${size}" viewBox="0 0 ${size} ${size}"><defs>${defs}</defs>${body}</svg>\n`;
const gradient = ([a, b], id = 'bg') =>
  `<linearGradient id="${id}" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="${a}"/><stop offset="1" stop-color="${b}"/></linearGradient>`;
const GLOW =
  '<radialGradient id="gl" cx="0.3" cy="0.2" r="0.8"><stop offset="0" stop-color="#fff" stop-opacity=".18"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient>';
const SHADOW =
  '<filter id="sh" x="-20%" y="-20%" width="140%" height="140%"><feDropShadow dx="0" dy="14" stdDeviation="18" flood-color="#000" flood-opacity=".22"/></filter>';

// The full-colour artwork in the 1024 box (no outer <svg>), reused by the icon and the splash logo.
const artwork = (app) =>
  '<rect width="1024" height="1024" fill="url(#bg)"/><rect width="1024" height="1024" fill="url(#gl)"/>' +
  `<g filter="url(#sh)">${app.base()}</g>${app.emblem(app.ink)}`;

// The white glyph alone with the emblem as a hole, scaled `s` around the centre.
const glyph = (app, s, id) =>
  `<mask id="${id}" maskUnits="userSpaceOnUse" x="0" y="0" width="1024" height="1024"><rect width="1024" height="1024" fill="#fff"/>${app.emblem('#000')}</mask>` +
  `<g transform="translate(512 512) scale(${s}) translate(-512 -505)"><g mask="url(#${id})">${app.base()}</g></g>`;

function files(app) {
  return {
    'icon.svg': [svg(1024, gradient(app.gradient) + GLOW + SHADOW, artwork(app)), 1024, true],
    'icon_background.svg': [svg(1024, gradient(app.gradient), '<rect width="1024" height="1024" fill="url(#bg)"/>'), 1024, true],
    // Android insets the adaptive layer and masks it to a circle or squircle: keep the glyph inside the 66/108 safe zone.
    'icon_adaptive.svg': [svg(1024, '', glyph(app, 0.82, 'ma')), 1024, false],
    // Android 12+ splash: the icon is cropped to a circle of 2/3 of the image.
    'icon_foreground.svg': [svg(1024, '', glyph(app, 0.62, 'mf')), 1024, false],
    'splash_logo.svg': [
      svg(
        768,
        gradient(app.gradient) + GLOW + SHADOW + '<clipPath id="r"><rect width="1024" height="1024" rx="286"/></clipPath>',
        `<g transform="translate(144 144) scale(0.46875)"><g clip-path="url(#r)">${artwork(app)}</g></g>`,
      ),
      768,
      false,
    ],
  };
}

// Web favicons: the full icon in a rounded square (the site and the admin portal use the DentLegal mark).
const favicon = (app) =>
  svg(1024, gradient(app.gradient) + GLOW + SHADOW + '<clipPath id="r"><rect width="1024" height="1024" rx="232"/></clipPath>', `<g clip-path="url(#r)">${artwork(app)}</g>`).replace(
    'width="1024" height="1024" viewBox',
    'viewBox',
  );

async function main() {
  const { chromium } = require('playwright');
  const browser = await chromium.launch();
  const page = await browser.newPage();
  const opaque = [];
  for (const [dir, app] of Object.entries(APPS)) {
    for (const [name, [content, size, solid]] of Object.entries(files(app))) {
      const svgPath = path.join(ROOT, 'apps', dir, 'assets', 'branding', name);
      fs.writeFileSync(svgPath, content);
      await page.setViewportSize({ width: size, height: size });
      await page.setContent(`<html><body style="margin:0;background:transparent">${content}</body></html>`);
      const png = svgPath.replace(/\.svg$/, '.png');
      await page.screenshot({ path: png, omitBackground: !solid, clip: { x: 0, y: 0, width: size, height: size } });
      if (solid) opaque.push(png);
      console.log(path.relative(ROOT, png));
    }
  }
  await browser.close();
  for (const site of ['apps/site/public/favicon.svg', 'apps/portal/public/favicon.svg']) {
    fs.writeFileSync(path.join(ROOT, site), favicon(APPS.mobile));
    console.log(site);
  }
  const flatten = 'import sys\nfrom PIL import Image\nfor p in sys.argv[1:]:\n    Image.open(p).convert("RGB").save(p, optimize=True)\n';
  execFileSync('python3', ['-c', flatten, ...opaque], { stdio: 'inherit' });
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
