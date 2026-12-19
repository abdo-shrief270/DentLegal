// A short template file in the format of docs/dental-consent-template-format.md, offered on the import page as a
// starting point and used by the tests. Synthetic wording, not approved clinical text.
export const DC_IMPORT_SAMPLE = `# SYNTHETIC EXAMPLE - DRAFT, NOT APPROVED.

@template
code: GEN-FLUORIDE
kind: procedure
specialty: general
procedure: GEN-FLUORIDE
title_ar: إقرار تطبيق الفلورايد
title_en: Fluoride application consent
layout: side_by_side
selectable: yes

@section
type: description
edit_policy: addition_only
mandatory: yes

[ar]
**مسودة غير معتمدة.**

يُطبَّق الفلورايد على الأسنان لتقويتها والوقاية من التسوس.

[en]
**Draft, not approved.**

Fluoride is applied to the teeth to strengthen them and help prevent decay.

@section
type: risks
edit_policy: deletion_restricted
mandatory: yes

[ar]
- طعم غير مستحب مؤقت.
- غثيان خفيف إذا ابتُلع شيء منه.

[en]
- A temporary unpleasant taste.
- Mild nausea if some is swallowed.

@section
type: patient_ack
dedupe_key: general.patient_ack
edit_policy: locked
mandatory: yes

[ar]
أقرّ بأن الطبيب شرح لي الإجراء وبدائله ومخاطره، وأُتيحت لي فرصة طرح الأسئلة.

[en]
I confirm that the dentist explained the procedure, its alternatives and its risks, and that I had the chance to ask questions.
`
