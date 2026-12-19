// Synthetic Dental Consent library for the fake API: the catalogue of the back end's seeder (mocks/dcCatalogue.ts), the
// shared LA and radiography modules and a few clearly marked demo templates. The wording is
// placeholder text for the demo, not reviewed clinical or legal content.
import type { DcProcedure, DcSection, DcSpecialty, DcTemplateKind, DcVersion } from '~/types/dc'
import { DC_CATALOGUE } from './dcCatalogue'

export const specialtyId = (code: string) => `dc-sp-${code}`
export const procedureId = (code: string) => `dc-pr-${code.toLowerCase()}`

export const DC_SPECIALTIES: DcSpecialty[] = DC_CATALOGUE.map(([code, nameAr, nameEn], i) => ({ id: specialtyId(code), code, nameAr, nameEn, ordinal: i + 1, active: true }))

export const DC_PROCEDURES: DcProcedure[] = DC_CATALOGUE.flatMap(([sp, , , procedures]) => procedures.map(([code, nameAr, nameEn, la, rad]) => ({
  id: procedureId(code), specialtyId: specialtyId(sp), code, nameAr, nameEn,
  localAnaesthesiaDefault: la, radiographyDefault: rad, templateId: null, active: code !== 'TMJ-BOTULINUM',
})))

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

export interface DcTemplateSeed {
  code: string
  kind: DcTemplateKind
  specialty: string | null
  procedure: string | null
  titleAr: string
  titleEn: string
  selectable?: boolean
  status?: 'active' | 'retired'
  versions: { status: DcVersion['status']; sections: S[]; publishedAt?: string }[]
}

const REVIEW = { clinicalReviewer: 'د. مراجع سريري (تجريبي)', legalReviewer: 'أ. مراجع قانوني (تجريبي)' }

export const DC_TEMPLATE_SEEDS: DcTemplateSeed[] = [
  { code: 'MOD-LA-GENERAL', kind: 'module', specialty: null, procedure: null, titleAr: 'وحدة التخدير الموضعي (معلومات عامة)', titleEn: 'Local anaesthesia module (general information)', versions: [{ status: 'published', sections: LA_MODULE, publishedAt: '2026-12-01T10:00:00Z' }] },
  { code: 'MOD-RAD-GENERAL', kind: 'module', specialty: 'radiology', procedure: null, titleAr: 'وحدة الأشعة السنية (معلومات عامة)', titleEn: 'Dental radiography module (general information)', versions: [{ status: 'published', sections: RAD_MODULE, publishedAt: '2026-12-01T10:05:00Z' }] },
  { code: 'ENDO-RCT', kind: 'procedure', specialty: 'endodontics', procedure: 'ENDO-RCT', titleAr: 'إقرار علاج قناة الجذر', titleEn: 'Root canal treatment consent', versions: [{ status: 'published', sections: ENDO_RCT_V1, publishedAt: '2026-12-03T08:30:00Z' }, { status: 'draft', sections: ENDO_RCT_V1 }] },
  { code: 'OS-WISDOM', kind: 'procedure', specialty: 'oral_surgery', procedure: 'OS-WISDOM', titleAr: 'إقرار إزالة ضرس العقل المدفون', titleEn: 'Impacted wisdom tooth removal consent', versions: [{ status: 'archived', sections: WISDOM_V1.slice(0, 3), publishedAt: '2026-11-20T08:00:00Z' }, { status: 'published', sections: WISDOM_V1, publishedAt: '2026-12-05T11:00:00Z' }] },
  { code: 'GEN-SCALING', kind: 'procedure', specialty: 'general', procedure: 'GEN-SCALING', titleAr: 'إقرار إزالة الجير والتلميع', titleEn: 'Scaling and polishing consent', versions: [{ status: 'draft', sections: SCALING_DRAFT }] },
  { code: 'GENERAL-TREATMENT', kind: 'general', specialty: null, procedure: null, titleAr: 'الموافقة العامة على علاج الأسنان', titleEn: 'General dental treatment consent', versions: [{ status: 'published', sections: GENERAL_V1, publishedAt: '2026-12-02T09:00:00Z' }] },
  { code: 'PED-GA', kind: 'ga', specialty: 'pediatric', procedure: null, titleAr: 'إقرار التخدير العام للأطفال', titleEn: 'Paediatric general anaesthesia consent', versions: [{ status: 'draft', sections: GA_DRAFT }] },
  // An imported standalone X-ray form enters as retired (plan §6.2): kept for the record, never selectable.
  { code: 'LEGACY-XRAY', kind: 'general', specialty: null, procedure: null, titleAr: 'نموذج أشعة مستقل قديم (متقاعد)', titleEn: 'Legacy standalone X-ray form (retired)', selectable: false, status: 'retired', versions: [{ status: 'archived', sections: RAD_MODULE, publishedAt: '2026-10-01T09:00:00Z' }] },
]

export const DC_REVIEW = REVIEW

// Template change proposals (docs/dental-consent-api.md §10): doctors' customised blocks sent to the library team.
// `ordinal` points at the section of the base version (null for a block the doctor added); the fake API fills the
// original text from it. Names, clinics and consent numbers are synthetic.
export interface DcProposalSeed {
  id: string
  template: string
  baseVersionNo: number
  consentNumber: string
  doctor: string
  clinic: string
  note: string | null
  submittedAt: string
  status: 'pending' | 'accepted' | 'rejected'
  decidedAt?: string
  decisionNote?: string | null
  resultVersionNo?: number
  blocks: { key: string; ordinal: number | null; change: 'modified' | 'added' | 'removed'; proposedAr: string; proposedEn: string; reason: string | null }[]
}

export const DC_DEMO_ADMIN = { id: 'A-01', name: 'م. نورة الشهري' }

export const DC_PROPOSAL_SEEDS: DcProposalSeed[] = [
  {
    id: 'dc-prop-0007', template: 'OS-WISDOM', baseVersionNo: 2, consentNumber: 'DC-2026-000398', doctor: 'د. أحمد بن سعد الغامدي (تجريبي)', clinic: 'عيادة تجريبية — جدة',
    note: 'أضفت سؤال الأدوية المميعة لأننا نطرحه شفهيًا مع كل مريض، ووضّحت مدة التورم المتوقعة.', submittedAt: '2026-12-17T07:40:00Z', status: 'pending',
    blocks: [
      { key: 'p1.s2', ordinal: 2, change: 'modified', reason: 'مدة التورم سؤال متكرر من المرضى.',
        proposedAr: '- تورم وألم لعدة أيام، يبلغ ذروته في اليوم الثاني أو الثالث.\n- التهاب السنخ الجاف.\n- نزف بسيط خلال أول 24 ساعة.\n- خدر مؤقت أو دائم في الشفة أو اللسان، وهو نادر.',
        proposedEn: '- Swelling and pain for several days, usually worst on the second or third day.\n- Dry socket.\n- Minor bleeding during the first 24 hours.\n- Temporary or, rarely, lasting numbness of the lip or tongue.' },
      { key: 'p1.s4', ordinal: 4, change: 'modified', reason: null,
        proposedAr: 'ضع كمادات باردة في اليوم الأول، وتجنّب المضمضة بقوة والتدخين لمدة 24 ساعة.',
        proposedEn: 'Apply cold packs on the first day, and avoid vigorous rinsing and smoking for 24 hours.' },
      { key: 'x1', ordinal: null, change: 'added', reason: 'سؤال سلامة يُطرح قبل كل جراحة.',
        proposedAr: 'أخبر الطبيب إذا كنت تتناول أدوية مميعة للدم أو أدوية لهشاشة العظام.',
        proposedEn: 'Tell the dentist if you take blood-thinning medicines or medicines for osteoporosis.' },
    ],
  },
  {
    id: 'dc-prop-0008', template: 'ENDO-RCT', baseVersionNo: 1, consentNumber: 'DC-2026-000412', doctor: 'د. ريم الحربي (تجريبي)', clinic: 'عيادة تجريبية — الرياض',
    note: 'يسأل المرضى كثيرًا عن مدة الألم بعد الجلسة وعن تغيّر لون السن، فأقترح ذكرهما في القالب.', submittedAt: '2026-12-18T10:15:00Z', status: 'pending',
    blocks: [
      { key: 'p1.s3', ordinal: 3, change: 'modified', reason: 'ذكر مدة الألم وتغيّر اللون.',
        proposedAr: 'قد تحدث المضاعفات التالية، وهي غير شائعة:\n\n- ألم أو تورم مؤقت بعد الجلسة لمدة يومين إلى ثلاثة أيام.\n- كسر أداة داخل القناة.\n- تغيّر لون السن مع الوقت.\n- **قد يحتاج السن إلى إعادة العلاج أو الخلع لاحقًا.**',
        proposedEn: 'The following complications may occur; they are uncommon:\n\n- Temporary pain or swelling for two to three days after the visit.\n- A file separating inside the canal.\n- Discolouration of the tooth over time.\n- **The tooth may later need retreatment or extraction.**' },
      { key: 'p1.s6', ordinal: 6, change: 'modified', reason: null,
        proposedAr: 'تجنّب المضغ على السن حتى يُركّب الترميم النهائي. راجع العيادة إذا استمر الألم أكثر من ثلاثة أيام.',
        proposedEn: 'Avoid chewing on the tooth until the final restoration is placed. Contact the clinic if the pain lasts more than three days.' },
    ],
  },
  {
    id: 'dc-prop-0009', template: 'GENERAL-TREATMENT', baseVersionNo: 1, consentNumber: 'DC-2026-000431', doctor: 'د. ماجد السبيعي (تجريبي)', clinic: 'عيادة تجريبية — الرياض',
    note: null, submittedAt: '2026-12-19T06:05:00Z', status: 'pending',
    blocks: [
      { key: 'x1', ordinal: null, change: 'added', reason: null,
        proposedAr: 'يُرجى إحضار قائمة الأدوية الحالية في كل زيارة، وإبلاغ الطبيب بأي تغيير في الحالة الصحية.',
        proposedEn: 'Please bring a list of your current medicines to every visit, and tell the dentist about any change in your health.' },
    ],
  },
  {
    id: 'dc-prop-0003', template: 'OS-WISDOM', baseVersionNo: 1, consentNumber: 'DC-2026-000233', doctor: 'د. خالد المطيري (تجريبي)', clinic: 'عيادة تجريبية — الدمام',
    note: 'تعليمات ما بعد الجراحة غير موجودة في القالب، وأضيفها يدويًا في كل إقرار.', submittedAt: '2026-11-24T12:30:00Z', status: 'accepted',
    decidedAt: '2026-11-26T08:10:00Z', decisionNote: 'قُبل وأُدرج في الإصدار 2 بعد المراجعة السريرية.', resultVersionNo: 2,
    blocks: [
      { key: 'x1', ordinal: null, change: 'added', reason: 'تعليمات العناية بعد الخلع.',
        proposedAr: 'ضع كمادات باردة في اليوم الأول، وتجنّب المضمضة بقوة لمدة 24 ساعة.',
        proposedEn: 'Apply cold packs on the first day, and avoid vigorous rinsing for 24 hours.' },
    ],
  },
  {
    id: 'dc-prop-0005', template: 'ENDO-RCT', baseVersionNo: 1, consentNumber: 'DC-2026-000301', doctor: 'د. هند العنزي (تجريبي)', clinic: 'عيادة تجريبية — المدينة المنورة',
    note: 'العبارة الأخيرة تخيف بعض المرضى.', submittedAt: '2026-12-08T09:00:00Z', status: 'rejected',
    decidedAt: '2026-12-09T11:20:00Z', decisionNote: 'عاقبة عدم العلاج معلومة جوهرية للموافقة المستنيرة، فتبقى الصياغة الأصلية.',
    blocks: [
      { key: 'p1.s4', ordinal: 4, change: 'modified', reason: 'تخفيف الصياغة.',
        proposedAr: '- خلع السن.\n- عدم العلاج.', proposedEn: '- Extracting the tooth.\n- No treatment.' },
    ],
  },
]
