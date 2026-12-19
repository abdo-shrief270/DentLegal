// Dashboard smoke test (S9.4): the lawyer's critical path and every admin page. Synthetic data only.
import { createHmac } from 'node:crypto'
import { expect, test, type Page } from '@playwright/test'

const external = !!process.env.E2E_BASE_URL
type Role = 'lawyer' | 'admin'

/** RFC 6238 code for a base32 secret (the staging test accounts' authenticator secret). */
function totp(secret: string, now = Date.now()): string {
  const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567'
  let bits = ''
  for (const ch of secret.replace(/=+$/, '').toUpperCase()) bits += alphabet.indexOf(ch).toString(2).padStart(5, '0')
  const key = Buffer.from(bits.match(/.{8}/g)!.map((b) => parseInt(b, 2)))
  const counter = Buffer.alloc(8)
  counter.writeBigUInt64BE(BigInt(Math.floor(now / 1000 / 30)))
  const h = createHmac('sha1', key).update(counter).digest()
  const o = h[h.length - 1]! & 0xf
  return String((h.readUInt32BE(o) & 0x7fffffff) % 1_000_000).padStart(6, '0')
}

function account(role: Role) {
  const env = (k: string) => {
    const v = process.env[`E2E_${role.toUpperCase()}_${k}`]
    if (!v) throw new Error(`E2E_${role.toUpperCase()}_${k} is required when E2E_BASE_URL is set`)
    return v
  }
  return { email: env('EMAIL'), password: env('PASSWORD'), code: () => totp(env('TOTP_SECRET')) }
}

function watchErrors(page: Page): string[] {
  const errors: string[] = []
  page.on('pageerror', (e) => errors.push(e.message))
  // The session check before sign-in answers 401 by design; the browser logs it as a failed resource.
  page.on('console', (m) => { if (m.type() === 'error' && !/status of 401/.test(m.text())) errors.push(m.text()) })
  return errors
}

async function signIn(page: Page, role: Role) {
  await page.goto('/login')
  let code = '123456'
  if (external) {
    const a = account(role)
    await page.getByLabel('البريد الإلكتروني').fill(a.email)
    await page.locator('#password').fill(a.password)
    code = a.code()
  } else {
    await page.getByRole('button', { name: role === 'lawyer' ? 'محامية: أ. سارة' : 'الإدارة: م. نورة' }).click()
  }
  await page.getByRole('button', { name: 'دخول', exact: true }).click()
  await page.waitForURL('**/two-factor')
  await page.locator('input').first().click()
  await page.keyboard.type(code)
  await page.waitForURL(role === 'lawyer' ? '**/lawyer' : '**/admin')
}

test('lawyer: claim → edit → save a version → approve', async ({ page }) => {
  const errors = watchErrors(page)
  await signIn(page, 'lawyer')

  const approvedCount = async () => Number((await page.getByRole('tab', { name: /^معتمدة/ }).textContent())?.match(/\d+/)?.[0] ?? NaN)
  // Claim the first case waiting in the queue.
  await page.getByRole('tab', { name: /^بانتظار الاستلام/ }).click()
  const row = page.locator('tbody tr').filter({ has: page.getByRole('button', { name: 'استلام' }) }).first()
  await expect(row, 'the queue needs one unclaimed case (staging: run the smoke-test seeder)').toBeVisible()
  const approvedBefore = await approvedCount() // the counts load with the list
  const caseCode = (await row.locator('.mono').first().textContent())?.trim() ?? ''
  expect(caseCode).toMatch(/^DL-\d{4}-\d{4}$/)
  await row.getByRole('button', { name: 'استلام' }).click()
  await page.getByRole('alertdialog').getByRole('button', { name: 'استلام' }).click()
  await page.waitForURL('**/lawyer/reviews/**')
  await expect(page.getByText(caseCode).first()).toBeVisible() // the workspace is the claimed case
  await expect(page.getByText('قيد المراجعة').first()).toBeVisible()

  // Edit the intro and save it as a new version.
  await page.getByRole('button', { name: 'تحرير المسودة' }).click()
  const intro = page.getByRole('textbox', { name: 'المقدمة' })
  const added = ' (تعديل اختبار آلي)'
  await intro.fill(`${await intro.inputValue()}${added}`)
  await page.getByRole('button', { name: 'حفظ كإصدار' }).click()
  await page.getByRole('dialog', { name: 'حفظ كإصدار جديد' }).getByRole('textbox').fill('اختبار الدخان')
  await page.getByRole('dialog', { name: 'حفظ كإصدار جديد' }).getByRole('button', { name: 'حفظ', exact: true }).click()
  await expect(page.getByRole('button', { name: 'تحرير المسودة' })).toBeVisible()
  await expect(page.getByText(added.trim()).first()).toBeVisible()

  // Approve: the checkbox is required, then the version is locked.
  await page.getByRole('button', { name: 'اعتماد الرد' }).click()
  const dialog = page.getByRole('dialog', { name: 'اعتماد الرد' })
  await expect(dialog.getByRole('button', { name: 'اعتماد وإرسال للطبيب' })).toBeDisabled()
  await dialog.getByText('راجعت المسودة ومصادرها وأعتمدها.').click()
  const warning = dialog.locator('.alert')
  if (await warning.isVisible()) await expect(warning).toContainText('غير')
  await dialog.getByRole('button', { name: 'اعتماد وإرسال للطبيب' }).click()
  await expect(page.getByText('الإصدار المعتمد مقفل', { exact: false })).toBeVisible()
  await expect(page.getByText('معتمد', { exact: true }).first()).toBeVisible()

  // The case moves to the approved tab (it may sit on a later page, so check the count and the case's own page).
  await page.getByRole('button', { name: 'القائمة' }).click()
  await expect.poll(approvedCount).toBe(approvedBefore + 1)
  await page.getByRole('tab', { name: /^معتمدة/ }).click()
  await expect(page.locator('tbody tr').first()).toBeVisible()

  expect(errors).toEqual([])
})

test('admin: every page loads', async ({ page }) => {
  const errors = watchErrors(page)
  await signIn(page, 'admin')
  const pages: [string, string][] = [
    ['الأطباء', '/admin/dentists'],
    ['المحامون', '/admin/lawyers'],
    ['باقات النقاط', '/admin/addons'],
    ['قاعدة المعرفة', '/admin/knowledge'],
    ['قوالب الإقرارات', '/admin/dc/templates'],
    ['اقتراحات الأطباء', '/admin/dc/proposals'],
    ['التخصصات والإجراءات', '/admin/dc/catalogue'],
    ['استيراد قالب', '/admin/dc/import'],
    ['ملخص الإقرارات', '/admin/dc/overview'],
    ['العيادات', '/admin/dc/clinics'],
    ['سجل الإقرارات', '/admin/dc/audit'],
    ['الإعدادات', '/admin/dc/settings'],
    ['تقييمات الأطباء', '/admin/ratings'],
    ['الملاحظات', '/admin/feedback'],
    ['سجل AI', '/admin/ai-runs'],
    ['نماذج AI', '/admin/ai-settings'],
    ['تكاليف AI', '/admin/ai-costs'],
    ['زمن المراجعة', '/admin/review-times'],
    ['أسئلة الـ Evals', '/admin/eval-questions'],
    ['Evals', '/admin/evals'],
    ['Load test', '/admin/load-tests'],
    ['نظرة عامة', '/admin'],
  ]
  for (const [label, path] of pages) {
    await page.getByRole('link', { name: label, exact: true }).click()
    await page.waitForURL(`**${path}`)
    await expect(page.locator('h1, .topbar h1, header').first()).toBeVisible()
    await expect(page.getByRole('alert').filter({ hasText: /تعذّر|خطأ/ })).toHaveCount(0)
  }
  await page.goto('/lawyer')
  await expect(page).not.toHaveURL(/\/lawyer$/) // an admin is sent back to the admin area
  expect(errors).toEqual([])
})

test('admin: a dentist\'s credits — grant a pack and see it in the history', async ({ page }) => {
  test.skip(external, 'changes a real dentist\'s credits')
  const errors = watchErrors(page)
  await signIn(page, 'admin')
  await page.getByRole('link', { name: 'الأطباء', exact: true }).click()
  await page.getByRole('link', { name: 'د. أحمد بن سعد الغامدي' }).click()
  await page.waitForURL('**/admin/dentists/D-1042')
  await expect(page.getByText('نقاط AI')).toBeVisible()
  const available = Number((await page.locator('.kpi').first().locator('.v').textContent())?.replace(/,/g, ''))

  await page.getByRole('button', { name: 'إضافة رصيد' }).click()
  const dialog = page.getByRole('dialog', { name: 'إضافة رصيد' })
  await dialog.getByRole('textbox', { name: /ملاحظة/ }).fill('حوالة تجريبية')
  await dialog.getByRole('button', { name: 'إضافة', exact: true }).click()
  await expect(dialog).toBeHidden()

  await expect(page.locator('tbody tr').first()).toContainText('إضافة: باقة أساسية')
  await expect(page.locator('tbody tr').first()).toContainText('+500')
  if (!Number.isNaN(available)) await expect(page.locator('.kpi').first()).toContainText((available + 500).toLocaleString('en-US', { maximumFractionDigits: 2 }))

  // A usage line opens to its calls: tokens and cost per call.
  await page.getByRole('button', { name: 'الاستخدام' }).click()
  await page.locator('tbody tr').first().locator('button').first().click()
  await expect(page.getByText('إخراج').last()).toBeVisible()
  expect(errors).toEqual([])
})

test('admin: pick another model and effort for a use of AI', async ({ page }) => {
  const errors = watchErrors(page)
  await signIn(page, 'admin')
  await page.getByRole('link', { name: 'نماذج AI' }).click()
  await page.waitForURL('**/admin/ai-settings')
  const row = page.locator('.use-row').filter({ hasText: 'الاستشارة' })
  await expect(row.getByRole('button', { name: 'حفظ' })).toBeDisabled()
  await row.getByLabel('نموذج الاستشارة').click()
  await page.getByRole('option', { name: /Claude Sonnet 5\.5/ }).click()
  await row.getByLabel('جهد الاستشارة').click()
  await page.getByRole('option', { name: /متوسط/ }).click()
  await expect(row.getByText(/أرخص من الافتراضي/)).toBeVisible()
  await row.getByRole('button', { name: 'حفظ' }).click()
  await expect(row.getByText('مخصّص')).toBeVisible()
  await expect(row.getByText(/الحالي: Claude Sonnet 5\.5 · متوسط/)).toBeVisible()
  expect(errors).toEqual([])
})

test('admin: change the daily AI spend alert limit', async ({ page }) => {
  test.skip(external, 'changes the real spend limit')
  const errors = watchErrors(page)
  await signIn(page, 'admin')
  await page.getByRole('link', { name: 'تكاليف AI' }).click()
  await page.waitForURL('**/admin/ai-costs')
  await expect(page.getByText('إجمالي التكلفة')).toBeVisible()
  const save = page.getByRole('button', { name: 'حفظ' })
  await expect(save).toBeDisabled()
  const limit = page.getByLabel('الحد اليومي (دولار)')
  await limit.selectText()
  await limit.pressSequentially('35')
  await save.click()
  await expect(page.getByText('حُفظ الحد اليومي للتنبيه.')).toBeVisible()
  await expect(page.getByText(/من \u2066?\$35\.00/)).toBeVisible()
  expect(errors).toEqual([])
})

test('admin: turn a wrong-answer rating into an eval question and see its AI run', async ({ page }) => {
  test.skip(external, 'adds a real eval question')
  const errors = watchErrors(page)
  await signIn(page, 'admin')
  await page.getByRole('link', { name: 'تقييمات الأطباء' }).click()
  await page.waitForURL('**/admin/ratings')
  await page.getByRole('button', { name: 'غير مفيدة' }).click()
  await page.locator('tbody tr').first().click()
  await page.getByRole('button', { name: 'إضافة سؤال eval' }).click()
  await page.waitForURL('**/admin/eval-questions?rating=*')
  const dialog = page.getByRole('dialog', { name: 'سؤال eval جديد' })
  await expect(dialog.getByText(/مرتبط بالتقييم/)).toBeVisible()
  await dialog.getByLabel('السؤال (صياغة مصطنعة)').fill('هل يجوز لطبيب الأسنان نشر صور قبل وبعد لمريض افتراضي دون موافقة مكتوبة؟')
  await dialog.getByLabel('رقم المادة').pressSequentially('21')
  await dialog.getByRole('button', { name: 'إضافة' }).click()
  await expect(dialog).toBeHidden()
  await expect(page.locator('tbody tr').first()).toContainText('صور قبل وبعد')
  await expect(page.locator('tbody tr').first()).toContainText('HPPL م21')

  const download = page.waitForEvent('download')
  await page.getByRole('button', { name: 'تصدير YAML' }).click()
  expect((await download).suggestedFilename()).toBe('feedback_v1.yaml')

  await page.getByRole('link', { name: 'تقييمات الأطباء' }).click()
  await page.getByRole('button', { name: 'غير مفيدة' }).click()
  await page.locator('tbody tr').first().click()
  await page.getByRole('button', { name: 'عرض تشغيل AI' }).click()
  await page.waitForURL('**/admin/ai-runs?id=*')
  await expect(page.getByRole('button', { name: 'عرض الكل' })).toBeVisible()
  expect(errors).toEqual([])
})

test('admin: run a free eval and open its result', async ({ page }) => {
  test.skip(external, 'starts a real eval run')
  const errors = watchErrors(page)
  await signIn(page, 'admin')
  await page.getByRole('link', { name: 'Evals', exact: true }).click()
  await page.waitForURL('**/admin/evals')
  await page.getByTestId('eval-start').click()
  const dialog = page.getByRole('dialog', { name: 'تشغيل eval' })
  await dialog.getByRole('button', { name: 'Retrieval' }).click()
  await expect(dialog.getByText('هذا الـ eval لا يستدعي Claude ولا يكلّف شيئًا.')).toBeVisible()
  await dialog.getByRole('button', { name: 'تشغيل', exact: true }).click()
  await expect(dialog).toBeHidden()
  await expect(page.getByTestId('eval-active')).toBeVisible()
  await expect(page.getByTestId('eval-active')).toBeHidden({ timeout: 15_000 })
  await page.locator('tbody tr').first().locator('td').nth(2).click()
  const result = page.getByRole('dialog', { name: 'نتيجة الـ eval' })
  await expect(result.getByText('Recall@8 (المادة الصحيحة في أول 8)')).toBeVisible()
  const download = page.waitForEvent('download')
  await result.getByRole('button', { name: 'تنزيل التقرير' }).click()
  expect((await download).suggestedFilename()).toMatch(/consult_v1-retrieve\.md$/)
  expect(errors).toEqual([])
})

test('admin: a paid eval needs the cost cap approved', async ({ page }) => {
  test.skip(external, 'would spend real money')
  const errors = watchErrors(page)
  await signIn(page, 'admin')
  await page.getByRole('link', { name: 'Evals', exact: true }).click()
  await page.getByTestId('eval-start').click()
  const dialog = page.getByRole('dialog', { name: 'تشغيل eval' })
  await dialog.getByRole('button', { name: 'المستشار (end-to-end)' }).click()
  await dialog.getByLabel('عدد الأسئلة').pressSequentially('10')
  await expect(dialog.getByTestId('eval-configs')).toContainText('للسؤال') // the estimate for 10 items has arrived
  const run = dialog.getByRole('button', { name: 'تشغيل والموافقة على التكلفة' })
  await expect(run).toBeDisabled()
  await dialog.getByText(/أوافق على صرف حتى/).click()
  await expect(run).toBeEnabled()
  await run.click()
  await expect(dialog).toBeHidden()
  await expect(page.getByTestId('eval-active')).toContainText('من سقف')
  expect(errors).toEqual([])
})

test('admin: run several model/effort settings one after another and cancel the rest', async ({ page }) => {
  test.skip(external, 'would spend real money')
  const errors = watchErrors(page)
  await signIn(page, 'admin')
  await page.getByRole('link', { name: 'Evals', exact: true }).click()
  await page.getByTestId('eval-start').click()
  const dialog = page.getByRole('dialog', { name: 'تشغيل eval' })
  await dialog.getByRole('button', { name: 'المستشار (end-to-end)' }).click()
  await dialog.getByLabel('عدد الأسئلة').pressSequentially('10')
  await dialog.getByTestId('eval-add-config').click()
  await dialog.getByTestId('eval-add-config').click()
  await expect(dialog.getByLabel('سقف التكلفة 3')).toBeVisible()
  await expect(dialog.getByTestId('eval-cost')).toContainText('إجمالي التقدير')
  await expect(dialog.getByRole('checkbox')).toBeEnabled() // all three estimates are in
  await dialog.getByText(/أوافق على صرف حتى/).click()
  await dialog.getByRole('button', { name: 'تشغيل 3 إعدادات والموافقة على التكلفة' }).click()
  await expect(dialog).toBeHidden()
  const active = page.getByTestId('eval-active')
  await expect(active).toContainText('إعدادات تنتظر')
  await expect(page.getByTestId('eval-start')).toBeDisabled()
  await active.getByTestId('eval-cancel-rest').click()
  await expect(page.getByText('أُلغي', { exact: true })).toHaveCount(2)
  expect(errors).toEqual([])
})

test('admin: compare eval runs of the same set and route', async ({ page }) => {
  const errors = watchErrors(page)
  await signIn(page, 'admin')
  await page.getByRole('link', { name: 'Evals', exact: true }).click()
  await page.waitForURL('**/admin/evals')
  const compare = page.getByTestId('eval-compare')
  await expect(compare).toBeDisabled()
  const rows = page.locator('tbody tr').filter({ hasText: 'المستشار (end-to-end)' })
  await rows.nth(0).getByRole('checkbox').check()
  await rows.nth(1).getByRole('checkbox').check()
  await expect(compare).toBeEnabled()
  await compare.click()
  const dialog = page.getByRole('dialog', { name: 'مقارنة التشغيلات' })
  await expect(dialog.getByTestId('eval-verdicts')).toBeVisible()
  await expect(dialog.getByRole('cell', { name: 'صحة الاستشهادات', exact: true })).toBeVisible()
  expect(errors).toEqual([])
})

test('admin: run a load test on the scratch database', async ({ page }) => {
  test.skip(external, 'loads the real server')
  const errors = watchErrors(page)
  await signIn(page, 'admin')
  await page.getByRole('link', { name: 'Load test' }).click()
  await page.waitForURL('**/admin/load-tests')
  await expect(page.getByText(/قاعدة بيانات منفصلة/)).toBeVisible()
  await page.getByTestId('lt-start').click()
  await expect(page.getByTestId('lt-active')).toBeVisible()
  await expect(page.getByTestId('lt-active')).toBeHidden({ timeout: 15_000 })
  const row = page.locator('tbody tr').first()
  await expect(row).toContainText('نجحت كل الفحوص')
  await row.getByRole('button', { name: 'التفاصيل' }).click()
  await expect(page.locator('[data-testid^="lt-detail-"]').first().locator('.badge').first()).toBeVisible()
  expect(errors).toEqual([])
})

test('admin: Dental Consent — create a template, edit its sections, publish only with both reviewers and the date', async ({ page }) => {
  test.skip(external, 'creates and publishes a template on the server')
  const errors = watchErrors(page)
  await signIn(page, 'admin')
  await page.getByRole('link', { name: 'قوالب الإقرارات' }).click()
  await page.waitForURL('**/admin/dc/templates')
  await expect(page.locator('tbody tr').first()).toBeVisible()

  // Create: a module can't be selectable, then a general template with its draft version 1.
  await page.getByRole('button', { name: 'قالب جديد' }).click()
  const create = page.getByRole('dialog', { name: 'قالب جديد' })
  await create.locator('#dc-new-kind').click()
  await page.getByRole('option', { name: 'وحدة مشتركة' }).click()
  await expect(create.locator('#dc-new-sel')).toBeDisabled()
  await expect(create.getByText(/لا تكون إقرارًا مستقلًا أبدًا/)).toBeVisible()
  await create.locator('#dc-new-kind').click()
  await page.getByRole('option', { name: 'نموذج عام' }).click()
  await create.getByRole('button', { name: 'إنشاء القالب' }).click()
  await expect(create.getByText('الرمز مطلوب.')).toBeVisible()
  await create.getByLabel('الرمز').fill('E2E-GENERAL')
  await create.getByLabel('العنوان بالعربية').fill('إقرار اختبار آلي')
  await create.getByLabel('العنوان بالإنجليزية').fill('Automated test consent')
  await create.getByRole('button', { name: 'إنشاء القالب' }).click()
  await page.waitForURL('**/admin/dc/templates/versions/**')
  await expect(page.getByText('مسودة', { exact: true }).first()).toBeVisible()

  // Edit: two sections; a percentage and a missing language are errors that block saving until rewritten; reorder; save.
  await page.getByRole('button', { name: 'إضافة قسم' }).click()
  await page.getByRole('textbox', { name: 'النص العربي — القسم 1' }).fill('- ألم مؤقت يحدث لدى 30% من المرضى.')
  const sectionErrors = page.getByRole('status', { name: 'أخطاء القسم 1' })
  await expect(sectionErrors).toContainText('نسبة مئوية في النص العربي')
  await expect(sectionErrors).toContainText('النص الإنجليزي فارغ')
  await expect(page.getByRole('button', { name: 'حفظ المسودة' })).toBeDisabled()
  await page.getByRole('textbox', { name: 'النص العربي — القسم 1' }).fill('- قد يحدث **ألم مؤقت** في السن {{tooth}}.')
  await page.getByRole('textbox', { name: 'النص الإنجليزي — القسم 1' }).fill('- **Temporary pain** may occur in tooth {{tooth}}.')
  await expect(sectionErrors).toHaveCount(0)
  await expect(page.getByRole('status', { name: 'تنبيهات القسم 1' })).toHaveCount(0)
  await expect(page.locator('.dc-preview[lang="ar"] strong').first()).toHaveText('ألم مؤقت')
  await page.getByRole('button', { name: 'إضافة قسم' }).click()
  await page.getByRole('textbox', { name: 'النص العربي — القسم 2' }).fill('أقرّ بأنني قرأت هذا الإقرار.')
  await page.getByRole('textbox', { name: 'النص الإنجليزي — القسم 2' }).fill('I confirm I have read this consent.')
  await page.getByRole('button', { name: 'نقل القسم 2 لأعلى' }).click()
  await expect(page.getByRole('textbox', { name: 'النص العربي — القسم 1' })).toHaveValue('أقرّ بأنني قرأت هذا الإقرار.')
  await expect(page.getByRole('button', { name: /نشر/ })).toBeDisabled() // unsaved changes
  await page.getByRole('button', { name: 'حفظ المسودة' }).click()
  await expect(page.getByText('حُفظت المسودة')).toBeVisible()

  // Publish: all three fields are required, and the dialog says a published version can't be changed.
  await page.getByRole('button', { name: /نشر/ }).click()
  const publish = page.getByRole('dialog', { name: 'نشر الإصدار 1' })
  await expect(publish.getByText('لا يمكن تعديل الإصدار بعد نشره.')).toBeVisible()
  await publish.getByRole('button', { name: 'نشر نهائي' }).click()
  await expect(publish.getByText('اكتب اسم المراجع السريري.')).toBeVisible()
  await expect(publish.getByText('اكتب اسم المراجع القانوني.')).toBeVisible()
  await expect(publish.getByText('اختر تاريخ الاعتماد.')).toBeVisible()
  await publish.getByLabel('اسم المراجع السريري').fill('د. مراجع سريري تجريبي')
  await publish.getByRole('button', { name: 'نشر نهائي' }).click()
  await expect(publish.getByText('اكتب اسم المراجع القانوني.')).toBeVisible()
  await expect(publish).toBeVisible()
  await publish.getByLabel('اسم المراجع القانوني').fill('أ. مراجع قانوني تجريبي')
  await publish.locator('#dc-pub-date').click()
  await page.locator('.p-datepicker-panel td[data-p-today="true"]').click() // today; future days are disabled
  await expect(publish.locator('#dc-pub-date')).toHaveValue(/^\d{4}-\d{2}-\d{2}$/)
  await publish.getByRole('button', { name: 'نشر نهائي' }).click()
  await expect(publish).toBeHidden()
  await expect(page.getByText('منشور', { exact: true }).first()).toBeVisible()
  await expect(page.getByText(/ولا يُعدّل/)).toBeVisible()
  await expect(page.getByRole('textbox', { name: 'النص العربي — القسم 1' })).toHaveCount(0)
  expect(errors).toEqual([])
})

test('admin: Dental Consent — review doctors\' proposals: a draft in the way, reject with a note, accept into a new draft with its content problems', async ({ page }) => {
  test.skip(external, 'decides proposals and creates a draft version on the server')
  const errors = watchErrors(page)
  await signIn(page, 'admin')
  await page.getByRole('link', { name: 'اقتراحات الأطباء' }).click()
  await page.waitForURL('**/admin/dc/proposals')
  await expect(page.locator('tbody tr')).toHaveCount(3)

  // ENDO-RCT already has a draft: the accept is refused with a link to that draft.
  await page.getByRole('link', { name: 'إقرار علاج قناة الجذر' }).click()
  await page.waitForURL('**/admin/dc/proposals/**')
  await expect(page.getByRole('region', { name: 'القسم p1.s3' }).locator('ins').first()).toBeVisible()
  await page.getByRole('button', { name: 'قبول', exact: true }).click()
  const accept = page.getByRole('dialog', { name: 'قبول الاقتراح' })
  await accept.getByRole('button', { name: 'قبول وإنشاء مسودة' }).click()
  await expect(accept.getByRole('alert')).toContainText('يوجد إصدار مسودة')
  await expect(accept.getByRole('link', { name: 'فتح المسودة الحالية' })).toHaveAttribute('href', /\/admin\/dc\/templates\/versions\//)
  await accept.getByRole('button', { name: 'إلغاء' }).click()

  // Reject needs a note.
  await page.getByRole('button', { name: 'رفض', exact: true }).click()
  const reject = page.getByRole('dialog', { name: 'رفض الاقتراح' })
  await reject.getByRole('button', { name: 'رفض الاقتراح' }).click()
  await expect(reject.getByText('اكتب سبب الرفض.')).toBeVisible()
  await reject.getByLabel('سبب الرفض').fill('تُناقش في مراجعة القالب القادمة.')
  await reject.getByRole('button', { name: 'رفض الاقتراح' }).click()
  await expect(reject).toBeHidden()
  await expect(page.getByText('رُفض الاقتراح، ويبقى القالب كما هو.')).toBeVisible()

  // OS-WISDOM has no draft: accepting creates draft version 3 and links to it.
  await page.getByRole('button', { name: 'الاقتراحات' }).click()
  await page.waitForURL('**/admin/dc/proposals**')
  await page.getByRole('link', { name: 'إقرار إزالة ضرس العقل المدفون' }).click()
  await page.getByRole('button', { name: 'قبول', exact: true }).click()
  await page.getByRole('dialog', { name: 'قبول الاقتراح' }).getByRole('button', { name: 'قبول وإنشاء مسودة' }).click()
  await expect(page.getByRole('status').filter({ hasText: 'مسودة الإصدار 3' })).toBeVisible()
  // The doctor's rate is a content problem of the new draft, to fix before publishing.
  await expect(page.getByRole('status', { name: 'مشكلات المحتوى في المسودة' })).toContainText('القسم 2 — النص العربي')
  await page.getByRole('link', { name: 'فتح المسودة' }).click()
  await page.waitForURL('**/admin/dc/templates/versions/**')
  await expect(page.getByText('مسودة', { exact: true }).first()).toBeVisible()
  expect(errors).toEqual([])
})

test('unauthenticated visitors are sent to the login page', async ({ page }) => {
  await page.goto('/admin/ai-runs')
  await page.waitForURL('**/login**')
  await expect(page.getByRole('heading', { name: 'تسجيل الدخول' })).toBeVisible()
})
