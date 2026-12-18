// Synthetic Dental Consent library for the fake API: the 14 specialties of DENTAL_CONSENT_PLAN.md Appendix B, a sample
// of procedures, the shared LA and radiography modules and a few clearly marked demo templates. The wording is
// placeholder text for the demo, not reviewed clinical or legal content.
import type { DcProcedure, DcSection, DcSpecialty, DcTemplateSummary, DcVersion } from '~/types/dc'

export const DC_SPECIALTIES: DcSpecialty[] = [
  ['GEN', 'طب الأسنان العام', 'General Dentistry'],
  ['ENDO', 'علاج العصب', 'Endodontics'],
  ['SURG', 'جراحة الفم', 'Oral Surgery'],
  ['IMPL', 'زراعة الأسنان', 'Dental Implants'],
  ['ORTHO', 'تقويم الأسنان', 'Orthodontics'],
  ['PERIO', 'علاج اللثة', 'Periodontics'],
  ['PROS', 'التركيبات', 'Prosthodontics'],
  ['COSM', 'تجميل الأسنان', 'Cosmetic Dentistry'],
  ['PEDO', 'طب أسنان الأطفال', 'Pediatric Dentistry'],
  ['SED', 'تهدئة الأطفال', 'Pediatric Sedation'],
  ['RAD', 'الأشعة السنية', 'Dental Radiology'],
  ['OMED', 'طب الفم', 'Oral Medicine'],
  ['TMJ', 'المفصل الصدغي والإطباق', 'TMJ and Occlusion'],
  ['EMER', 'طوارئ الأسنان', 'Emergency Dentistry'],
].map(([code, nameAr, nameEn], i) => ({ id: `dc-sp-${code!.toLowerCase()}`, code: code!, nameAr: nameAr!, nameEn: nameEn!, ordinal: i + 1, active: true }))

// [specialty, code, ar, en, LA default, radiography default]
const PROCEDURES: [string, string, string, string, boolean, boolean][] = [
  ['GEN', 'GEN-EXAM', 'الفحص ووضع خطة العلاج', 'Examination and treatment planning', false, true],
  ['GEN', 'GEN-SCALING', 'التنظيف والتلميع', 'Scaling and polishing', false, false],
  ['GEN', 'GEN-COMPOSITE', 'حشوة بلون السن', 'Tooth-coloured filling', true, true],
  ['GEN', 'GEN-EXTRACTION', 'خلع بسيط', 'Simple extraction', true, true],
  ['GEN', 'GEN-FLUORIDE', 'تطبيق الفلورايد', 'Fluoride application', false, false],
  ['ENDO', 'ENDO-RCT', 'علاج قناة الجذر', 'Root canal treatment', true, true],
  ['ENDO', 'ENDO-RETREAT', 'إعادة علاج قناة الجذر', 'Root canal retreatment', true, true],
  ['ENDO', 'ENDO-BLEACH', 'التبييض الداخلي', 'Internal bleaching', false, true],
  ['SURG', 'SURG-WISDOM', 'خلع ضرس العقل المطمور', 'Impacted wisdom tooth removal', true, true],
  ['SURG', 'SURG-BIOPSY', 'أخذ خزعة', 'Biopsy', true, false],
  ['IMPL', 'IMPL-PLACEMENT', 'زراعة سن', 'Implant placement', true, true],
  ['IMPL', 'IMPL-SINUS', 'رفع الجيب الأنفي', 'Sinus lift', true, true],
  ['ORTHO', 'ORTHO-FIXED', 'تقويم ثابت', 'Fixed braces', false, true],
  ['ORTHO', 'ORTHO-ALIGNERS', 'تقويم شفاف', 'Clear aligners', false, true],
  ['PERIO', 'PERIO-DEEP', 'التنظيف العميق', 'Deep cleaning', true, true],
  ['PERIO', 'PERIO-GRAFT', 'ترقيع اللثة', 'Gum graft', true, false],
  ['PROS', 'PROS-CROWN', 'تاج', 'Crown', true, true],
  ['PROS', 'PROS-DENTURE', 'طقم أسنان كامل', 'Complete denture', false, false],
  ['COSM', 'COSM-WHITENING', 'تبييض في العيادة', 'In-office whitening', false, false],
  ['COSM', 'COSM-VENEERS', 'قشور البورسلين', 'Porcelain veneers', true, false],
  ['PEDO', 'PEDO-PULPOTOMY', 'بتر اللب', 'Pulpotomy', true, true],
  ['PEDO', 'PEDO-SSC', 'تاج معدني للطفل', 'Stainless-steel crown', true, false],
  ['SED', 'SED-N2O', 'التهدئة بأكسيد النيتروز', 'Nitrous oxide sedation', false, false],
  ['OMED', 'OMED-LESION', 'تقييم آفة فموية', 'Oral lesion assessment', false, false],
  ['TMJ', 'TMJ-SPLINT', 'جبيرة إطباق', 'Occlusal splint', false, false],
  ['EMER', 'EMER-PAIN', 'تسكين ألم طارئ', 'Emergency pain relief', true, true],
]

export const DC_PROCEDURES: DcProcedure[] = PROCEDURES.map(([sp, code, nameAr, nameEn, la, rad]) => ({
  id: `dc-pr-${code.toLowerCase()}`, specialtyId: `dc-sp-${sp.toLowerCase()}`, code, nameAr, nameEn,
  localAnaesthesiaDefault: la, radiographyDefault: rad, active: code !== 'TMJ-SPLINT', templateId: null,
}))

type S = Omit<DcSection, 'ordinal' | 'id'>
const sec = (sectionType: S['sectionType'], bodyAr: string, bodyEn: string, extra: Partial<S> = {}): S => ({
  sectionType, condition: 'always', dedupeKey: null, bodyAr, bodyEn, editPolicy: 'locked', mandatory: true, reviewOnChange: false, ...extra,
})

const DEMO_AR = 'نص تجريبي للعرض، لم يُراجع سريريًا أو نظاميًا.'
const DEMO_EN = 'Demo text for the walkthrough; not clinically or legally reviewed.'

const LA_MODULE: S[] = [
  sec('local_anaesthesia',
    `${DEMO_AR}\nيُستخدم **التخدير الموضعي** لتخدير المنطقة المعالجة فقط، ويبقى المريض واعيًا طوال الإجراء.\n\n- قد يستمر الخدر بضع ساعات بعد الإجراء.\n- قد يحدث ألم بسيط أو كدمة في موضع الحقن.\n- نادرًا ما يحدث تحسس من المادة المخدرة.`,
    `${DEMO_EN}\n**Local anaesthesia** numbs only the treated area; the patient stays awake throughout.\n\n- Numbness may last a few hours afterwards.\n- Mild soreness or a bruise may appear at the injection site.\n- An allergic reaction to the anaesthetic is rare.`,
    { condition: 'local_anaesthesia', dedupeKey: 'la.general' }),
  sec('local_anaesthesia',
    'تجنّب الأكل والمشروبات الساخنة حتى يزول الخدر حتى لا تعض شفتك أو لسانك.',
    'Avoid eating and hot drinks until the numbness wears off, so you do not bite your lip or tongue.',
    { condition: 'local_anaesthesia', dedupeKey: 'la.aftercare', editPolicy: 'addition_only' }),
]

const RAD_MODULE: S[] = [
  sec('radiography',
    `${DEMO_AR}\nتساعد **الصور الشعاعية داخل الفم** الطبيب على رؤية ما لا يظهر بالفحص المباشر، وتُستخدم بأقل جرعة ممكنة.\n\n- يُستخدم واقي الرصاص عند الحاجة.\n- أخبري الطبيب إذا كان هناك احتمال حمل.`,
    `${DEMO_EN}\n**Intraoral radiographs** let the dentist see what an examination alone cannot, using the lowest practical dose.\n\n- A lead apron is used where needed.\n- Tell the dentist if there is any chance of pregnancy.`,
    { condition: 'radiography', dedupeKey: 'radiography.intraoral' }),
]

const ENDO_RCT_V1: S[] = [
  sec('description',
    `${DEMO_AR}\nعلاج قناة الجذر للسن رقم {{tooth}}: إزالة اللب الملتهب أو المصاب، ثم تنظيف القنوات وتشكيلها وحشوها.`,
    `${DEMO_EN}\nRoot canal treatment of tooth {{tooth}}: the inflamed or infected pulp is removed, and the canals are cleaned, shaped and filled.`),
  sec('benefits', '- تخفيف الألم.\n- الحفاظ على السن الطبيعي بدل خلعه.', '- Relief of pain.\n- Keeping the natural tooth instead of extracting it.', { editPolicy: 'addition_only', mandatory: false }),
  sec('risks',
    'قد تحدث المضاعفات التالية، وهي غير شائعة:\n\n- ألم أو تورم مؤقت بعد الجلسة.\n- كسر أداة داخل القناة.\n- **قد يحتاج السن إلى إعادة العلاج أو الخلع لاحقًا.**',
    'The following complications may occur; they are uncommon:\n\n- Temporary pain or swelling after the visit.\n- A file separating inside the canal.\n- **The tooth may later need retreatment or extraction.**'),
  sec('alternatives', '- خلع السن.\n- عدم العلاج، مع احتمال تفاقم الالتهاب.', '- Extracting the tooth.\n- No treatment, with the risk that the infection worsens.', { editPolicy: 'editable', mandatory: false }),
  sec('local_anaesthesia', 'قد يحتاج السن الملتهب بشدة إلى جرعة إضافية من المخدر الموضعي.', 'A severely inflamed tooth may need an additional dose of local anaesthetic.', { condition: 'local_anaesthesia', editPolicy: 'editable', mandatory: false }),
  sec('post_care', 'تجنّب المضغ على السن حتى يُركّب الترميم النهائي.', 'Avoid chewing on the tooth until the final restoration is placed.', { editPolicy: 'addition_only' }),
  sec('patient_ack', 'أقرّ بأنني قرأت هذا الإقرار وفهمته، وأُجيب عن أسئلتي.', 'I confirm that I have read and understood this consent and my questions were answered.', { dedupeKey: 'ack.read_understood' }),
]

const WISDOM_V1: S[] = [
  sec('description', `${DEMO_AR}\nخلع ضرس العقل المطمور في منطقة {{area}} جراحيًا، وقد يلزم فتح اللثة وإزالة جزء من العظم.`, `${DEMO_EN}\nSurgical removal of the impacted wisdom tooth in the {{area}} region; the gum may be opened and some bone removed.`),
  sec('risks', '- تورم وألم لعدة أيام.\n- التهاب السنخ الجاف.\n- خدر مؤقت أو دائم في الشفة أو اللسان، وهو نادر.', '- Swelling and pain for several days.\n- Dry socket.\n- Temporary or, rarely, lasting numbness of the lip or tongue.'),
  sec('radiography', 'تُطلب صورة بانورامية أو مقطعية لتحديد موضع العصب قبل الجراحة.', 'A panoramic or cone-beam image is taken to locate the nerve before surgery.', { condition: 'radiography', editPolicy: 'editable', mandatory: false }),
  sec('post_care', 'ضع كمادات باردة في اليوم الأول، وتجنّب المضمضة بقوة لمدة 24 ساعة.', 'Apply cold packs on the first day, and avoid vigorous rinsing for 24 hours.', { editPolicy: 'addition_only' }),
  sec('patient_ack', 'أقرّ بأنني قرأت هذا الإقرار وفهمته، وأُجيب عن أسئلتي.', 'I confirm that I have read and understood this consent and my questions were answered.', { dedupeKey: 'ack.read_understood' }),
]

const SCALING_DRAFT: S[] = [
  sec('description', `${DEMO_AR}\nإزالة الجير والتصبغات عن الأسنان ثم تلميعها.`, `${DEMO_EN}\nRemoval of calculus and stains, then polishing.`),
  // Deliberate problems so the editor's warnings show in the demo.
  sec('risks', '- حساسية مؤقتة تحدث لدى 30% من المرضى.\n- نزف بسيط من اللثة.', '- Temporary sensitivity.\n- Minor gum bleeding.'),
  sec('post_care', 'قد تُستخدم الأشعة لمتابعة مستوى العظم.', '', { editPolicy: 'addition_only' }),
]

const GENERAL_V1: S[] = [
  sec('description', `${DEMO_AR}\nإقرار عام بالموافقة على الفحص والعلاج السني الروتيني.`, `${DEMO_EN}\nGeneral consent to examination and routine dental treatment.`),
  sec('guardian', 'إذا كان المريض قاصرًا، يوقّع وليّه أو ممثله النظامي.', 'If the patient is a minor, the parent or legal representative signs.', { condition: 'minor' }),
  sec('patient_ack', 'أقرّ بأنني قرأت هذا الإقرار وفهمته، وأُجيب عن أسئلتي.', 'I confirm that I have read and understood this consent and my questions were answered.', { dedupeKey: 'ack.read_understood' }),
]

const GA_DRAFT: S[] = [
  sec('description', `${DEMO_AR}\nيُجرى العلاج تحت التخدير العام في منشأة مجهزة، بإشراف طبيب تخدير.`, `${DEMO_EN}\nTreatment is carried out under general anaesthesia in an equipped facility, supervised by an anaesthetist.`),
  sec('risks', '- غثيان أو دوار بعد الإفاقة.\n- التهاب الحلق المؤقت.', '- Nausea or dizziness after waking.\n- A temporary sore throat.'),
]

interface TemplateSeed { summary: Omit<DcTemplateSummary, 'currentVersionNo' | 'hasDraft'>; versions: { status: DcVersion['status']; sections: S[]; publishedAt?: string }[] }

const REVIEW = { clinicalReviewer: 'د. مراجع سريري (تجريبي)', legalReviewer: 'أ. مراجع قانوني (تجريبي)' }

const t = (code: string, kind: DcTemplateSummary['kind'], specialty: string | null, titleAr: string, titleEn: string, extra: Partial<DcTemplateSummary> = {}) => ({
  id: `dc-tpl-${code.toLowerCase()}`, code, kind, specialtyId: specialty ? `dc-sp-${specialty.toLowerCase()}` : null,
  procedureId: kind === 'procedure' ? `dc-pr-${code.toLowerCase()}` : null, titleAr, titleEn, selectable: kind !== 'module', status: 'active' as const, updatedAt: '2026-12-10T09:00:00Z', ...extra,
})

export const DC_TEMPLATE_SEEDS: TemplateSeed[] = [
  { summary: t('MOD-LA', 'module', null, 'التخدير الموضعي (معلومات عامة)', 'Local anaesthesia (general information)'), versions: [{ status: 'published', sections: LA_MODULE, publishedAt: '2026-12-01T10:00:00Z' }] },
  { summary: t('MOD-RAD-INTRAORAL', 'module', 'RAD', 'الصور الشعاعية داخل الفم', 'Intraoral radiographs'), versions: [{ status: 'published', sections: RAD_MODULE, publishedAt: '2026-12-01T10:05:00Z' }] },
  { summary: t('ENDO-RCT', 'procedure', 'ENDO', 'علاج قناة الجذر', 'Root canal treatment'), versions: [{ status: 'published', sections: ENDO_RCT_V1, publishedAt: '2026-12-03T08:30:00Z' }, { status: 'draft', sections: ENDO_RCT_V1 }] },
  { summary: t('SURG-WISDOM', 'procedure', 'SURG', 'خلع ضرس العقل المطمور', 'Impacted wisdom tooth removal'), versions: [{ status: 'archived', sections: WISDOM_V1.slice(0, 3), publishedAt: '2026-11-20T08:00:00Z' }, { status: 'published', sections: WISDOM_V1, publishedAt: '2026-12-05T11:00:00Z' }] },
  { summary: t('GEN-SCALING', 'procedure', 'GEN', 'التنظيف والتلميع', 'Scaling and polishing'), versions: [{ status: 'draft', sections: SCALING_DRAFT }] },
  { summary: t('GENERAL-TREATMENT', 'general', null, 'الموافقة العامة على علاج الأسنان', 'General dental treatment consent'), versions: [{ status: 'published', sections: GENERAL_V1, publishedAt: '2026-12-02T09:00:00Z' }] },
  { summary: t('GA-CONSENT', 'ga', null, 'الموافقة على التخدير العام', 'General anaesthesia consent'), versions: [{ status: 'draft', sections: GA_DRAFT }] },
  { summary: t('LEGACY-XRAY', 'general', 'RAD', 'نموذج أشعة مستقل قديم (متقاعد)', 'Legacy standalone X-ray form (retired)', { status: 'retired', selectable: false }), versions: [{ status: 'archived', sections: RAD_MODULE, publishedAt: '2026-10-01T09:00:00Z' }] },
]

export const DC_REVIEW = REVIEW
