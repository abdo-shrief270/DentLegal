// Store screenshots for the two Flutter apps, from their real screens on fake data (synthetic patients only).
//
//   (cd consent && flutter build web --dart-define=SCREENSHOTS=true)   # or mobile/ for DentLegal
//   node tools/store-screens.cjs consent      # → apps/consent/store/google-play and apps/consent/store/app-store
//   node tools/store-screens.cjs dentlegal    # → apps/mobile/store/app-store/ipad-13-*.png
//   node tools/store-screens.cjs consent --compose-only   # re-lay the captions over the last captures
//
// SCREENSHOTS=true hides the fake-data badges, gives the browser window to the app (no phone-width WebFrame, so a
// tablet-sized window shows the tablet layouts), and in Dental Consent serves the demo templates as published without
// their «demo» markers. The script serves <app>/build/web itself, drives the app with Playwright (Flutter's semantics
// tree for buttons, coordinates for text fields), keeps the raw captures in $STORE_RAW (default: the OS temp dir),
// then lays each one in a device frame under an Arabic caption, in the style of the DentLegal iPhone set.
// Needs Node with `playwright` (Chromium) resolvable; nothing is installed into the repo.
const { chromium } = require('playwright');
const fs = require('fs');
const http = require('http');
const os = require('os');
const path = require('path');

const ROOT = path.resolve(__dirname, '..');
const app = process.argv[2];
const composeOnly = process.argv.includes('--compose-only');
if (!['consent', 'dentlegal'].includes(app)) {
  console.error('usage: node tools/store-screens.cjs consent|dentlegal [--compose-only]');
  process.exit(2);
}
const RAW = path.join(process.env.STORE_RAW || os.tmpdir(), `store-raw-${app}`);
fs.mkdirSync(RAW, { recursive: true });

// ---------------------------------------------------------------------------------------------------------------------
// Apps: build, login, the six subjects (steps per device), captions, colours and outputs.

const SIGNATURE = (() => {
  // A synthetic handwritten-looking signature: a looping stroke and an underline, in a unit box.
  const loop = [];
  for (let i = 0; i <= 160; i++) {
    const t = (i / 160) * 5.2 * Math.PI;
    let x = 0.1 + 0.034 * t - 0.05 * Math.sin(t);
    const y = 0.5 - 0.17 * Math.cos(t) * (1 - (0.25 * i) / 160) + 0.05 * Math.sin((i / 160) * Math.PI);
    x += (0.5 - y) * 0.12;
    loop.push([x, y]);
  }
  const line = [];
  for (let i = 0; i <= 40; i++) line.push([0.12 + 0.76 * (i / 40), 0.8 - 0.1 * (i / 40) + 0.05 * Math.sin((i / 40) * Math.PI)]);
  return [loop, line];
})();

const consentLogin = (d) => [
  { type: [d.w / 2, d.tablet ? 349 : 372, '551234417'] },
  { type: [d.w / 2, d.tablet ? 411 : 434, 'Demo-pass-2026'] },
  { button: 'دخول' },
  { wait: 3000 },
  { text: 'مجمع ابتسامة الطبي' },
  { wait: 2500 },
];

const toSignature = [
  { hash: '/home/records/cs-1/preview' },
  { wait: 2500 },
  { text: 'عرض على المريض' },
  { wait: 2000 },
  { button: 'المريض نفسه' },
  { wait: 400 },
  { button: 'بدء وضع المريض' },
  { wait: 2500 },
  { scroll: 20000 },
  { scroll: 20000 },
  { scroll: 20000 },
  { wait: 1200 },
  { button: 'متابعة إلى التوقيع' },
  { wait: 2500 },
  { sign: 'pad' },
  { wait: 500 },
  { button: 'اعتماد التوقيع' },
  { wait: 1200 },
  { checkbox: 'قرأت نص الإقرار المعروض وأوافق عليه' },
  { wait: 1000 },
];

const APPS = {
  consent: {
    web: 'apps/consent/build/web',
    start: '/',
    login: consentLogin,
    theme: { top: '#141B4D', bottom: '#2F3596', bezel: '#0B0F30', accent: '#5FE3C8' },
    devices: { phone: { w: 412, h: 892, dpr: 3, pad: [40, 370, 330, 170] }, tablet: { w: 1032, h: 1376, dpr: 2, tablet: true, pad: [60, 385, 340, 190] } },
    subjects: [
      {
        id: 'preview',
        title: 'إقرار موافقة ثنائي اللغة',
        sub: 'العربية والإنجليزية جنبًا إلى جنب بهوية عيادتك',
        steps: () => [{ hash: '/home/records/cs-1/preview' }, { wait: 3000 }],
      },
      {
        id: 'procedures',
        title: 'اختر الإجراءات بالترتيب',
        sub: 'مكتبة إجراءات حسب التخصص مع رقم السن',
        steps: (d) => [
          { hash: '/home/new-consent?patient_id=p-004' },
          { wait: 2500 },
          { button: 'التالي' },
          { wait: 2000 },
          { text: 'Simple extraction' },
          { wait: 2000 },
          { checkbox: 'علاج جذور الأسنان', exact: true },
          { wait: 1500 },
          { scroll: d.tablet ? 300 : 400, at: [d.w / 2, d.h * 0.7] },
          { text: 'Root canal treatment' },
          { wait: 2000 },
          { scroll: -3000, at: [d.w / 2, d.h / 2] },
          { scroll: -4000, at: [d.w / 2, 300] },
          { wait: 1000 },
          { field: 'رقم السن', value: '46' },
          { field: 'رقم السن', nth: 1, value: '36' },
          { click: [d.w / 2, 112] },
          { wait: 800 },
        ],
      },
      {
        id: 'exam-sheet',
        title: 'بيانات المريض من ورقة الفحص',
        sub: 'تُقرأ الحقول الخمسة وتراجعها قبل الحفظ',
        steps: () => [
          { hash: '/home/new-consent' },
          { wait: 2500 },
          { button: 'قراءة ورقة الفحص' },
          { wait: 1500 },
          { upload: 'اختيار صورة من الجهاز', file: 'sheet' },
          { wait: 2500 },
          { button: 'قراءة الورقة' },
          { wait: 5000 },
        ],
      },
      {
        id: 'customise',
        title: 'خصّص النص بضوابط واضحة',
        sub: 'أضف ما تحتاجه الحالة والأقسام الإلزامية محمية',
        steps: () => [
          { hash: '/home/records/cs-2/preview' },
          { wait: 2500 },
          { text: 'تخصيص النص' },
          { wait: 3000 },
          { button: 'إضافة فقرة بعده' },
          { wait: 1500 },
          // The sheet's two editors are the last text fields on the page.
          { field: -2, value: 'قد يحتاج مكان الخلع إلى غرز بسيطة تُزال بعد أسبوع.' },
          { field: -1, value: 'The socket may need a few stitches, removed after a week.' },
          { button: 'اعتماد التغيير' },
          { wait: 1500 },
        ],
      },
      {
        id: 'signing',
        title: 'يوقّع المريض على الجهاز',
        sub: 'قراءة كاملة ثم توقيع بخط اليد وتأكيد الموافقة',
        steps: () => toSignature,
      },
      {
        id: 'records',
        title: 'كل الإقرارات في سجل واحد',
        sub: 'المسودات والتوقيعات وحالة كل إقرار للمريض',
        steps: () => [
          ...toSignature,
          { button: 'تأكيد الموافقة / Confirm Consent' },
          { wait: 2500 },
          { hash: '/home/records' },
          { wait: 3000 },
        ],
      },
    ],
    outputs: [
      { dir: 'apps/consent/store/google-play', name: (i, s) => `screenshot-${i}-${s.id}.png`, w: 1080, h: 1920, device: 'phone' },
      { dir: 'apps/consent/store/google-play', name: (i, s) => `tablet-10-${i}-${s.id}.png`, w: 1600, h: 2560, device: 'tablet' },
      { dir: 'apps/consent/store/app-store', name: (i, s) => `iphone-69-${i}-${s.id}.png`, w: 1320, h: 2868, device: 'phone' },
      { dir: 'apps/consent/store/app-store', name: (i, s) => `ipad-13-${i}-${s.id}.png`, w: 2064, h: 2752, device: 'tablet' },
    ],
    feature: {
      file: 'apps/consent/store/google-play/feature-graphic-1024x500.png',
      icon: 'apps/consent/assets/branding/icon.png',
      name: 'Dental Consent',
      lines: ['إقرارات موافقة مستنيرة لعيادات الأسنان', 'إعداد وتوقيع المريض وحفظ موثّق'],
    },
  },
  dentlegal: {
    web: 'apps/mobile/build/web',
    start: '/#/login',
    login: (d) => [
      { type: [d.w / 2, 200, '551234417'] },
      { type: [d.w / 2, 292, 'Demo-pass-2026'] },
      { button: 'دخول' },
      { wait: 3000 },
    ],
    // The iPhone set (iphone-69-*.png) came from apps/site/public/screens; only the iPad set is made here.
    theme: { top: '#0A2E3B', bottom: '#13685F', bezel: '#061D25' },
    devices: { tablet: { w: 834, h: 1112, dpr: 2.5, tablet: true } },
    subjects: [
      { id: 'home', title: 'قضاياك واستشاراتك في مكان واحد', sub: 'متابعة الشكاوى والردود من الرئيسية', steps: () => [{ hash: '/home' }, { wait: 2500 }] },
      {
        id: 'consult',
        title: 'اسأل المستشار القانوني',
        sub: 'إجابات من أنظمة مزاولة المهن الصحية مع رقم المادة',
        steps: () => [{ hash: '/consult' }, { wait: 2000 }, { button: 'هل يحق لي الإفصاح عن ملف المريض' }, { wait: 4000 }],
      },
      { id: 'analysis', title: 'تحليل ذكي لموقفك', sub: 'نقاط القوة والمخاطر مستندة إلى مستنداتك والأنظمة', steps: () => [{ hash: '/cases/c-0152/analysis' }, { wait: 3000 }] },
      { id: 'draft', title: 'مسودة رد جاهزة', sub: 'خطاب رد على الشكوى مبني على وقائع قضيتك', steps: () => [{ hash: '/cases/c-0152/draft' }, { wait: 3000 }] },
      { id: 'approved', title: 'يعتمدها محامٍ مرخّص', sub: 'لا يُستخدم أي رد قبل مراجعة المحامي واعتماده', steps: () => [{ hash: '/cases/c-0131/approved' }, { wait: 3000 }] },
      {
        id: 'documents',
        title: 'مستنداتك محفوظة ومشفّرة',
        sub: 'الملف الطبي والإقرارات والأشعة مرفقة بالقضية',
        steps: () => [{ hash: '/cases/c-0152' }, { wait: 2500 }, { text: 'المستندات', exact: true }, { wait: 2000 }],
      },
    ],
    outputs: [{ dir: 'apps/mobile/store/app-store', name: (i, s) => `ipad-13-${i}-${s.id}.png`, w: 2064, h: 2752, device: 'tablet' }],
  },
};

const cfg = APPS[app];

// ---------------------------------------------------------------------------------------------------------------------
// Capture.

function serve(dir) {
  const types = { '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript', '.json': 'application/json', '.wasm': 'application/wasm', '.png': 'image/png', '.ttf': 'font/ttf', '.otf': 'font/otf', '.css': 'text/css', '.svg': 'image/svg+xml' };
  const server = http.createServer((req, res) => {
    let p = decodeURIComponent(req.url.split('?')[0]);
    if (p.endsWith('/')) p += 'index.html';
    const file = path.join(dir, p);
    if (!file.startsWith(dir) || !fs.existsSync(file)) return res.writeHead(404).end();
    res.writeHead(200, { 'content-type': types[path.extname(file)] || 'application/octet-stream' });
    fs.createReadStream(file).pipe(res);
  });
  return new Promise((resolve) => server.listen(0, '127.0.0.1', () => resolve(server)));
}

async function run(page, d, steps, files) {
  for (const s of steps) {
    if (s.wait) await page.waitForTimeout(s.wait);
    if (s.hash) await page.evaluate((h) => (location.hash = h), s.hash);
    if (s.type) {
      await page.mouse.click(s.type[0], s.type[1]);
      await page.waitForTimeout(300);
      await page.keyboard.type(s.type[2], { delay: 15 });
    }
    if (s.click) await page.mouse.click(s.click[0], s.click[1]);
    if (s.press) await page.keyboard.press(s.press);
    if (s.button) await page.getByRole('button', { name: s.button }).first().dispatchEvent('click');
    // A semantics tap (a DOM click on the node): the nodes of a scrolled row can sit away from what is drawn.
    if (s.checkbox) await page.getByRole('checkbox', { name: s.checkbox, exact: s.exact ?? false }).first().dispatchEvent('click');
    if (s.text) {
      // Visible text, or a node whose semantics label holds it (Flutter puts a row's texts in one aria-label).
      const byText = page.getByText(s.text, { exact: s.exact ?? false });
      await ((await byText.count()) ? byText : page.locator(`[aria-label*="${s.text}"]`)).first().dispatchEvent('click');
    }
    if (s.field) {
      // A Flutter text field: tap its label (semantics), then type into the editor that gets the focus.
      const all = page.getByRole('textbox');
      const box = typeof s.field === 'number' ? all.nth((await all.count()) + s.field) : page.getByRole('textbox', { name: s.field });
      if (typeof s.field === 'number') await box.focus();
      else if (await box.count()) await box.nth(s.nth ?? 0).focus();
      else await page.getByText(s.field).nth(s.nth ?? 0).dispatchEvent('click');
      await page.waitForTimeout(300);
      await page.keyboard.type(s.value, { delay: 15 });
    }
    if (s.scroll) {
      const [x, y] = s.at || [d.w / 2, d.h / 2];
      await page.mouse.move(x, y);
      await page.mouse.wheel(0, s.scroll);
      await page.waitForTimeout(600);
    }
    if (s.upload) {
      const chooser = page.waitForEvent('filechooser');
      await page.getByRole('button', { name: s.upload }).first().click({ force: true });
      await (await chooser).setFiles(files[s.file]);
    }
    if (s.sign) {
      // The pad, where the device draws it ([x, y, width, height] in the viewport).
      const [x0, y0, w, h] = d.pad;
      for (const stroke of SIGNATURE) {
        await page.mouse.move(x0 + stroke[0][0] * w, y0 + stroke[0][1] * h);
        await page.mouse.down();
        for (const [a, b] of stroke) await page.mouse.move(x0 + a * w, y0 + b * h, { steps: 2 });
        await page.mouse.up();
      }
    }
  }
}

async function capture(browser) {
  const server = await serve(path.join(ROOT, cfg.web));
  const base = `http://127.0.0.1:${server.address().port}`;
  const files = {};
  if (app === 'consent') {
    files.sheet = path.join(RAW, 'exam-sheet.png');
    require('child_process').execFileSync('python3', [path.join(ROOT, 'apps/consent/tool/gen_exam_sheet.py'), files.sheet, '--store']);
  }
  // ONLY=<subject id> and DEVICE=phone|tablet recapture one subject or one device.
  for (const [kind, d] of Object.entries(cfg.devices)) {
    if (process.env.DEVICE && process.env.DEVICE !== kind) continue;
    for (const s of cfg.subjects) {
      if (process.env.ONLY && process.env.ONLY !== s.id) continue;
      const ctx = await browser.newContext({ viewport: { width: d.w, height: d.h }, deviceScaleFactor: d.dpr, locale: 'ar' });
      const page = await ctx.newPage();
      await page.goto(base + cfg.start);
      await page.waitForTimeout(4000);
      // Flutter's semantics tree, so buttons can be found by their labels.
      await page.evaluate(() => document.querySelector('flt-semantics-placeholder')?.click());
      await page.waitForTimeout(500);
      const out = path.join(RAW, `${s.id}-${kind}.png`);
      try {
        await run(page, d, [...cfg.login(d), ...s.steps(d)], files);
        await page.mouse.move(0, 0);
        await page.waitForTimeout(800);
        await page.screenshot({ path: out });
        console.log('captured', path.relative(ROOT, out));
      } catch (e) {
        await page.screenshot({ path: out.replace('.png', '-error.png') });
        const nodes = await page.evaluate(() =>
          [...document.querySelectorAll('flt-semantics, input')].map((e) => `${e.getAttribute('role') || e.tagName}:${(e.getAttribute('aria-label') || e.textContent || '').slice(0, 50)}`),
        );
        console.error([...new Set(nodes)].filter((n) => !n.startsWith(':')).join('\n'));
        throw new Error(`${s.id} (${kind}): ${e.message}`);
      } finally {
        await ctx.close();
      }
    }
  }
  server.close();
}

// ---------------------------------------------------------------------------------------------------------------------
// Compose: the capture in a device frame under the caption, like the DentLegal iPhone set.

const fontUrl = (weight) => 'data:font/ttf;base64,' + fs.readFileSync(path.join(ROOT, `apps/mobile/assets/fonts/Tajawal-${weight}.ttf`)).toString('base64');
const FONTS = `
@font-face { font-family: T; font-weight: 500; src: url(${fontUrl('Medium')}); }
@font-face { font-family: T; font-weight: 700; src: url(${fontUrl('Bold')}); }
@font-face { font-family: T; font-weight: 800; src: url(${fontUrl('ExtraBold')}); }`;
const dataUrl = (file) => 'data:image/png;base64,' + fs.readFileSync(file).toString('base64');

function screenHtml(o, s, kind) {
  const t = cfg.theme;
  const W = o.w;
  const H = o.h;
  const tablet = o.device === 'tablet';
  const titleSize = Math.round(W * (tablet ? 0.05 : 0.07));
  const subSize = Math.round(W * (tablet ? 0.026 : 0.036));
  const top = Math.round(H * (tablet ? 0.05 : 0.06));
  const capH = Math.round(top + titleSize * 1.35 * (s.title.length > 24 && !tablet ? 2 : 1) + subSize * 1.6 * 1.7 + H * 0.035);
  const d = cfg.devices[kind];
  const aspect = d.w / d.h;
  // The device: as large as fits under the caption, with a margin at the bottom.
  const bezel = tablet ? 0.022 : 0.032;
  const maxH = H - capH - H * 0.045;
  const maxW = W * (tablet ? 0.86 : 0.74);
  let screenW = Math.min(maxW / (1 + 2 * bezel), (maxH / (1 + 2 * bezel * aspect)) * aspect);
  const screenH = screenW / aspect;
  const pad = screenW * bezel;
  const radius = screenW * (tablet ? 0.035 : 0.075);
  // Centred in the space under the caption.
  const devTop = capH + Math.max(0, (maxH - (screenH + 2 * pad)) / 2);
  return `<!doctype html><html dir="rtl" lang="ar"><head><meta charset="utf-8"><style>${FONTS}
html,body{margin:0;width:${W}px;height:${H}px;overflow:hidden}
body{background:linear-gradient(170deg,${t.top} 0%,${t.bottom} 100%);font-family:T;color:#fff;text-align:center}
h1{font-weight:800;font-size:${titleSize}px;line-height:1.3;margin:${top}px ${W * 0.08}px 0}
p{font-weight:700;font-size:${subSize}px;line-height:1.6;margin:${subSize * 0.7}px ${W * 0.1}px 0;opacity:.86}
.dev{position:absolute;left:50%;top:${devTop}px;transform:translateX(-50%);padding:${pad}px;background:${t.bezel};border-radius:${radius + pad}px;
box-shadow:0 ${W * 0.02}px ${W * 0.05}px rgba(0,0,0,.35),inset 0 0 0 ${Math.max(2, pad * 0.12)}px rgba(255,255,255,.07)}
.dev img{display:block;width:${screenW}px;height:${screenH}px;border-radius:${radius}px}
</style></head><body><h1>${s.title}</h1><p>${s.sub}</p>
<div class="dev"><img src="${dataUrl(path.join(RAW, `${s.id}-${kind}.png`))}"></div></body></html>`;
}

function featureHtml() {
  const t = cfg.theme;
  const f = cfg.feature;
  return `<!doctype html><html dir="rtl" lang="ar"><head><meta charset="utf-8"><style>${FONTS}
html,body{margin:0;width:1024px;height:500px;overflow:hidden}
body{background:linear-gradient(160deg,${t.top} 0%,${t.bottom} 100%);font-family:T;color:#fff;display:flex;align-items:center;justify-content:center;gap:56px}
img{width:200px;height:200px;border-radius:44px;box-shadow:0 18px 40px rgba(0,0,0,.35)}
h1{font-weight:800;font-size:56px;margin:0 0 18px;direction:ltr;text-align:right}
p{font-weight:700;font-size:28px;line-height:1.75;margin:0;opacity:.9}
</style></head><body><img src="${dataUrl(path.join(ROOT, f.icon))}"><div><h1>${f.name}</h1>${f.lines.map((l) => `<p>${l}</p>`).join('')}</div></body></html>`;
}

async function compose(browser) {
  const page = await browser.newPage();
  const shot = async (html, w, h, file) => {
    await page.setViewportSize({ width: w, height: h });
    await page.setContent(html, { waitUntil: 'load' });
    await page.evaluate(() => document.fonts.ready);
    await page.screenshot({ path: path.join(ROOT, file) });
    console.log('wrote', file);
  };
  for (const o of cfg.outputs) {
    for (const [i, s] of cfg.subjects.entries()) await shot(screenHtml(o, s, o.device), o.w, o.h, path.join(o.dir, o.name(i + 1, s)));
  }
  if (cfg.feature) await shot(featureHtml(), 1024, 500, cfg.feature.file);
  // Chromium's PNGs are lightly compressed: re-save them with Pillow's optimiser (lossless, about 40% smaller).
  const written = cfg.outputs.flatMap((o) => cfg.subjects.map((s, i) => path.join(ROOT, o.dir, o.name(i + 1, s))));
  if (cfg.feature) written.push(path.join(ROOT, cfg.feature.file));
  require('child_process').execFileSync('python3', ['-c', 'import sys\nfrom PIL import Image\nfor f in sys.argv[1:]: Image.open(f).convert("RGB").save(f, optimize=True)', ...written]);
}

(async () => {
  const browser = await chromium.launch();
  try {
    if (!composeOnly) await capture(browser);
    if (!process.env.ONLY && !process.env.DEVICE) await compose(browser);
  } finally {
    await browser.close();
  }
})().catch((e) => {
  console.error(e);
  process.exit(1);
});
